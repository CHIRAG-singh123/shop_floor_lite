import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/responsive_utils.dart';
import '../../../../core/providers/providers.dart';
import '../../../maintenance/domain/entities/maintenance_task.dart';
import '../../presentation/providers/operator_providers.dart';

class OperatorMaintenanceTab extends ConsumerWidget {
  final String tenantId;

  const OperatorMaintenanceTab({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(allMaintenanceTasksProvider(tenantId));

    return tasksAsync.when(
      data: (tasks) {
        if (tasks.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.build_outlined, size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                Text(
                  'No maintenance tasks found',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: ResponsiveUtils.responsivePadding(context),
          itemCount: tasks.length,
          itemBuilder: (context, index) {
            final task = tasks[index] as MaintenanceTask;
            Color statusColor;
            String statusText;
            
            switch (task.status) {
              case TaskStatus.due:
                statusColor = Colors.blue;
                statusText = AppStrings.due;
                break;
              case TaskStatus.overdue:
                statusColor = Colors.red;
                statusText = AppStrings.overdue;
                break;
              case TaskStatus.done:
                statusColor = Colors.green;
                statusText = AppStrings.done;
                break;
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: statusColor.withOpacity(0.1),
                  child: Icon(
                    task.status == TaskStatus.done
                        ? Icons.check_circle
                        : Icons.build,
                    color: statusColor,
                  ),
                ),
                title: Text(
                  task.title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(task.description),
                    const SizedBox(height: 4),
                    if (task.operatorEmail != null)
                      Text(
                        'Operator: ${task.operatorEmail}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    Text(
                      'Machine: ${task.machineId}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      'Due: ${DateFormat('MMM dd, yyyy').format(task.dueDate)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (task.completedAt != null)
                      Text(
                        'Completed: ${DateFormat('MMM dd, yyyy HH:mm').format(task.completedAt!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Chip(
                      label: Text(statusText),
                      backgroundColor: statusColor.withOpacity(0.2),
                      labelStyle: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Delete Maintenance Task'),
                            content: Text('Are you sure you want to delete task "${task.title}"? This action cannot be undone.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(true),
                                style: TextButton.styleFrom(foregroundColor: Colors.red),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          try {
                            final repository = ref.read(maintenanceRepositoryProvider);
                            await repository.deleteTask(task.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Maintenance task deleted successfully')),
                              );
                              ref.invalidate(allMaintenanceTasksProvider(tenantId));
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Failed to delete maintenance task: $e')),
                              );
                            }
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Error loading maintenance tasks',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => ref.invalidate(allMaintenanceTasksProvider(tenantId)),
              child: const Text(AppStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}
