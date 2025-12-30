import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../network/connectivity_service.dart';
import '../database/storage_service.dart';
import '../constants/app_constants.dart';
import '../firebase/firebase_service.dart';
import '../utils/firestore_serializer.dart';
import '../utils/json_utils.dart';
import '../storage/local_image_storage.dart';
import 'entities/sync_queue_item.dart';

class SyncEngine {
  final ConnectivityService _connectivityService;
  final FirebaseFirestore _firestore = FirebaseService.firestore;
  final _uuid = const Uuid();

  SyncEngine({
    required ConnectivityService connectivityService,
  }) : _connectivityService = connectivityService;

  Future<void> addToQueue({
    required String endpoint,
    required String method,
    required Map<String, dynamic> payload,
  }) async {
    // Convert Firestore format (with Timestamp objects) to JSON-serializable format
    // (with ISO8601 strings) before encoding to JSON
    final jsonSerializablePayload = FirestoreSerializer.toJsonSerializable(payload);

    final queueItem = SyncQueueItem(
      id: _uuid.v4(),
      endpoint: endpoint,
      method: method,
      payload: payload,
      createdAt: DateTime.now(),
    );

    await StorageService.save(
      AppConstants.syncQueueBox,
      queueItem.id,
      {
        'id': queueItem.id,
        'endpoint': queueItem.endpoint,
        'method': queueItem.method,
        'payload': jsonEncode(jsonSerializablePayload),
        'createdAt': queueItem.createdAt.toIso8601String(),
        'retryCount': queueItem.retryCount,
        'errorMessage': queueItem.errorMessage,
      },
    );
  }

  Future<void> syncQueue() async {
    final isConnected = await _connectivityService.isConnected();
    if (!isConnected) return;

    final box = StorageService.syncQueueBox;
    final keys = box.keys.toList();

    // Sort by creation time (oldest first) and retry count (fewer retries first)
    final items = <Map<String, dynamic>>[];
    for (var key in keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        // Safely decode JSON and ensure proper type
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        items.add(data);
      } catch (e) {
        // Log error and skip invalid items
        print('Error processing sync queue item $key: $e');
        continue;
      }
    }

    // Sort: prioritize items with fewer retries, then by creation time
    items.sort((a, b) {
      final retryA = a['retryCount'] as int? ?? 0;
      final retryB = b['retryCount'] as int? ?? 0;
      if (retryA != retryB) return retryA.compareTo(retryB);
      final timeA = DateTime.parse(a['createdAt'] as String);
      final timeB = DateTime.parse(b['createdAt'] as String);
      return timeA.compareTo(timeB);
    });

    for (var data in items) {
      SyncQueueItem? queueItem;
      
      try {
        // Decode JSON payload (contains ISO8601 date strings)
        final payloadString = data['payload'];
        if (payloadString == null || payloadString is! String) {
          print('Invalid payload format for sync item ${data['id']}');
          continue;
        }
        
        final jsonPayload = JsonUtils.safeJsonDecode(payloadString);
        
        // Convert JSON-serializable format (with ISO8601 strings) back to Firestore format
        // (with Timestamp objects) before syncing to Firestore
        final firestorePayload = FirestoreSerializer.toFirestoreFormat(jsonPayload);

        queueItem = SyncQueueItem(
          id: data['id'] as String? ?? '',
          endpoint: data['endpoint'] as String? ?? '',
          method: data['method'] as String? ?? 'POST',
          payload: firestorePayload,
          createdAt: DateTime.tryParse(data['createdAt'] as String? ?? '') ?? DateTime.now(),
          retryCount: data['retryCount'] as int? ?? 0,
          errorMessage: data['errorMessage'] as String?,
        );

        if (queueItem.id.isEmpty || queueItem.endpoint.isEmpty) {
          print('Invalid sync queue item: missing id or endpoint');
          continue;
        }
        
        // Exponential backoff: wait before retrying based on retry count
        if (queueItem.retryCount > 0) {
          final delaySeconds = _calculateBackoffDelay(queueItem.retryCount);
          await Future.delayed(Duration(seconds: delaySeconds));
        }

        // Check connectivity again before attempting sync
        final stillConnected = await _connectivityService.isConnected();
        if (!stillConnected) break; // Stop syncing if connection lost

        // Attempt to sync
        await _syncItem(queueItem);
        
        // Remove from queue on success
        await StorageService.delete(AppConstants.syncQueueBox, queueItem.id);
      } catch (e) {
        // Handle sync errors - queueItem should be available if it was created
        if (queueItem != null) {
          // Increment retry count
          final newRetryCount = queueItem.retryCount + 1;
          print('Sync failed for ${queueItem.id} (attempt $newRetryCount): $e');
          
          if (newRetryCount < AppConstants.maxRetryCount) {
            try {
              await StorageService.save(
                AppConstants.syncQueueBox,
                queueItem.id,
                {
                  ...data,
                  'retryCount': newRetryCount,
                  'errorMessage': e.toString(),
                },
              );
            } catch (saveError) {
              print('Failed to update retry count for ${queueItem.id}: $saveError');
            }
          } else {
            // Max retries reached, remove or mark as failed
            print('Max retries reached for ${queueItem.id}, removing from queue');
            await StorageService.delete(AppConstants.syncQueueBox, queueItem.id);
          }
        } else {
          // Error occurred before queueItem was created - log and skip
          print('Error processing sync queue item before creation: $e');
          final itemId = data['id'] as String? ?? 'unknown';
          print('Failed item ID: $itemId');
        }
      }
    }
  }

  int _calculateBackoffDelay(int retryCount) {
    // Exponential backoff: 1s, 2s, 4s, 8s, max 30s
    final delay = (1 << retryCount).clamp(1, 30);
    return delay;
  }

  Future<void> _syncItem(SyncQueueItem item) async {
    // Parse endpoint: "collection/{id}" or "collection/{id}/subpath"
    final parts = item.endpoint.split('/');
    if (parts.length < 2) {
      throw Exception('Invalid endpoint format: ${item.endpoint}');
    }

    final collection = parts[0];
    final docId = parts.length > 1 ? parts[1] : null;

    if (docId == null) {
      throw Exception('Document ID required in endpoint: ${item.endpoint}');
    }

    // Validate collection name for security
    final validCollections = ['users', 'machines', 'downtime_events', 'maintenance_tasks', 'alerts', 'operator_alerts'];
    if (!validCollections.contains(collection)) {
      throw Exception('Invalid collection name: $collection');
    }

    // Ensure tenantId is present in payload for multi-tenancy
    if (!item.payload.containsKey('tenantId')) {
      throw Exception('tenantId is required in payload for collection: $collection');
    }

    // Handle image deletion for downtime_events with localImagePath
    // Remove image data from payload before syncing (images are local only)
    Map<String, dynamic> finalPayload = Map<String, dynamic>.from(item.payload);
    String? localImagePathToDelete;
    
    if (collection == 'downtime_events') {
      // Remove photoBase64 and localImagePath - images are not synced to Firestore
      if (finalPayload.containsKey('photoBase64')) {
        finalPayload.remove('photoBase64');
      }
      if (finalPayload.containsKey('localImagePath') && 
          finalPayload['localImagePath'] != null) {
        localImagePathToDelete = finalPayload['localImagePath'] as String;
        finalPayload.remove('localImagePath');
        print('Will delete local image after sync: $localImagePathToDelete');
      }
      // Ensure hasImage flag is set if image existed
      if (item.payload.containsKey('photoBase64') || 
          item.payload.containsKey('localImagePath')) {
        finalPayload['hasImage'] = true;
      }
    }

    try {
      switch (item.method.toUpperCase()) {
        case 'POST':
        case 'PUT':
          // Use set with merge for both POST and PUT
          await _firestore
              .collection(collection)
              .doc(docId)
              .set(finalPayload, SetOptions(merge: true));
          
          // After successful sync, delete local image if present
          if (localImagePathToDelete != null) {
            try {
              await LocalImageStorage.deleteImage(localImagePathToDelete);
              print('Local image deleted successfully after sync: $localImagePathToDelete');
            } catch (e) {
              print('Failed to delete local image after sync: $e');
              // Don't throw - image deletion failure shouldn't fail the sync
            }
          }
          break;
        case 'DELETE':
          await _firestore.collection(collection).doc(docId).delete();
          break;
        default:
          throw Exception('Unsupported method: ${item.method}');
      }
    } on FirebaseException catch (e) {
      // Provide more detailed error information
      if (e.code == 'permission-denied') {
        throw Exception('Firestore permission denied for $collection/$docId. Check security rules.');
      } else if (e.code == 'unavailable') {
        throw Exception('Firestore service unavailable. Will retry later.');
      } else {
        throw Exception('Firestore error (${e.code}): ${e.message}');
      }
    }
  }

  int getQueueSize() {
    return StorageService.syncQueueBox.length;
  }

  List<SyncQueueItem> getQueueItems() {
    final box = StorageService.syncQueueBox;
    final items = <SyncQueueItem>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        // Safely convert to Map<String, dynamic>
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        
        // Decode JSON payload (contains ISO8601 date strings)
        final payloadString = data['payload'];
        if (payloadString == null || payloadString is! String) {
          print('Invalid payload format for queue item $key');
          continue;
        }
        
        final jsonPayload = JsonUtils.safeJsonDecode(payloadString);
        
        // Convert JSON-serializable format (with ISO8601 strings) back to Firestore format
        // (with Timestamp objects) for consistency
        final firestorePayload = FirestoreSerializer.toFirestoreFormat(jsonPayload);
        
        items.add(SyncQueueItem(
          id: data['id'] as String? ?? '',
          endpoint: data['endpoint'] as String? ?? '',
          method: data['method'] as String? ?? 'POST',
          payload: firestorePayload,
          createdAt: DateTime.tryParse(data['createdAt'] as String? ?? '') ?? DateTime.now(),
          retryCount: data['retryCount'] as int? ?? 0,
          errorMessage: data['errorMessage'] as String?,
        ));
      } catch (e) {
        print('Error loading queue item $key: $e');
        continue;
      }
    }
    
    return items;
  }
}
