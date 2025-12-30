import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum MachineStatus { run, idle, off }

class Machine extends Equatable {
  final String id;
  final String name;
  final String type;
  final MachineStatus status;
  final String tenantId;

  const Machine({
    required this.id,
    required this.name,
    required this.type,
    required this.status,
    required this.tenantId,
  });

  Machine copyWith({
    String? id,
    String? name,
    String? type,
    MachineStatus? status,
    String? tenantId,
  }) {
    return Machine(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      status: status ?? this.status,
      tenantId: tenantId ?? this.tenantId,
    );
  }

  @override
  List<Object?> get props => [id, name, type, status, tenantId];

  // Firestore conversion
  factory Machine.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Machine(
      id: doc.id,
      name: data['name'] as String,
      type: data['type'] as String,
      status: MachineStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => MachineStatus.off,
      ),
      tenantId: data['tenantId'] as String,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'type': type,
      'status': status.name,
      'tenantId': tenantId,
    };
  }
}
