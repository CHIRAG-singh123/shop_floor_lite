import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../../core/providers/providers.dart';
import '../../domain/models/history_filters.dart';
import '../../../downtime/domain/entities/downtime_event.dart';
import '../../../maintenance/domain/entities/maintenance_task.dart';
import '../../../alerts/domain/entities/alert.dart';

/// Provider for downtime history
final downtimeHistoryProvider = FutureProvider.family<List<DowntimeEvent>, HistoryFilters?>((ref, filters) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return [];
  
  final historyRepo = ref.watch(historyRepositoryProvider);
  // For operators, filter by their email. For supervisors, use selected operator or see all.
  String? operatorEmail;
  if (user.role == UserRole.operator) {
    operatorEmail = user.email;
  } else {
    // Supervisor: use selected operator email if any, otherwise see all
    final selectedEmail = ref.watch(selectedOperatorEmailProvider);
    operatorEmail = selectedEmail.isEmpty ? null : selectedEmail;
  }
  return await historyRepo.getDowntimeHistory(
    user.tenantId,
    filters: filters,
    operatorEmail: operatorEmail,
  );
});

/// Provider for maintenance history
final maintenanceHistoryProvider = FutureProvider.family<List<MaintenanceTask>, HistoryFilters?>((ref, filters) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return [];
  
  final historyRepo = ref.watch(historyRepositoryProvider);
  // For operators, filter by their email. For supervisors, use selected operator or see all.
  String? operatorEmail;
  if (user.role == UserRole.operator) {
    operatorEmail = user.email;
  } else {
    // Supervisor: use selected operator email if any, otherwise see all
    final selectedEmail = ref.watch(selectedOperatorEmailProvider);
    operatorEmail = selectedEmail.isEmpty ? null : selectedEmail;
  }
  return await historyRepo.getMaintenanceHistory(
    user.tenantId,
    filters: filters,
    operatorEmail: operatorEmail,
  );
});

/// Provider for alerts history
final alertsHistoryProvider = FutureProvider.family<List<Alert>, HistoryFilters?>((ref, filters) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return [];
  
  final historyRepo = ref.watch(historyRepositoryProvider);
  // For operators, filter by their email. For supervisors, use selected operator or see all.
  // Note: Regular alerts might not have operatorEmail, but operator alerts do
  String? operatorEmail;
  if (user.role == UserRole.operator) {
    operatorEmail = user.email;
  } else {
    // Supervisor: use selected operator email if any, otherwise see all
    final selectedEmail = ref.watch(selectedOperatorEmailProvider);
    operatorEmail = selectedEmail.isEmpty ? null : selectedEmail;
  }
  return await historyRepo.getAlertsHistory(
    user.tenantId,
    filters: filters,
    operatorEmail: operatorEmail,
  );
});

/// Provider for machine names (for filter dropdown)
final machineNamesProvider = FutureProvider<List<String>>((ref) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return [];
  
  final historyRepo = ref.watch(historyRepositoryProvider);
  return await historyRepo.getMachineNames(user.tenantId);
});

/// State provider for current filters
final historyFiltersProvider = StateProvider<HistoryFilters>((ref) => const HistoryFilters());

/// State provider for selected operator email (for supervisors viewing operator history)
final selectedOperatorEmailProvider = StateProvider<String>((ref) => '');
