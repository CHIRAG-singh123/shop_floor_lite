import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../domain/entities/downtime_event.dart';
import '../../domain/entities/reason_tree.dart';
import '../datasources/downtime_local_datasource.dart';
import '../datasources/downtime_firestore_datasource.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/services/image_service.dart';
import '../../../../core/constants/app_constants.dart';

class DowntimeRepository {
  final DowntimeLocalDataSource _localDataSource;
  final DowntimeFirestoreDataSource _firestoreDataSource;
  final SyncEngine _syncEngine;
  final ConnectivityService _connectivityService;
  final _uuid = const Uuid();

  DowntimeRepository({
    required DowntimeLocalDataSource localDataSource,
    required DowntimeFirestoreDataSource firestoreDataSource,
    required SyncEngine syncEngine,
    required ConnectivityService connectivityService,
  })  : _localDataSource = localDataSource,
        _firestoreDataSource = firestoreDataSource,
        _syncEngine = syncEngine,
        _connectivityService = connectivityService;

  Future<List<ReasonTree>> getReasonTree() async {
    // Priority: Firestore (if online) → AppConstants (fallback)
    final isConnected = await _connectivityService.isConnected();
    
    if (isConnected) {
      try {
        // Try to fetch from Firestore first
        final reasonTreeData = await _firestoreDataSource.getReasonTree();
        
        if (reasonTreeData.isNotEmpty) {
          // Convert Firestore data to ReasonTree objects
          return reasonTreeData.map((json) {
            return ReasonTree(
              code: json['code'] as String,
              label: json['label'] as String,
              children: (json['children'] as List?)
                      ?.map((child) => ReasonTree(
                            code: child['code'] as String,
                            label: child['label'] as String,
                          ))
                      .toList() ??
                  [],
            );
          }).toList();
        }
      } catch (e) {
        // Firestore fetch failed, fall through to AppConstants
        debugPrint('⚠️ Failed to fetch reason tree from Firestore: $e');
      }
    }
    
    // Fallback to AppConstants seed data
    return AppConstants.seedReasonTree.map((json) {
      return ReasonTree(
        code: json['code'] as String,
        label: json['label'] as String,
        children: (json['children'] as List?)
                ?.map((child) => ReasonTree(
                      code: child['code'] as String,
                      label: child['label'] as String,
                    ))
                .toList() ??
            [],
      );
    }).toList();
  }

  Future<DowntimeEvent> startDowntime(String machineId, String tenantId, {String? operatorEmail}) async {
    final event = DowntimeEvent(
      id: _uuid.v4(),
      machineId: machineId,
      tenantId: tenantId,
      operatorEmail: operatorEmail,
      startTime: DateTime.now(),
      createdAt: DateTime.now(),
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.saveDowntimeEvent(event);
        debugPrint('✅ Downtime event started and saved to Firebase: ${event.id}');
      } catch (e) {
        debugPrint('⚠️ Failed to save downtime start to Firebase: $e');
        // Queue for sync
        await _syncEngine.addToQueue(
          endpoint: 'downtime_events/${event.id}',
          method: 'POST',
          payload: event.toFirestore(),
        );
      }
    } else {
      // Queue for sync when online
      await _syncEngine.addToQueue(
        endpoint: 'downtime_events/${event.id}',
        method: 'POST',
        payload: event.toFirestore(),
      );
    }

    // Also save locally for active downtime tracking (until ended)
    await _localDataSource.saveDowntimeEvent(event);
    
    return event;
  }

  Future<DowntimeEvent> endDowntime({
    required String eventId,
    required String reasonCode,
    required String reasonLabel,
    String? subReasonCode,
    String? subReasonLabel,
    String? photoBase64,
    String? localImagePath,
    String? operatorEmail,
  }) async {
    // Try to get from local first (for active downtime), then Firebase
    DowntimeEvent? event = await _localDataSource.getDowntimeEventById(eventId);
    
    // If not found locally, try Firebase
    if (event == null) {
      try {
        final isConnected = await _connectivityService.isConnected();
        if (isConnected) {
          event = await _firestoreDataSource.getDowntimeEventById(eventId);
        }
      } catch (e) {
        debugPrint('⚠️ Could not fetch event from Firebase: $e');
      }
    }

    if (event == null) {
      throw Exception('Downtime event not found');
    }

    // Ensure localImagePath is set (should be set before calling this method)
    final finalImagePath = localImagePath;
    
    // On web, if localImagePath is a URL (Firebase Storage), also set imageUrl
    String? imageUrl;
    if (finalImagePath != null && 
        (finalImagePath.startsWith('http://') || finalImagePath.startsWith('https://'))) {
      // This is a Firebase Storage URL on web
      imageUrl = finalImagePath;
    }

    final updated = event.copyWith(
      endTime: DateTime.now(),
      reasonCode: reasonCode,
      reasonLabel: reasonLabel,
      subReasonCode: subReasonCode,
      subReasonLabel: subReasonLabel,
      photoBase64: photoBase64, // Keep for backward compatibility, but not sent to Firebase
      localImagePath: finalImagePath, // Reference to local image (or URL on web)
      imageUrl: imageUrl, // Firebase Storage URL on web
      operatorEmail: operatorEmail ?? event.operatorEmail,
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.saveDowntimeEvent(updated);
        debugPrint('✅ Downtime event ended and saved to Firebase: ${updated.id}');
        // Mark as synced - image stays local, data is in Firebase
        final synced = updated.copyWith(isSynced: true);
        // Remove from local storage after successful Firebase save
        // (keep only active downtime locally)
        try {
          await _localDataSource.saveDowntimeEvent(synced);
          // Don't delete the image - it stays local for display
        } catch (e) {
          debugPrint('⚠️ Failed to update local cache: $e');
        }
        return synced;
      } catch (e) {
        debugPrint('⚠️ Failed to save downtime end to Firebase: $e');
        // Queue for sync
        await _syncEngine.addToQueue(
          endpoint: 'downtime_events/${updated.id}',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      // Queue for sync when online
      await _syncEngine.addToQueue(
        endpoint: 'downtime_events/${updated.id}',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }

    // Keep in local cache for offline access
    await _localDataSource.saveDowntimeEvent(updated);

    return updated;
  }

  Future<List<DowntimeEvent>> getDowntimeEvents(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
  }) async {
    debugPrint('📥 [DowntimeRepository] getDowntimeEvents called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    
    // Validate tenantId
    if (tenantId.isEmpty) {
      debugPrint('❌ [DowntimeRepository] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    // Primary source: Firebase Firestore
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    
    if (isConnected) {
      try {
        debugPrint('   - Fetching from Firebase...');
        final events = await _firestoreDataSource.getDowntimeEvents(
          tenantId,
          operatorEmail: operatorEmail,
          machineId: machineId,
        );
        debugPrint('✅ [DowntimeRepository] Fetched ${events.length} downtime events from Firebase');
        
        // Merge with any active downtime from local cache
        debugPrint('   - Checking local cache for active events...');
        final localActiveEvents = await _localDataSource.getDowntimeEvents(tenantId, machineId: machineId);
        final activeEvents = localActiveEvents.where((e) => e.endTime == null).toList();
        debugPrint('   - Found ${activeEvents.length} active events in local cache');
        
        // Combine Firebase events with active local events (avoid duplicates)
        final eventIds = events.map((e) => e.id).toSet();
        final newActiveEvents = activeEvents.where((e) => !eventIds.contains(e.id)).toList();
        debugPrint('   - Adding ${newActiveEvents.length} new active events from local cache');
        
        final allEvents = [...events, ...newActiveEvents];
        allEvents.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        
        debugPrint('✅ [DowntimeRepository] Returning ${allEvents.length} total downtime events');
        return allEvents;
      } catch (e, stackTrace) {
        debugPrint('❌ [DowntimeRepository] Failed to fetch from Firebase: $e');
        debugPrint('   Stack trace: $stackTrace');
        debugPrint('   Falling back to local cache...');
        // Fall through to local cache
      }
    }
    
    // Fallback: Local cache (offline mode)
    debugPrint('⚠️ [DowntimeRepository] Using local cache for downtime events (offline mode)');
    final localEvents = await _localDataSource.getDowntimeEvents(tenantId, machineId: machineId);
    debugPrint('✅ [DowntimeRepository] Returning ${localEvents.length} downtime events from local cache');
    return localEvents;
  }

  Future<DowntimeEvent?> getActiveDowntime(String machineId, String tenantId) async {
    // Check local cache first (active downtime is kept locally)
    final localEvents = await _localDataSource.getDowntimeEvents(tenantId, machineId: machineId);
    final activeLocal = localEvents.where((e) => e.endTime == null).toList();
    
    if (activeLocal.isNotEmpty) {
      return activeLocal.first;
    }
    
    // If not found locally, check Firebase
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        final events = await _firestoreDataSource.getDowntimeEvents(
          tenantId,
          operatorEmail: null, // getActiveDowntime doesn't filter by operator
          machineId: machineId,
        );
        final activeFirebase = events.where((e) => e.endTime == null).toList();
        if (activeFirebase.isNotEmpty) {
          // Cache it locally for quick access
          await _localDataSource.saveDowntimeEvent(activeFirebase.first);
          return activeFirebase.first;
        }
      } catch (e) {
        debugPrint('⚠️ Failed to fetch active downtime from Firebase: $e');
      }
    }
    
    throw StateError('No active downtime');
  }

  Future<void> deleteDowntimeEvent(String eventId) async {
    debugPrint('🗑️ [DowntimeRepository] Deleting downtime event: $eventId');
    final isConnected = await _connectivityService.isConnected();
    
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteDowntimeEvent(eventId);
        debugPrint('✅ [DowntimeRepository] Successfully deleted downtime event from Firebase: $eventId');
        // Also delete from local cache
        try {
          await _localDataSource.deleteDowntimeEvent(eventId);
        } catch (e) {
          debugPrint('⚠️ Failed to delete from local cache: $e');
        }
      } catch (e) {
        debugPrint('❌ [DowntimeRepository] Failed to delete downtime event: $e');
        throw Exception('Failed to delete downtime event: $e');
      }
    } else {
      throw Exception('Cannot delete downtime event: offline');
    }
  }
}
