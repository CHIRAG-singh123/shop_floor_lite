import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/providers.dart';
import '../../../../features/auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/operator_alert.dart';

final operatorAlertsProvider = FutureProvider.family<List<OperatorAlert>, String>((ref, tenantId) async {
  final repository = ref.watch(operatorAlertRepositoryProvider);
  return await repository.getAlerts(tenantId);
});

final operatorAlertsByOperatorProvider = FutureProvider.family<List<OperatorAlert>, Map<String, String>>((ref, params) async {
  final repository = ref.watch(operatorAlertRepositoryProvider);
  return await repository.getAlerts(
    params['tenantId']!,
    operatorEmail: params['operatorEmail'],
  );
});

final operatorAlertsByMachineProvider = FutureProvider.family<List<OperatorAlert>, Map<String, String>>((ref, params) async {
  final repository = ref.watch(operatorAlertRepositoryProvider);
  return await repository.getAlerts(
    params['tenantId']!,
    machineId: params['machineId'],
  );
});
