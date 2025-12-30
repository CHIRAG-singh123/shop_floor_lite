import '../../../downtime/domain/entities/downtime_event.dart';
import '../../../alerts/domain/entities/alert.dart';
import '../../../alerts/domain/entities/alert.dart' show AlertStatus;
import '../../../downtime/data/repositories/downtime_repository.dart';
import '../../../alerts/data/repositories/alert_repository.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;

class ReportsRepository {
  final DowntimeRepository _downtimeRepository;
  final AlertRepository _alertRepository;

  ReportsRepository({
    required DowntimeRepository downtimeRepository,
    required AlertRepository alertRepository,
  })  : _downtimeRepository = downtimeRepository,
        _alertRepository = alertRepository;

  // OEE Proxy (Availability): (Total Time - Downtime) / Total Time
  Future<double> calculateOEE(String tenantId, {DateTime? startDate, DateTime? endDate}) async {
    final now = DateTime.now();
    final start = startDate ?? AppDateUtils.DateUtils.getStartOfDay(now);
    final end = endDate ?? now;

    final totalTime = end.difference(start).inMinutes;
    if (totalTime == 0) return 0.0;

    // Use repository to get data from Firebase first (with local fallback)
    final downtimeEvents = await _downtimeRepository.getDowntimeEvents(tenantId);
    final relevantEvents = downtimeEvents.where((e) {
      if (e.endTime == null) return false;
      return e.startTime.isAfter(start) && e.endTime!.isBefore(end);
    }).toList();

    final totalDowntime = relevantEvents.fold<int>(
      0,
      (sum, e) => sum + e.duration.inMinutes,
    );

    final availability = (totalTime - totalDowntime) / totalTime;
    return availability.clamp(0.0, 1.0);
  }

  // MTTR (Mean Time To Repair): Average duration of downtime events
  Future<Duration> calculateMTTR(String tenantId, {DateTime? startDate, DateTime? endDate}) async {
    final now = DateTime.now();
    final start = startDate ?? AppDateUtils.DateUtils.getStartOfDay(now);
    final end = endDate ?? now;

    // Use repository to get data from Firebase first (with local fallback)
    final downtimeEvents = await _downtimeRepository.getDowntimeEvents(tenantId);
    final relevantEvents = downtimeEvents.where((e) {
      if (e.endTime == null) return false;
      return e.startTime.isAfter(start) && e.endTime!.isBefore(end);
    }).toList();

    if (relevantEvents.isEmpty) return Duration.zero;

    final totalDuration = relevantEvents.fold<int>(
      0,
      (sum, e) => sum + e.duration.inMinutes,
    );

    final averageMinutes = totalDuration / relevantEvents.length;
    return Duration(minutes: averageMinutes.round());
  }

  // Open Alerts: Count of uncleared alerts
  Future<int> getOpenAlertsCount(String tenantId) async {
    // Use repository to get data from Firebase first (with local fallback)
    final alerts = await _alertRepository.getAlerts(tenantId);
    return alerts.where((a) => a.status != AlertStatus.cleared).length;
  }

  Future<Map<String, dynamic>> getShiftSummary(String tenantId) async {
    final now = DateTime.now();
    final startOfDay = AppDateUtils.DateUtils.getStartOfDay(now);

    final oee = await calculateOEE(tenantId, startDate: startOfDay, endDate: now);
    final mttr = await calculateMTTR(tenantId, startDate: startOfDay, endDate: now);
    final openAlerts = await getOpenAlertsCount(tenantId);

    return {
      'oee': oee,
      'mttr': mttr,
      'openAlerts': openAlerts,
    };
  }
}
