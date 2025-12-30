import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum OperatorAlertType {
  safety,
  equipmentFailure,
  qualityIssue,
  other,
}

enum OperatorAlertPriority {
  high,
  medium,
  low,
}

enum OperatorAlertStatus {
  sent,
  acknowledged,
  resolved,
}

class OperatorAlert extends Equatable {
  final String id;
  final String operatorEmail;
  final String machineId;
  final String tenantId;
  final OperatorAlertType alertType;
  final String message;
  final OperatorAlertPriority priority;
  final OperatorAlertStatus status;
  final DateTime createdAt;
  final String? acknowledgedBy;
  final DateTime? acknowledgedAt;
  final String? resolvedBy;
  final DateTime? resolvedAt;
  final bool isSynced;

  const OperatorAlert({
    required this.id,
    required this.operatorEmail,
    required this.machineId,
    required this.tenantId,
    required this.alertType,
    required this.message,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.resolvedBy,
    this.resolvedAt,
    this.isSynced = false,
  });

  OperatorAlert copyWith({
    String? id,
    String? operatorEmail,
    String? machineId,
    String? tenantId,
    OperatorAlertType? alertType,
    String? message,
    OperatorAlertPriority? priority,
    OperatorAlertStatus? status,
    DateTime? createdAt,
    String? acknowledgedBy,
    DateTime? acknowledgedAt,
    String? resolvedBy,
    DateTime? resolvedAt,
    bool? isSynced,
  }) {
    return OperatorAlert(
      id: id ?? this.id,
      operatorEmail: operatorEmail ?? this.operatorEmail,
      machineId: machineId ?? this.machineId,
      tenantId: tenantId ?? this.tenantId,
      alertType: alertType ?? this.alertType,
      message: message ?? this.message,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      acknowledgedBy: acknowledgedBy ?? this.acknowledgedBy,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      resolvedBy: resolvedBy ?? this.resolvedBy,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  @override
  List<Object?> get props => [
        id,
        operatorEmail,
        machineId,
        tenantId,
        alertType,
        message,
        priority,
        status,
        createdAt,
        acknowledgedBy,
        acknowledgedAt,
        resolvedBy,
        resolvedAt,
        isSynced,
      ];

  // Firestore conversion
  factory OperatorAlert.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    // Handle required fields with null-safety
    final operatorEmail = data['operatorEmail'] as String? ?? '';
    final machineId = data['machineId'] as String? ?? '';
    final tenantId = data['tenantId'] as String? ?? '';
    final message = data['message'] as String? ?? '';
    
    // Handle Timestamp conversions with null-safety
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
    
    DateTime? acknowledgedAt;
    try {
      final acknowledgedAtStamp = data['acknowledgedAt'] as Timestamp?;
      if (acknowledgedAtStamp != null) {
        acknowledgedAt = acknowledgedAtStamp.toDate();
      }
    } catch (e) {
      acknowledgedAt = null;
    }
    
    DateTime? resolvedAt;
    try {
      final resolvedAtStamp = data['resolvedAt'] as Timestamp?;
      if (resolvedAtStamp != null) {
        resolvedAt = resolvedAtStamp.toDate();
      }
    } catch (e) {
      resolvedAt = null;
    }
    
    return OperatorAlert(
      id: doc.id,
      operatorEmail: operatorEmail,
      machineId: machineId,
      tenantId: tenantId,
      alertType: OperatorAlertType.values.firstWhere(
        (e) => e.name == (data['alertType'] as String? ?? 'other'),
        orElse: () => OperatorAlertType.other,
      ),
      message: message,
      priority: OperatorAlertPriority.values.firstWhere(
        (e) => e.name == (data['priority'] as String? ?? 'medium'),
        orElse: () => OperatorAlertPriority.medium,
      ),
      status: OperatorAlertStatus.values.firstWhere(
        (e) => e.name == (data['status'] as String? ?? 'sent'),
        orElse: () => OperatorAlertStatus.sent,
      ),
      createdAt: createdAt,
      acknowledgedBy: data['acknowledgedBy'] as String?,
      acknowledgedAt: acknowledgedAt,
      resolvedBy: data['resolvedBy'] as String?,
      resolvedAt: resolvedAt,
      isSynced: data['isSynced'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'operatorEmail': operatorEmail,
      'machineId': machineId,
      'tenantId': tenantId,
      'alertType': alertType.name,
      'message': message,
      'priority': priority.name,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'acknowledgedBy': acknowledgedBy,
      'acknowledgedAt': acknowledgedAt != null
          ? Timestamp.fromDate(acknowledgedAt!)
          : null,
      'resolvedBy': resolvedBy,
      'resolvedAt': resolvedAt != null
          ? Timestamp.fromDate(resolvedAt!)
          : null,
      'isSynced': isSynced,
    };
  }

  String get alertTypeLabel {
    switch (alertType) {
      case OperatorAlertType.safety:
        return 'Safety';
      case OperatorAlertType.equipmentFailure:
        return 'Equipment Failure';
      case OperatorAlertType.qualityIssue:
        return 'Quality Issue';
      case OperatorAlertType.other:
        return 'Other';
    }
  }

  String get priorityLabel {
    switch (priority) {
      case OperatorAlertPriority.high:
        return 'High';
      case OperatorAlertPriority.medium:
        return 'Medium';
      case OperatorAlertPriority.low:
        return 'Low';
    }
  }

  String get statusLabel {
    switch (status) {
      case OperatorAlertStatus.sent:
        return 'Sent';
      case OperatorAlertStatus.acknowledged:
        return 'Acknowledged';
      case OperatorAlertStatus.resolved:
        return 'Resolved';
    }
  }
}
