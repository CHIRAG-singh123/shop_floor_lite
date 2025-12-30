import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/maintenance_task.dart';

final maintenanceTasksProvider = FutureProvider.family<List<MaintenanceTask>, String>((ref, machineId) async {
  final userAsync = ref.watch(currentUserProvider);
  final user = await userAsync.value;
  if (user == null) return [];
  
  final maintenanceRepo = ref.watch(maintenanceRepositoryProvider);
  // For operators, filter by their email. For supervisors, see all.
  final operatorEmail = user.role == UserRole.operator ? user.email : null;
  return await maintenanceRepo.getTasks(
    user.tenantId,
    operatorEmail: operatorEmail,
    machineId: machineId,
  );
});
