import '../../domain/entities/alert.dart';
import '../../../../core/firebase/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class AlertFirestoreDataSource {
  final FirebaseFirestore _firestore = FirebaseService.firestore;

  Future<void> saveAlert(Alert alert) async {
    debugPrint('📤 [AlertFirestore] Saving alert: ${alert.id}');
    debugPrint('   - tenantId: ${alert.tenantId}');
    debugPrint('   - machineId: ${alert.machineId}');
    debugPrint('   - status: ${alert.status.name}');
    try {
      await _firestore
          .collection('alerts')
          .doc(alert.id)
          .set(alert.toFirestore(), SetOptions(merge: true));
      debugPrint('✅ [AlertFirestore] Successfully saved alert: ${alert.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [AlertFirestore] Failed to save alert: ${alert.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to save alert: $e');
    }
  }

  Future<void> updateAlert(Alert alert) async {
    debugPrint('📤 [AlertFirestore] Updating alert: ${alert.id}');
    try {
      await _firestore
          .collection('alerts')
          .doc(alert.id)
          .update(alert.toFirestore());
      debugPrint('✅ [AlertFirestore] Successfully updated alert: ${alert.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [AlertFirestore] Failed to update alert: ${alert.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to update alert: $e');
    }
  }

  Future<List<Alert>> getAlerts(
    String tenantId, {
    String? machineId,
    AlertStatus? status,
  }) async {
    debugPrint('📥 [AlertFirestore] Fetching alerts');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - machineId: $machineId');
    debugPrint('   - status: ${status?.name}');
    
    try {
      Query query = _firestore
          .collection('alerts')
          .where('tenantId', isEqualTo: tenantId);

      if (machineId != null) {
        query = query.where('machineId', isEqualTo: machineId);
      }

      if (status != null) {
        query = query.where('status', isEqualTo: status.name);
      }

      // Try with orderBy first, fallback without if it fails
      QuerySnapshot snapshot;
      try {
        snapshot = await query.orderBy('createdAt', descending: true).get();
      } catch (e) {
        debugPrint('⚠️ [AlertFirestore] orderBy query failed, trying without orderBy: $e');
        snapshot = await query.get();
      }

      debugPrint('✅ [AlertFirestore] Fetched ${snapshot.docs.length} alerts from Firestore');

      final alerts = <Alert>[];
      for (var doc in snapshot.docs) {
        try {
          final alert = Alert.fromFirestore(doc);
          alerts.add(alert);
        } catch (e, stackTrace) {
          debugPrint('⚠️ [AlertFirestore] Failed to parse document ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
          debugPrint('   Document data: ${doc.data()}');
        }
      }

      // Sort by createdAt descending if not already sorted
      alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      debugPrint('✅ [AlertFirestore] Successfully parsed ${alerts.length} alerts');
      return alerts;
    } catch (e, stackTrace) {
      debugPrint('❌ [AlertFirestore] Failed to fetch alerts');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch alerts: $e');
    }
  }

  Stream<List<Alert>> watchAlerts(String tenantId, {String? machineId}) {
    debugPrint('📥 [AlertFirestore] Watching alerts stream');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - machineId: $machineId');
    try {
      Query query = _firestore
          .collection('alerts')
          .where('tenantId', isEqualTo: tenantId)
          .where('status', whereIn: ['created', 'acknowledged']);

      if (machineId != null) {
        query = query.where('machineId', isEqualTo: machineId);
      }

      return query
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) {
            debugPrint('📥 [AlertFirestore] Stream update: ${snapshot.docs.length} alerts');
            return snapshot.docs
                .map((doc) {
                  try {
                    return Alert.fromFirestore(doc);
                  } catch (e) {
                    debugPrint('⚠️ [AlertFirestore] Failed to parse document ${doc.id} in stream: $e');
                    return null;
                  }
                })
                .whereType<Alert>()
                .toList();
          });
    } catch (e, stackTrace) {
      debugPrint('❌ [AlertFirestore] Failed to watch alerts');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to watch alerts: $e');
    }
  }

  Future<Alert?> getAlertById(String alertId) async {
    debugPrint('📥 [AlertFirestore] Fetching alert by ID: $alertId');
    try {
      final doc = await _firestore.collection('alerts').doc(alertId).get();
      if (!doc.exists) {
        debugPrint('⚠️ [AlertFirestore] Document not found: $alertId');
        return null;
      }

      final alert = Alert.fromFirestore(doc);
      debugPrint('✅ [AlertFirestore] Successfully fetched alert: $alertId');
      return alert;
    } catch (e, stackTrace) {
      debugPrint('❌ [AlertFirestore] Failed to fetch alert: $alertId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to get alert: $e');
    }
  }
}
