import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;
import '../../../../core/utils/responsive_utils.dart';
import '../../../maintenance/domain/entities/maintenance_task.dart';
import '../providers/history_providers.dart';

class MaintenanceHistoryList extends ConsumerWidget {
  const MaintenanceHistoryList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(historyFiltersProvider);
    final tasksAsync = ref.watch(maintenanceHistoryProvider(filters.hasFilters ? filters : null));

    return tasksAsync.when(
      data: (tasks) {
        if (tasks.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.assignment, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                Text(
                  AppStrings.noHistoryFound,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'No maintenance tasks found for the selected filters',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(maintenanceHistoryProvider(filters.hasFilters ? filters : null));
          },
          child: ListView.builder(
            padding: ResponsiveUtils.responsivePadding(context),
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final task = tasks[index];
              return _MaintenanceTaskCard(task: task);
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
                ref.invalidate(maintenanceHistoryProvider(filters.hasFilters ? filters : null));
              },
              child: const Text(AppStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaintenanceTaskCard extends StatefulWidget {
  final MaintenanceTask task;

  const _MaintenanceTaskCard({required this.task});

  @override
  State<_MaintenanceTaskCard> createState() => _MaintenanceTaskCardState();
}

class _MaintenanceTaskCardState extends State<_MaintenanceTaskCard> {
  bool _isExpanded = false;

  Color _getStatusColor(TaskStatus status) {
    switch (status) {
      case TaskStatus.due:
        return Colors.blue;
      case TaskStatus.overdue:
        return Colors.red;
      case TaskStatus.done:
        return Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final statusColor = _getStatusColor(task.status);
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
          task.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 14, tablet: 16, desktop: 18),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.description,
              style: TextStyle(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
            SizedBox(height: isMobile ? 2 : 4),
            Text(
              'Due: ${AppDateUtils.DateUtils.formatDate(task.dueDate)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
              ),
            ),
            Text(
              'Status: ${task.status.name.toUpperCase()}',
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.bold,
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
              ),
            ),
          ],
        ),
        trailing: task.isSynced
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
                _buildDetailRow(context, 'Machine ID', task.machineId),
                _buildDetailRow(context, 'Title', task.title),
                _buildDetailRow(context, 'Description', task.description),
                _buildDetailRow(context, 'Due Date', AppDateUtils.DateUtils.formatDateTime(task.dueDate)),
                _buildDetailRow(context, 'Status', task.status.name.toUpperCase()),
                if (task.note != null)
                  _buildDetailRow(context, 'Note', task.note!),
                if (task.completedAt != null)
                  _buildDetailRow(context, 'Completed At', AppDateUtils.DateUtils.formatDateTime(task.completedAt!)),
                _buildDetailRow(context, 'Created', AppDateUtils.DateUtils.formatDateTime(task.createdAt)),
                _buildDetailRow(context, 'Synced', task.isSynced ? 'Yes' : 'No'),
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
