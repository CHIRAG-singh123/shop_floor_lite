import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../../../core/providers/providers.dart';
import '../../../../features/auth/presentation/providers/auth_providers.dart';
import '../../../../features/auth/domain/entities/user.dart';

final allOperatorsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, tenantId) async {
  debugPrint('📥 [AllOperatorsProvider] Fetching operators');
  debugPrint('   - tenantId: $tenantId');
  
  try {
    // Verify current user is supervisor
    final currentUser = await ref.watch(currentUserProvider.future);
    if (currentUser == null) {
      debugPrint('❌ [AllOperatorsProvider] No current user found');
      return [];
    }
    
    if (currentUser.role != UserRole.supervisor) {
      debugPrint('❌ [AllOperatorsProvider] User is not a supervisor (role: ${currentUser.role.name})');
      return [];
    }
    
    debugPrint('✅ [AllOperatorsProvider] User verified as supervisor');
    
    final repository = ref.watch(operatorRepositoryProvider);
    final operators = await repository.getAllOperators(tenantId);
    debugPrint('✅ [AllOperatorsProvider] Successfully fetched ${operators.length} operators');
    return operators;
  } catch (e, stackTrace) {
    debugPrint('❌ [AllOperatorsProvider] Failed to fetch operators');
    debugPrint('   Error: $e');
    debugPrint('   Stack trace: $stackTrace');
    // Return empty list on error instead of throwing
    return [];
  }
});

final allDowntimeEventsProvider = FutureProvider.family<List<dynamic>, String>((ref, tenantId) async {
  final repository = ref.watch(operatorRepositoryProvider);
  return await repository.getAllDowntimeEvents(tenantId);
});

final allMaintenanceTasksProvider = FutureProvider.family<List<dynamic>, String>((ref, tenantId) async {
  final repository = ref.watch(operatorRepositoryProvider);
  return await repository.getAllMaintenanceTasks(tenantId);
});

final allOperatorAlertsProvider = FutureProvider.family<List<dynamic>, String>((ref, tenantId) async {
  final repository = ref.watch(operatorRepositoryProvider);
  return await repository.getAllOperatorAlerts(tenantId);
});
