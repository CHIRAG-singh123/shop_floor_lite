import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

final shiftSummaryProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final userAsync = ref.watch(currentUserProvider);
  final user = await userAsync.value;
  if (user == null) return {};
  
  final reportsRepo = ref.watch(reportsRepositoryProvider);
  return await reportsRepo.getShiftSummary(user.tenantId);
});
