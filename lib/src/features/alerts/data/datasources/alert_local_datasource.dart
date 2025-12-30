import 'dart:convert';
import '../../domain/entities/alert.dart';
import '../../../../core/database/storage_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../dashboard/domain/entities/machine.dart';

class AlertLocalDataSource {
  Future<void> saveAlert(Alert alert) async {
    await StorageService.save(
      AppConstants.alertsBox,
      alert.id,
      {
        'id': alert.id,
        'machineId': alert.machineId,
        'tenantId': alert.tenantId,
        'title': alert.title,
        'message': alert.message,
        'status': alert.status.name,
        'acknowledgedBy': alert.acknowledgedBy,
        'acknowledgedAt': alert.acknowledgedAt?.toIso8601String(),
        'createdAt': alert.createdAt.toIso8601String(),
        'isSynced': alert.isSynced,
      },
    );
  }

  Future<Alert?> getAlertById(String id) async {
    try {
      final box = StorageService.alertsBox;
      final json = box.get(id);
      if (json == null) return null;
      
      final data = json is String 
          ? JsonUtils.safeJsonDecode(json)
          : JsonUtils.ensureStringMap(json);
      return _fromJson(data);
    } catch (e) {
      print('Error loading alert $id: $e');
      return null;
    }
  }

  Future<List<Alert>> getAlerts(String tenantId, {AlertStatus? status}) async {
    final box = StorageService.alertsBox;
    final alerts = <Alert>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        if (data['tenantId'] == tenantId) {
          final alert = _fromJson(data);
          if (status == null || alert.status == status) {
            alerts.add(alert);
          }
        }
      } catch (e) {
        print('Error loading alert $key: $e');
        continue;
      }
    }
    
    alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return alerts;
  }

  Future<List<String>> getMachineIds(String tenantId) async {
    final box = StorageService.machinesBox;
    final machineIds = <String>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        if (data['tenantId'] == tenantId) {
          machineIds.add(data['id'] as String);
        }
      } catch (e) {
        print('Error loading machine $key: $e');
        continue;
      }
    }
    
    return machineIds;
  }

  Alert _fromJson(Map<String, dynamic> json) {
    return Alert(
      id: json['id'] as String,
      machineId: json['machineId'] as String,
      tenantId: json['tenantId'] as String,
      title: json['title'] as String,
      message: json['message'] as String,
      status: AlertStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => AlertStatus.created,
      ),
      acknowledgedBy: json['acknowledgedBy'] as String?,
      acknowledgedAt: json['acknowledgedAt'] != null
          ? DateTime.parse(json['acknowledgedAt'] as String)
          : null,
      createdAt: DateTime.parse(json['createdAt'] as String),
      isSynced: json['isSynced'] as bool? ?? false,
    );
  }
}
