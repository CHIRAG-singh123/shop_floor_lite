import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/machine.dart';

final machinesProvider = FutureProvider<List<Machine>>((ref) async {
  final userAsync = ref.watch(currentUserProvider);
  final user = await userAsync.value;
  if (user == null) return [];
  
  final machineRepo = ref.watch(machineRepositoryProvider);
  return await machineRepo.getMachines(user.tenantId);
});

final machineProvider = FutureProvider.family<Machine?, String>((ref, machineId) async {
  final userAsync = ref.watch(currentUserProvider);
  final user = await userAsync.value;
  if (user == null) return null;
  
  final machineRepo = ref.watch(machineRepositoryProvider);
  return await machineRepo.getMachineById(machineId, user.tenantId);
});
