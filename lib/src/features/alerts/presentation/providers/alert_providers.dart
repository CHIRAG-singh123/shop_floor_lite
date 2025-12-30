import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/alert.dart';

final alertsProvider = FutureProvider<List<Alert>>((ref) async {
  final userAsync = ref.watch(currentUserProvider);
  final user = await userAsync.value;
  if (user == null) return [];
  
  final alertRepo = ref.watch(alertRepositoryProvider);
  return await alertRepo.getAlerts(user.tenantId);
});
