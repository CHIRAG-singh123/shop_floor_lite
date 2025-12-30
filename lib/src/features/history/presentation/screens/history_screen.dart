import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/providers/providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../operator_management/presentation/providers/operator_providers.dart';
import '../providers/history_providers.dart';
import '../widgets/downtime_history_list.dart';
import '../widgets/maintenance_history_list.dart';
import '../widgets/alerts_history_list.dart';
import '../widgets/history_filters.dart';
import '../../domain/models/history_filters.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refreshData(HistoryFilters filters) async {
    if (_isRefreshing) return;
    
    setState(() => _isRefreshing = true);
    try {
      // Refresh all history providers
      final filtersParam = filters.hasFilters ? filters : null;
      ref.invalidate(downtimeHistoryProvider(filtersParam));
      ref.invalidate(maintenanceHistoryProvider(filtersParam));
      ref.invalidate(alertsHistoryProvider(filtersParam));
      
      // Wait a bit for the providers to refresh
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('History refreshed successfully'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error refreshing history: $e'),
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
    final filters = ref.watch(historyFiltersProvider);
    final userAsync = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.history),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: AppStrings.downtime),
            Tab(text: AppStrings.maintenance),
            Tab(text: AppStrings.alerts),
          ],
        ),
        actions: [
          // Refresh button
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _isRefreshing ? null : () => _refreshData(filters),
          ),
          // Operator selector for supervisors
          userAsync.when(
            data: (user) {
              if (user != null && user.role == UserRole.supervisor) {
                return _OperatorSelector(ref: ref, tenantId: user.tenantId);
              }
              return const SizedBox.shrink();
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFiltersDialog(context),
            tooltip: AppStrings.filter,
          ),
          if (filters.hasFilters)
            IconButton(
              icon: const Icon(Icons.clear_all),
              onPressed: () {
                ref.read(historyFiltersProvider.notifier).state = const HistoryFilters();
              },
              tooltip: AppStrings.clearFilters,
            ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          DowntimeHistoryList(),
          MaintenanceHistoryList(),
          AlertsHistoryList(),
        ],
      ),
    );
  }

  void _showFiltersDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const HistoryFiltersDialog(),
    );
  }
}

class _OperatorSelector extends ConsumerWidget {
  final WidgetRef ref;
  final String tenantId;

  const _OperatorSelector({required this.ref, required this.tenantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedOperatorEmail = ref.watch(selectedOperatorEmailProvider);
    final operatorsAsync = ref.watch(allOperatorsProvider(tenantId));

    return operatorsAsync.when(
      data: (operators) {
        if (operators.isEmpty) {
          return const SizedBox.shrink();
        }

        return PopupMenuButton<String>(
          tooltip: 'Select Operator',
          onSelected: (email) {
            ref.read(selectedOperatorEmailProvider.notifier).state = email;
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: '',
              child: Text('All Operators'),
            ),
            ...operators.map((op) {
              final email = op['email'] as String? ?? '';
              return PopupMenuItem(
                value: email,
                child: Text(email),
              );
            }),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.people, size: 20),
                const SizedBox(width: 4),
                Text(
                  selectedOperatorEmail.isEmpty
                      ? 'All'
                      : selectedOperatorEmail.split('@').first,
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
