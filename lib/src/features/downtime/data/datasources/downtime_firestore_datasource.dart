import '../../domain/entities/downtime_event.dart';
import '../../../../core/firebase/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class DowntimeFirestoreDataSource {
  final FirebaseFirestore _firestore = FirebaseService.firestore;

  Future<void> saveDowntimeEvent(DowntimeEvent event) async {
    debugPrint('📤 [DowntimeFirestore] Saving downtime event: ${event.id}');
    debugPrint('   - tenantId: ${event.tenantId}');
    debugPrint('   - machineId: ${event.machineId}');
    debugPrint('   - operatorEmail: ${event.operatorEmail}');
    try {
      final data = event.toFirestore();
      await _firestore
          .collection('downtime_events')
          .doc(event.id)
          .set(data, SetOptions(merge: true));
      debugPrint('✅ [DowntimeFirestore] Successfully saved downtime event: ${event.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [DowntimeFirestore] Failed to save downtime event: ${event.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to save downtime event: $e');
    }
  }

  Future<List<DowntimeEvent>> getDowntimeEvents(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    debugPrint('📥 [DowntimeFirestore] Fetching downtime events');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    debugPrint('   - startDate: $startDate');
    debugPrint('   - endDate: $endDate');
    
    try {
      Query query = _firestore
          .collection('downtime_events')
          .where('tenantId', isEqualTo: tenantId);

      // Filter by operatorEmail if provided (for operators)
      if (operatorEmail != null) {
        query = query.where('operatorEmail', isEqualTo: operatorEmail);
      }

      if (machineId != null) {
        query = query.where('machineId', isEqualTo: machineId);
      }

      if (startDate != null) {
        query = query.where('startTime',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startDate));
      }

      if (endDate != null) {
        query = query.where('startTime',
            isLessThanOrEqualTo: Timestamp.fromDate(endDate));
      }

      // Try with orderBy first, fallback without if it fails
      QuerySnapshot snapshot;
      try {
        snapshot = await query.orderBy('startTime', descending: true).get();
      } catch (e) {
        debugPrint('⚠️ [DowntimeFirestore] orderBy query failed, trying without orderBy: $e');
        // Fallback: query without orderBy
        snapshot = await query.get();
        // Sort in memory - we'll handle this after parsing
      }

      debugPrint('✅ [DowntimeFirestore] Fetched ${snapshot.docs.length} downtime events from Firestore');

      final events = <DowntimeEvent>[];
      for (var doc in snapshot.docs) {
        try {
          final event = DowntimeEvent.fromFirestore(doc);
          events.add(event);
        } catch (e, stackTrace) {
          debugPrint('⚠️ [DowntimeFirestore] Failed to parse document ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
          debugPrint('   Document data: ${doc.data()}');
        }
      }

      // Sort by startTime descending if not already sorted
      events.sort((a, b) => b.startTime.compareTo(a.startTime));

      debugPrint('✅ [DowntimeFirestore] Successfully parsed ${events.length} downtime events');
      return events;
    } catch (e, stackTrace) {
      debugPrint('❌ [DowntimeFirestore] Failed to fetch downtime events');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch downtime events: $e');
    }
  }

  Future<void> updateDowntimeEvent(DowntimeEvent event) async {
    debugPrint('📤 [DowntimeFirestore] Updating downtime event: ${event.id}');
    try {
      await _firestore
          .collection('downtime_events')
          .doc(event.id)
          .update(event.toFirestore());
      debugPrint('✅ [DowntimeFirestore] Successfully updated downtime event: ${event.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [DowntimeFirestore] Failed to update downtime event: ${event.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to update downtime event: $e');
    }
  }

  Future<DowntimeEvent?> getDowntimeEventById(String eventId) async {
    debugPrint('📥 [DowntimeFirestore] Fetching downtime event by ID: $eventId');
    try {
      final doc = await _firestore
          .collection('downtime_events')
          .doc(eventId)
          .get();
      
      if (!doc.exists) {
        debugPrint('⚠️ [DowntimeFirestore] Document not found: $eventId');
        return null;
      }
      
      final event = DowntimeEvent.fromFirestore(doc);
      debugPrint('✅ [DowntimeFirestore] Successfully fetched downtime event: $eventId');
      return event;
    } catch (e, stackTrace) {
      debugPrint('❌ [DowntimeFirestore] Failed to fetch downtime event: $eventId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch downtime event: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getReasonTree() async {
    debugPrint('📥 [DowntimeFirestore] Fetching reason tree');
    try {
      final doc = await _firestore
          .collection('reasonTrees')
          .doc('default')
          .get();

      if (!doc.exists) {
        debugPrint('⚠️ [DowntimeFirestore] Reason tree document not found');
        return [];
      }

      final data = doc.data();
      if (data == null || data['reasons'] == null) {
        debugPrint('⚠️ [DowntimeFirestore] Reason tree data is null or missing reasons');
        return [];
      }

      // Return the reasons array
      final reasons = data['reasons'] as List;
      final result = reasons.cast<Map<String, dynamic>>();
      debugPrint('✅ [DowntimeFirestore] Successfully fetched ${result.length} reason tree items');
      return result;
    } catch (e, stackTrace) {
      debugPrint('❌ [DowntimeFirestore] Failed to fetch reason tree');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch reason tree: $e');
    }
  }

  Future<void> deleteDowntimeEvent(String eventId) async {
    debugPrint('🗑️ [DowntimeFirestore] Deleting downtime event: $eventId');
    try {
      await _firestore
          .collection('downtime_events')
          .doc(eventId)
          .delete();
      debugPrint('✅ [DowntimeFirestore] Successfully deleted downtime event: $eventId');
    } catch (e, stackTrace) {
      debugPrint('❌ [DowntimeFirestore] Failed to delete downtime event: $eventId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete downtime event: $e');
    }
  }
}
