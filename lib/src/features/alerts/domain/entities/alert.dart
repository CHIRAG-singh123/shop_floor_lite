import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum AlertStatus { created, acknowledged, cleared }

class Alert extends Equatable {
  final String id;
  final String machineId;
  final String tenantId;
  final String title;
  final String message;
  final AlertStatus status;
  final String? acknowledgedBy;
  final DateTime? acknowledgedAt;
  final DateTime createdAt;
  final bool isSynced;

  const Alert({
    required this.id,
    required this.machineId,
    required this.tenantId,
    required this.title,
    required this.message,
    required this.status,
    this.acknowledgedBy,
    this.acknowledgedAt,
    required this.createdAt,
    this.isSynced = false,
  });

  Alert copyWith({
    String? id,
    String? machineId,
    String? tenantId,
    String? title,
    String? message,
    AlertStatus? status,
    String? acknowledgedBy,
    DateTime? acknowledgedAt,
    DateTime? createdAt,
    bool? isSynced,
  }) {
    return Alert(
      id: id ?? this.id,
      machineId: machineId ?? this.machineId,
      tenantId: tenantId ?? this.tenantId,
      title: title ?? this.title,
      message: message ?? this.message,
      status: status ?? this.status,
      acknowledgedBy: acknowledgedBy ?? this.acknowledgedBy,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      createdAt: createdAt ?? this.createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  @override
  List<Object?> get props => [
        id,
        machineId,
        tenantId,
        title,
        message,
        status,
        acknowledgedBy,
        acknowledgedAt,
        createdAt,
        isSynced,
      ];

  // Firestore conversion
  factory Alert.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    // Handle required fields with null-safety
    final machineId = data['machineId'] as String? ?? '';
    final tenantId = data['tenantId'] as String? ?? '';
    final title = data['title'] as String? ?? 'Alert';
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
    
    return Alert(
      id: doc.id,
      machineId: machineId,
      tenantId: tenantId,
      title: title,
      message: message,
      status: AlertStatus.values.firstWhere(
        (e) => e.name == (data['status'] as String? ?? 'created'),
        orElse: () => AlertStatus.created,
      ),
      acknowledgedBy: data['acknowledgedBy'] as String?,
      acknowledgedAt: acknowledgedAt,
      createdAt: createdAt,
      isSynced: data['isSynced'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'machineId': machineId,
      'tenantId': tenantId,
      'title': title,
      'message': message,
      'status': status.name,
      'acknowledgedBy': acknowledgedBy,
      'acknowledgedAt': acknowledgedAt != null
          ? Timestamp.fromDate(acknowledgedAt!)
          : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'isSynced': isSynced,
    };
  }
}
