import '../../domain/entities/operator_alert.dart';
import '../../../../core/database/storage_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/json_utils.dart';

class OperatorAlertLocalDataSource {
  Future<void> saveAlert(OperatorAlert alert) async {
    await StorageService.save(
      AppConstants.operatorAlertsBox,
      alert.id,
      {
        'id': alert.id,
        'operatorEmail': alert.operatorEmail,
        'machineId': alert.machineId,
        'tenantId': alert.tenantId,
        'alertType': alert.alertType.name,
        'message': alert.message,
        'priority': alert.priority.name,
        'status': alert.status.name,
        'createdAt': alert.createdAt.toIso8601String(),
        'acknowledgedBy': alert.acknowledgedBy,
        'acknowledgedAt': alert.acknowledgedAt?.toIso8601String(),
        'resolvedBy': alert.resolvedBy,
        'resolvedAt': alert.resolvedAt?.toIso8601String(),
        'isSynced': alert.isSynced,
      },
    );
  }

  Future<OperatorAlert?> getAlertById(String id) async {
    try {
      final box = StorageService.operatorAlertsBox;
      final json = box.get(id);
      if (json == null) return null;
      
      final data = json is String 
          ? JsonUtils.safeJsonDecode(json)
          : JsonUtils.ensureStringMap(json);
      return _fromJson(data);
    } catch (e) {
      print('Error loading operator alert $id: $e');
      return null;
    }
  }

  Future<List<OperatorAlert>> getAlerts(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
    OperatorAlertStatus? status,
  }) async {
    final box = StorageService.operatorAlertsBox;
    final alerts = <OperatorAlert>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        
        if (data['tenantId'] != tenantId) continue;
        if (operatorEmail != null && data['operatorEmail'] != operatorEmail) continue;
        if (machineId != null && data['machineId'] != machineId) continue;
        
        final alert = _fromJson(data);
        if (status == null || alert.status == status) {
          alerts.add(alert);
        }
      } catch (e) {
        print('Error loading operator alert $key: $e');
        continue;
      }
    }
    
    alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return alerts;
  }

  OperatorAlert _fromJson(Map<String, dynamic> json) {
    return OperatorAlert(
      id: json['id'] as String,
      operatorEmail: json['operatorEmail'] as String,
      machineId: json['machineId'] as String,
      tenantId: json['tenantId'] as String,
      alertType: OperatorAlertType.values.firstWhere(
        (e) => e.name == json['alertType'],
        orElse: () => OperatorAlertType.other,
      ),
      message: json['message'] as String,
      priority: OperatorAlertPriority.values.firstWhere(
        (e) => e.name == json['priority'],
        orElse: () => OperatorAlertPriority.medium,
      ),
      status: OperatorAlertStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => OperatorAlertStatus.sent,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
      acknowledgedBy: json['acknowledgedBy'] as String?,
      acknowledgedAt: json['acknowledgedAt'] != null
          ? DateTime.parse(json['acknowledgedAt'] as String)
          : null,
      resolvedBy: json['resolvedBy'] as String?,
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.parse(json['resolvedAt'] as String)
          : null,
      isSynced: json['isSynced'] as bool? ?? false,
    );
  }

  Future<void> deleteAlert(String alertId) async {
    final box = StorageService.operatorAlertsBox;
    await box.delete(alertId);
  }
}
