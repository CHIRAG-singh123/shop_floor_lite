import 'dart:convert';
import '../../domain/entities/downtime_event.dart';
import '../../../../core/database/storage_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/json_utils.dart';

class DowntimeLocalDataSource {
  Future<void> saveDowntimeEvent(DowntimeEvent event) async {
    await StorageService.save(
      AppConstants.downtimeBox,
      event.id,
      {
        'id': event.id,
        'machineId': event.machineId,
        'tenantId': event.tenantId,
        'startTime': event.startTime.toIso8601String(),
        'endTime': event.endTime?.toIso8601String(),
        'reasonCode': event.reasonCode,
        'reasonLabel': event.reasonLabel,
        'subReasonCode': event.subReasonCode,
        'subReasonLabel': event.subReasonLabel,
        'photoBase64': event.photoBase64,
        'localImagePath': event.localImagePath,
        'imageUrl': event.imageUrl,
        'isSynced': event.isSynced,
        'createdAt': event.createdAt.toIso8601String(),
      },
    );
  }

  Future<DowntimeEvent?> getDowntimeEventById(String id) async {
    try {
      final box = StorageService.downtimeBox;
      final json = box.get(id);
      if (json == null) return null;
      
      final data = json is String 
          ? JsonUtils.safeJsonDecode(json)
          : JsonUtils.ensureStringMap(json);
      return _fromJson(data);
    } catch (e) {
      print('Error loading downtime event $id: $e');
      return null;
    }
  }

  Future<List<DowntimeEvent>> getDowntimeEvents(String tenantId, {String? machineId}) async {
    final box = StorageService.downtimeBox;
    final events = <DowntimeEvent>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        if (data['tenantId'] == tenantId) {
          if (machineId == null || data['machineId'] == machineId) {
            events.add(_fromJson(data));
          }
        }
      } catch (e) {
        print('Error loading downtime event $key: $e');
        continue;
      }
    }
    
    events.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return events;
  }

  DowntimeEvent _fromJson(Map<String, dynamic> json) {
    return DowntimeEvent(
      id: json['id'] as String,
      machineId: json['machineId'] as String,
      tenantId: json['tenantId'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: json['endTime'] != null ? DateTime.parse(json['endTime'] as String) : null,
      reasonCode: json['reasonCode'] as String?,
      reasonLabel: json['reasonLabel'] as String?,
      subReasonCode: json['subReasonCode'] as String?,
      subReasonLabel: json['subReasonLabel'] as String?,
      photoBase64: json['photoBase64'] as String?,
      localImagePath: json['localImagePath'] as String?,
      imageUrl: json['imageUrl'] as String?,
      isSynced: json['isSynced'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  Future<void> deleteDowntimeEvent(String eventId) async {
    final box = StorageService.downtimeBox;
    await box.delete(eventId);
  }
}
