import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/responsive_utils.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';
import '../widgets/operator_list_tab.dart';
import '../widgets/operator_downtime_tab.dart';
import '../widgets/operator_history_tab.dart';
import '../providers/operator_providers.dart';

class OperatorManagementScreen extends ConsumerStatefulWidget {
  final int? initialTabIndex;

  const OperatorManagementScreen({
    super.key,
    this.initialTabIndex,
  });

  @override
  ConsumerState<OperatorManagementScreen> createState() => _OperatorManagementScreenState();
}

class _OperatorManagementScreenState extends ConsumerState<OperatorManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    final initialIndex = widget.initialTabIndex ?? 0;
    _tabController = TabController(
      length: 3,
      initialIndex: initialIndex.clamp(0, 2),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refreshData(String tenantId) async {
    if (_isRefreshing) return;
    
    setState(() => _isRefreshing = true);
    try {
      final currentTab = _tabController.index;
      
      // Refresh providers based on current tab
      if (currentTab == 0) {
        // Operators tab
        ref.invalidate(allOperatorsProvider(tenantId));
      } else if (currentTab == 1) {
        // Downtime tab
        ref.invalidate(allDowntimeEventsProvider(tenantId));
      } else if (currentTab == 2) {
        // History tab - refresh all related providers
        ref.invalidate(allDowntimeEventsProvider(tenantId));
        ref.invalidate(allMaintenanceTasksProvider(tenantId));
        ref.invalidate(allOperatorAlertsProvider(tenantId));
      }
      
      // Wait a bit for the providers to refresh
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data refreshed successfully'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error refreshing data: $e'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.operatorManagement),
        actions: [
          userAsync.when(
            data: (user) {
              if (user != null && user.role == UserRole.supervisor) {
                return IconButton(
                  icon: _isRefreshing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: _isRefreshing ? null : () => _refreshData(user.tenantId),
                );
              }
              return const SizedBox.shrink();
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: userAsync.when(
        data: (user) {
          if (user == null) {
            return const Center(child: Text('User not found'));
          }
          // Only supervisors can access operator management
          if (user.role != UserRole.supervisor) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'Access Denied',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Only supervisors can access operator management',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            );
          }
          return Column(
            children: [
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: const [
                  Tab(icon: Icon(Icons.people), text: AppStrings.operators),
                  Tab(icon: Icon(Icons.timer), text: AppStrings.allDowntime),
                  Tab(icon: Icon(Icons.history), text: AppStrings.history),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    OperatorListTab(tenantId: user.tenantId),
                    OperatorDowntimeTab(tenantId: user.tenantId),
                    OperatorHistoryTab(tenantId: user.tenantId),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Text('Error: ${error.toString()}'),
        ),
      ),
    );
  }
}
