import 'package:equatable/equatable.dart';
import '../../../downtime/domain/entities/downtime_event.dart';
import '../../../maintenance/domain/entities/maintenance_task.dart';
import '../../../operator_alerts/domain/entities/operator_alert.dart';

class OperatorData extends Equatable {
  final String email;
  final String tenantId;
  final DateTime? createdAt;
  final List<DowntimeEvent> downtimeEvents;
  final List<MaintenanceTask> maintenanceTasks;
  final List<OperatorAlert> alerts;

  const OperatorData({
    required this.email,
    required this.tenantId,
    this.createdAt,
    this.downtimeEvents = const [],
    this.maintenanceTasks = const [],
    this.alerts = const [],
  });

  @override
  List<Object?> get props => [
        email,
        tenantId,
        createdAt,
        downtimeEvents,
        maintenanceTasks,
        alerts,
      ];
}
