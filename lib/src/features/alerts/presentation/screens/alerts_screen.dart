import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/providers/providers.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;
import '../../../../core/utils/responsive_utils.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/alert.dart';
import '../providers/alert_providers.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAlertGeneration();
    });
  }

  Future<void> _startAlertGeneration() async {
    final user = await ref.read(currentUserProvider.future);
    if (user != null) {
      final alertRepo = ref.read(alertRepositoryProvider);
      alertRepo.startAlertGeneration(user.tenantId);
    }
  }

  @override
  void dispose() {
    final alertRepo = ref.read(alertRepositoryProvider);
    alertRepo.stopAlertGeneration();
    super.dispose();
  }

  Future<void> _refreshData() async {
    if (_isRefreshing) return;
    
    setState(() => _isRefreshing = true);
    try {
      // Invalidate the provider to trigger refresh
      ref.invalidate(alertsProvider);
      
      // Wait for the provider to actually complete refreshing
      await ref.read(alertsProvider.future);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Alerts refreshed successfully'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error refreshing alerts: $e'),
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
    final alertsAsync = ref.watch(alertsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.alerts),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _isRefreshing ? null : _refreshData,
          ),
        ],
      ),
      body: alertsAsync.when(
        data: (alerts) {
          if (alerts.isEmpty) {
            return Center(
              child: Text(
                AppStrings.noData,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(alertsProvider);
            },
            child: ListView.builder(
              padding: ResponsiveUtils.responsivePadding(context),
              itemCount: alerts.length,
              itemBuilder: (context, index) {
                final alert = alerts[index];
                return _AlertCard(alert: alert);
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Text(
            error.toString(),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ),
    );
  }
}

class _AlertCard extends ConsumerWidget {
  final Alert alert;

  const _AlertCard({required this.alert});

  Color _getStatusColor() {
    switch (alert.status) {
      case AlertStatus.created:
        return Colors.red;
      case AlertStatus.acknowledged:
        return Colors.orange;
      case AlertStatus.cleared:
        return Colors.green;
    }
  }

  String _getStatusText() {
    switch (alert.status) {
      case AlertStatus.created:
        return AppStrings.created;
      case AlertStatus.acknowledged:
        return AppStrings.acknowledged;
      case AlertStatus.cleared:
        return AppStrings.cleared;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColor = _getStatusColor();
    
    return Card(
      margin: EdgeInsets.only(
        bottom: ResponsiveUtils.isMobile(context) ? 12 : 16,
      ),
      child: Padding(
        padding: ResponsiveUtils.cardPadding(context),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status indicator
            Container(
              margin: const EdgeInsets.only(right: 12, top: 4),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
            ),
            // Main content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    alert.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    alert.message,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Machine: ${alert.machineId}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Created: ${AppDateUtils.DateUtils.formatDateTime(alert.createdAt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (alert.acknowledgedBy != null) ...[
                    Text(
                      'Acknowledged by: ${alert.acknowledgedBy}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            // Status badge and button
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor, width: 1),
                  ),
                  child: Text(
                    _getStatusText(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
                if (alert.status == AlertStatus.created) ...[
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () => _acknowledgeAlert(context, ref),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text(
                      AppStrings.acknowledge,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _acknowledgeAlert(BuildContext context, WidgetRef ref) async {
    final user = await ref.read(currentUserProvider.future);
    if (user == null) return;

    try {
      final alertRepo = ref.read(alertRepositoryProvider);
      await alertRepo.acknowledgeAlert(alert.id, user.email, user.tenantId);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.alertAcknowledged)),
        );
        ref.invalidate(alertsProvider);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }
}
