import '../../domain/entities/operator_alert.dart';
import '../../../../core/firebase/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class OperatorAlertFirestoreDataSource {
  final FirebaseFirestore _firestore = FirebaseService.firestore;

  Future<void> saveAlert(OperatorAlert alert) async {
    debugPrint('📤 [OperatorAlertFirestore] Saving operator alert: ${alert.id}');
    debugPrint('   - tenantId: ${alert.tenantId}');
    debugPrint('   - operatorEmail: ${alert.operatorEmail}');
    debugPrint('   - machineId: ${alert.machineId}');
    debugPrint('   - status: ${alert.status.name}');
    try {
      await _firestore
          .collection('operator_alerts')
          .doc(alert.id)
          .set(alert.toFirestore(), SetOptions(merge: true));
      debugPrint('✅ [OperatorAlertFirestore] Successfully saved operator alert: ${alert.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorAlertFirestore] Failed to save operator alert: ${alert.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to save operator alert: $e');
    }
  }

  Future<void> updateAlert(OperatorAlert alert) async {
    debugPrint('📤 [OperatorAlertFirestore] Updating operator alert: ${alert.id}');
    try {
      await _firestore
          .collection('operator_alerts')
          .doc(alert.id)
          .update(alert.toFirestore());
      debugPrint('✅ [OperatorAlertFirestore] Successfully updated operator alert: ${alert.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorAlertFirestore] Failed to update operator alert: ${alert.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to update operator alert: $e');
    }
  }

  Future<List<OperatorAlert>> getAlerts(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
    OperatorAlertStatus? status,
  }) async {
    debugPrint('📥 [OperatorAlertFirestore] Fetching operator alerts');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    debugPrint('   - status: ${status?.name}');
    
    try {
      Query query = _firestore
          .collection('operator_alerts')
          .where('tenantId', isEqualTo: tenantId);

      if (operatorEmail != null) {
        query = query.where('operatorEmail', isEqualTo: operatorEmail);
      }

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
        debugPrint('⚠️ [OperatorAlertFirestore] orderBy query failed, trying without orderBy: $e');
        snapshot = await query.get();
      }

      debugPrint('✅ [OperatorAlertFirestore] Fetched ${snapshot.docs.length} operator alerts from Firestore');

      final alerts = <OperatorAlert>[];
      for (var doc in snapshot.docs) {
        try {
          final alert = OperatorAlert.fromFirestore(doc);
          alerts.add(alert);
        } catch (e, stackTrace) {
          debugPrint('⚠️ [OperatorAlertFirestore] Failed to parse document ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
          debugPrint('   Document data: ${doc.data()}');
        }
      }

      // Sort by createdAt descending if not already sorted
      alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      debugPrint('✅ [OperatorAlertFirestore] Successfully parsed ${alerts.length} operator alerts');
      return alerts;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorAlertFirestore] Failed to fetch operator alerts');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch operator alerts: $e');
    }
  }

  Future<OperatorAlert?> getAlertById(String alertId) async {
    debugPrint('📥 [OperatorAlertFirestore] Fetching operator alert by ID: $alertId');
    try {
      final doc = await _firestore
          .collection('operator_alerts')
          .doc(alertId)
          .get();
      
      if (!doc.exists) {
        debugPrint('⚠️ [OperatorAlertFirestore] Document not found: $alertId');
        return null;
      }
      
      final alert = OperatorAlert.fromFirestore(doc);
      debugPrint('✅ [OperatorAlertFirestore] Successfully fetched operator alert: $alertId');
      return alert;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorAlertFirestore] Failed to fetch operator alert: $alertId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch operator alert: $e');
    }
  }

  Stream<List<OperatorAlert>> watchAlerts(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
  }) {
    debugPrint('📥 [OperatorAlertFirestore] Watching operator alerts stream');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    try {
      Query query = _firestore
          .collection('operator_alerts')
          .where('tenantId', isEqualTo: tenantId)
          .where('status', whereIn: ['sent', 'acknowledged']);

      if (operatorEmail != null) {
        query = query.where('operatorEmail', isEqualTo: operatorEmail);
      }

      if (machineId != null) {
        query = query.where('machineId', isEqualTo: machineId);
      }

      return query
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) {
            debugPrint('📥 [OperatorAlertFirestore] Stream update: ${snapshot.docs.length} operator alerts');
            return snapshot.docs
                .map((doc) {
                  try {
                    return OperatorAlert.fromFirestore(doc);
                  } catch (e) {
                    debugPrint('⚠️ [OperatorAlertFirestore] Failed to parse document ${doc.id} in stream: $e');
                    return null;
                  }
                })
                .whereType<OperatorAlert>()
                .toList();
          });
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorAlertFirestore] Failed to watch operator alerts');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to watch operator alerts: $e');
    }
  }

  Future<void> deleteAlert(String alertId) async {
    debugPrint('🗑️ [OperatorAlertFirestore] Deleting operator alert: $alertId');
    try {
      await _firestore
          .collection('operator_alerts')
          .doc(alertId)
          .delete();
      debugPrint('✅ [OperatorAlertFirestore] Successfully deleted operator alert: $alertId');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorAlertFirestore] Failed to delete operator alert: $alertId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete operator alert: $e');
    }
  }
}
