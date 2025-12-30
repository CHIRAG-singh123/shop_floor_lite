import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum TaskStatus { due, overdue, done }

class MaintenanceTask extends Equatable {
  final String id;
  final String machineId;
  final String tenantId;
  final String? operatorEmail; // Email of operator who completed this task
  final String title;
  final String description;
  final DateTime dueDate;
  final TaskStatus status;
  final String? note;
  final DateTime? completedAt;
  final bool isSynced;
  final DateTime createdAt;

  const MaintenanceTask({
    required this.id,
    required this.machineId,
    required this.tenantId,
    this.operatorEmail,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.status,
    this.note,
    this.completedAt,
    this.isSynced = false,
    required this.createdAt,
  });

  MaintenanceTask copyWith({
    String? id,
    String? machineId,
    String? tenantId,
    String? operatorEmail,
    String? title,
    String? description,
    DateTime? dueDate,
    TaskStatus? status,
    String? note,
    DateTime? completedAt,
    bool? isSynced,
    DateTime? createdAt,
  }) {
    return MaintenanceTask(
      id: id ?? this.id,
      machineId: machineId ?? this.machineId,
      tenantId: tenantId ?? this.tenantId,
      operatorEmail: operatorEmail ?? this.operatorEmail,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      note: note ?? this.note,
      completedAt: completedAt ?? this.completedAt,
      isSynced: isSynced ?? this.isSynced,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        machineId,
        tenantId,
        operatorEmail,
        title,
        description,
        dueDate,
        status,
        note,
        completedAt,
        isSynced,
        createdAt,
      ];

  // Firestore conversion
  factory MaintenanceTask.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    // Handle required fields with null-safety
    final machineId = data['machineId'] as String? ?? '';
    final tenantId = data['tenantId'] as String? ?? '';
    final title = data['title'] as String? ?? 'Untitled Task';
    final description = data['description'] as String? ?? '';
    
    // Handle Timestamp conversions with null-safety
    DateTime dueDate;
    try {
      final dueDateStamp = data['dueDate'] as Timestamp?;
      if (dueDateStamp != null) {
        dueDate = dueDateStamp.toDate();
      } else {
        dueDate = DateTime.now(); // Fallback to current time
      }
    } catch (e) {
      dueDate = DateTime.now();
    }
    
    DateTime? completedAt;
    try {
      final completedAtStamp = data['completedAt'] as Timestamp?;
      if (completedAtStamp != null) {
        completedAt = completedAtStamp.toDate();
      }
    } catch (e) {
      completedAt = null;
    }
    
    DateTime createdAt;
    try {
      final createdAtStamp = data['createdAt'] as Timestamp?;
      if (createdAtStamp != null) {
        createdAt = createdAtStamp.toDate();
      } else {
        createdAt = DateTime.now(); // Fallback to current time
      }
    } catch (e) {
      createdAt = DateTime.now();
    }
    
    return MaintenanceTask(
      id: doc.id,
      machineId: machineId,
      tenantId: tenantId,
      operatorEmail: data['operatorEmail'] as String?,
      title: title,
      description: description,
      dueDate: dueDate,
      status: TaskStatus.values.firstWhere(
        (e) => e.name == (data['status'] as String? ?? 'due'),
        orElse: () => TaskStatus.due,
      ),
      note: data['note'] as String?,
      completedAt: completedAt,
      isSynced: data['isSynced'] as bool? ?? true,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'machineId': machineId,
      'tenantId': tenantId,
      'operatorEmail': operatorEmail,
      'title': title,
      'description': description,
      'dueDate': Timestamp.fromDate(dueDate),
      'status': status.name,
      'note': note,
      'completedAt': completedAt != null
          ? Timestamp.fromDate(completedAt!)
          : null,
      'isSynced': isSynced,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
