import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;
import '../../../../core/utils/responsive_utils.dart';
import '../../../alerts/domain/entities/alert.dart';
import '../providers/history_providers.dart';

class AlertsHistoryList extends ConsumerWidget {
  const AlertsHistoryList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(historyFiltersProvider);
    final alertsAsync = ref.watch(alertsHistoryProvider(filters.hasFilters ? filters : null));

    return alertsAsync.when(
      data: (alerts) {
        if (alerts.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                Text(
                  AppStrings.noHistoryFound,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'No alerts found for the selected filters',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(alertsHistoryProvider(filters.hasFilters ? filters : null));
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Error loading history',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                ref.invalidate(alertsHistoryProvider(filters.hasFilters ? filters : null));
              },
              child: const Text(AppStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertCard extends StatefulWidget {
  final Alert alert;

  const _AlertCard({required this.alert});

  @override
  State<_AlertCard> createState() => _AlertCardState();
}

class _AlertCardState extends State<_AlertCard> {
  bool _isExpanded = false;

  Color _getStatusColor(AlertStatus status) {
    switch (status) {
      case AlertStatus.created:
        return Colors.red;
      case AlertStatus.acknowledged:
        return Colors.orange;
      case AlertStatus.cleared:
        return Colors.green;
    }
  }

  String _getStatusText(AlertStatus status) {
    switch (status) {
      case AlertStatus.created:
        return AppStrings.created;
      case AlertStatus.acknowledged:
        return AppStrings.acknowledged;
      case AlertStatus.cleared:
        return AppStrings.cleared;
    }
  }

  @override
  Widget build(BuildContext context) {
    final alert = widget.alert;
    final statusColor = _getStatusColor(alert.status);
    final isMobile = ResponsiveUtils.isMobile(context);

    return Card(
      margin: EdgeInsets.only(bottom: isMobile ? 8 : 12),
      child: ExpansionTile(
        leading: Container(
          width: isMobile ? 10 : 12,
          height: isMobile ? 10 : 12,
          decoration: BoxDecoration(
            color: statusColor,
            shape: BoxShape.circle,
          ),
        ),
        title: Text(
          alert.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 14, tablet: 16, desktop: 18),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              alert.message,
              style: TextStyle(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
            SizedBox(height: isMobile ? 2 : 4),
            Text(
              'Machine: ${alert.machineId}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
              ),
            ),
            Text(
              'Status: ${_getStatusText(alert.status)}',
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.bold,
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
              ),
            ),
            Text(
              'Created: ${AppDateUtils.DateUtils.formatDateTime(alert.createdAt)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
              ),
            ),
          ],
        ),
        trailing: alert.isSynced
            ? Icon(Icons.cloud_done, color: Colors.green, size: isMobile ? 18 : 20)
            : Icon(Icons.cloud_off, color: Colors.orange, size: isMobile ? 18 : 20),
        onExpansionChanged: (expanded) {
          setState(() {
            _isExpanded = expanded;
          });
        },
        children: [
          Padding(
            padding: ResponsiveUtils.cardPadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow(context, 'Machine ID', alert.machineId),
                _buildDetailRow(context, 'Title', alert.title),
                _buildDetailRow(context, 'Message', alert.message),
                _buildDetailRow(context, 'Status', _getStatusText(alert.status)),
                _buildDetailRow(context, 'Created', AppDateUtils.DateUtils.formatDateTime(alert.createdAt)),
                if (alert.acknowledgedBy != null)
                  _buildDetailRow(context, 'Acknowledged By', alert.acknowledgedBy!),
                if (alert.acknowledgedAt != null)
                  _buildDetailRow(context, 'Acknowledged At', AppDateUtils.DateUtils.formatDateTime(alert.acknowledgedAt!)),
                _buildDetailRow(context, 'Synced', alert.isSynced ? 'Yes' : 'No'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    final isMobile = ResponsiveUtils.isMobile(context);
    final labelWidth = isMobile ? 80.0 : 120.0;
    
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isMobile ? 3 : 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
