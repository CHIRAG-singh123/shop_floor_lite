import '../../domain/entities/machine.dart';
import '../../../../core/firebase/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MachineFirestoreDataSource {
  final FirebaseFirestore _firestore = FirebaseService.firestore;

  Future<List<Machine>> getMachines(String tenantId) async {
    try {
      final snapshot = await _firestore
          .collection('machines')
          .where('tenantId', isEqualTo: tenantId)
          .get();

      return snapshot.docs
          .map((doc) => Machine.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch machines: $e');
    }
  }

  Future<void> saveMachine(Machine machine) async {
    try {
      await _firestore
          .collection('machines')
          .doc(machine.id)
          .set(machine.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to save machine: $e');
    }
  }

  Future<void> updateMachineStatus(
    String id,
    MachineStatus status,
    String tenantId,
  ) async {
    try {
      await _firestore
          .collection('machines')
          .doc(id)
          .update({
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update machine status: $e');
    }
  }

  Future<Machine?> getMachineById(String id, String tenantId) async {
    try {
      final doc = await _firestore.collection('machines').doc(id).get();
      if (!doc.exists) return null;
      
      final machine = Machine.fromFirestore(doc);
      if (machine.tenantId != tenantId) return null;
      
      return machine;
    } catch (e) {
      throw Exception('Failed to get machine: $e');
    }
  }

  /// Stream of machines for real-time updates
  Stream<List<Machine>> watchMachines(String tenantId) {
    try {
      return _firestore
          .collection('machines')
          .where('tenantId', isEqualTo: tenantId)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => Machine.fromFirestore(doc))
              .toList());
    } catch (e) {
      throw Exception('Failed to watch machines: $e');
    }
  }

  /// Stream of a single machine for real-time updates
  Stream<Machine?> watchMachineById(String id, String tenantId) {
    try {
      return _firestore
          .collection('machines')
          .doc(id)
          .snapshots()
          .map((doc) {
        if (!doc.exists) return null;
        final machine = Machine.fromFirestore(doc);
        if (machine.tenantId != tenantId) return null;
        return machine;
      });
    } catch (e) {
      throw Exception('Failed to watch machine: $e');
    }
  }
}
