import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/providers/providers.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/maintenance_task.dart';
import '../providers/maintenance_providers.dart';

class MaintenanceScreen extends ConsumerWidget {
  final String machineId;

  const MaintenanceScreen({super.key, required this.machineId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(maintenanceTasksProvider(machineId));

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.maintenance),
      ),
      body: tasksAsync.when(
        data: (tasks) {
          if (tasks.isEmpty) {
            return Center(
              child: Text(
                AppStrings.noData,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final task = tasks[index];
              return _TaskCard(task: task);
            },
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

class _TaskCard extends ConsumerWidget {
  final MaintenanceTask task;

  const _TaskCard({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        title: Text(task.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(task.description),
            const SizedBox(height: 4),
            Text(
              'Due: ${AppDateUtils.DateUtils.formatDate(task.dueDate)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (task.note != null) ...[
              const SizedBox(height: 4),
              Text(
                'Note: ${task.note}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
              ),
            ],
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: statusColor, width: 1),
          ),
          child: Text(
            statusText,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        onTap: task.status != TaskStatus.done
            ? () => _showCompleteDialog(context, ref, task)
            : null,
      ),
    );
  }

  Future<void> _showCompleteDialog(
    BuildContext context,
    WidgetRef ref,
    MaintenanceTask task,
  ) async {
    final noteController = TextEditingController();
    
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete Task'),
        content: TextField(
          controller: noteController,
          decoration: const InputDecoration(
            labelText: AppStrings.addNote,
            hintText: 'Enter completion note',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppStrings.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              if (noteController.text.trim().isNotEmpty) {
                Navigator.pop(context, true);
              }
            },
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    );

    if (result == true && noteController.text.trim().isNotEmpty) {
      final user = await ref.read(currentUserProvider.future);
      if (user == null) return;

      try {
        final maintenanceRepo = ref.read(maintenanceRepositoryProvider);
        // Only set operatorEmail if user is an operator
        final operatorEmail = user.role == UserRole.operator ? user.email : null;
        await maintenanceRepo.completeTask(
          task.id,
          noteController.text.trim(),
          user.tenantId,
          operatorEmail: operatorEmail,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(AppStrings.taskCompleted)),
          );
          ref.invalidate(maintenanceTasksProvider(task.machineId));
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
}
