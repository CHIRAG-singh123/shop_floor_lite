import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DowntimeEvent extends Equatable {
  final String id;
  final String machineId;
  final String tenantId;
  final String? operatorEmail; // Email of operator who created this event
  final DateTime startTime;
  final DateTime? endTime;
  final String? reasonCode;
  final String? reasonLabel;
  final String? subReasonCode;
  final String? subReasonLabel;
  final String? photoBase64;
  final String? localImagePath;
  final String? imageUrl; // Firebase Storage download URL
  final bool isSynced;
  final DateTime createdAt;

  const DowntimeEvent({
    required this.id,
    required this.machineId,
    required this.tenantId,
    this.operatorEmail,
    required this.startTime,
    this.endTime,
    this.reasonCode,
    this.reasonLabel,
    this.subReasonCode,
    this.subReasonLabel,
    this.photoBase64,
    this.localImagePath,
    this.imageUrl,
    this.isSynced = false,
    required this.createdAt,
  });

  Duration get duration {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime);
  }

  DowntimeEvent copyWith({
    String? id,
    String? machineId,
    String? tenantId,
    String? operatorEmail,
    DateTime? startTime,
    DateTime? endTime,
    String? reasonCode,
    String? reasonLabel,
    String? subReasonCode,
    String? subReasonLabel,
    String? photoBase64,
    String? localImagePath,
    String? imageUrl,
    bool? isSynced,
    DateTime? createdAt,
  }) {
    return DowntimeEvent(
      id: id ?? this.id,
      machineId: machineId ?? this.machineId,
      tenantId: tenantId ?? this.tenantId,
      operatorEmail: operatorEmail ?? this.operatorEmail,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      reasonCode: reasonCode ?? this.reasonCode,
      reasonLabel: reasonLabel ?? this.reasonLabel,
      subReasonCode: subReasonCode ?? this.subReasonCode,
      subReasonLabel: subReasonLabel ?? this.subReasonLabel,
      photoBase64: photoBase64 ?? this.photoBase64,
      localImagePath: localImagePath ?? this.localImagePath,
      imageUrl: imageUrl ?? this.imageUrl,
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
        startTime,
        endTime,
        reasonCode,
        reasonLabel,
        subReasonCode,
        subReasonLabel,
        photoBase64,
        localImagePath,
        imageUrl,
        isSynced,
        createdAt,
      ];

  // Firestore conversion
  factory DowntimeEvent.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    
    // Handle required fields with null-safety
    final machineId = data['machineId'] as String? ?? '';
    final tenantId = data['tenantId'] as String? ?? '';
    
    // Handle Timestamp conversions with null-safety
    DateTime startTime;
    try {
      final startTimeStamp = data['startTime'] as Timestamp?;
      if (startTimeStamp != null) {
        startTime = startTimeStamp.toDate();
      } else {
        // Fallback to current time if missing
        startTime = DateTime.now();
      }
    } catch (e) {
      startTime = DateTime.now();
    }
    
    DateTime? endTime;
    try {
      final endTimeStamp = data['endTime'] as Timestamp?;
      if (endTimeStamp != null) {
        endTime = endTimeStamp.toDate();
      }
    } catch (e) {
      endTime = null;
    }
    
    DateTime createdAt;
    try {
      final createdAtStamp = data['createdAt'] as Timestamp?;
      if (createdAtStamp != null) {
        createdAt = createdAtStamp.toDate();
      } else {
        createdAt = startTime; // Fallback to startTime if missing
      }
    } catch (e) {
      createdAt = startTime;
    }
    
    return DowntimeEvent(
      id: doc.id,
      machineId: machineId,
      tenantId: tenantId,
      operatorEmail: data['operatorEmail'] as String?,
      startTime: startTime,
      endTime: endTime,
      reasonCode: data['reasonCode'] as String?,
      reasonLabel: data['reasonLabel'] as String?,
      subReasonCode: data['subReasonCode'] as String?,
      subReasonLabel: data['subReasonLabel'] as String?,
      // photoBase64 is never stored in Firestore - images are local only
      photoBase64: null,
      // localImagePath is the reference to local image storage
      localImagePath: data['localImagePath'] as String?,
      imageUrl: data['imageUrl'] as String?,
      isSynced: data['isSynced'] as bool? ?? true,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    // Store only data in Firestore - images are stored only locally
    // localImagePath is a reference to the local image file
    return {
      'machineId': machineId,
      'tenantId': tenantId,
      'operatorEmail': operatorEmail,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': endTime != null ? Timestamp.fromDate(endTime!) : null,
      'reasonCode': reasonCode,
      'reasonLabel': reasonLabel,
      'subReasonCode': subReasonCode,
      'subReasonLabel': subReasonLabel,
      // Store localImagePath as reference to local image (not the image itself)
      'localImagePath': localImagePath,
      // hasImage flag indicates if an image exists locally
      'hasImage': photoBase64 != null || localImagePath != null,
      'imageUrl': imageUrl,
      'isSynced': isSynced,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
