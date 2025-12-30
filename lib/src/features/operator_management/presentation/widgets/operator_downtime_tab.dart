import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/date_utils.dart' as date_utils;
import '../../../../core/utils/responsive_utils.dart';
import '../../../../core/providers/providers.dart';
import '../../../downtime/domain/entities/downtime_event.dart';
import '../../presentation/providers/operator_providers.dart';

class OperatorDowntimeTab extends ConsumerWidget {
  final String tenantId;

  const OperatorDowntimeTab({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downtimeAsync = ref.watch(allDowntimeEventsProvider(tenantId));

    return downtimeAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.timer_off, size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                Text(
                  'No downtime events found',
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
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index] as DowntimeEvent;
            final duration = event.endTime != null
                ? event.endTime!.difference(event.startTime)
                : DateTime.now().difference(event.startTime);

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.orange.withOpacity(0.1),
                  child: const Icon(Icons.timer, color: Colors.orange),
                ),
                title: Text(
                  'Machine: ${event.machineId}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (event.operatorEmail != null)
                      Text('Operator: ${event.operatorEmail}'),
                    if (event.reasonLabel != null)
                      Text('Reason: ${event.reasonLabel}'),
                    if (event.subReasonLabel != null)
                      Text('Sub-reason: ${event.subReasonLabel}'),
                    Text(
                      'Duration: ${date_utils.DateUtils.formatDuration(duration)}',
                    ),
                    Text(
                      'Started: ${DateFormat('MMM dd, yyyy HH:mm').format(event.startTime)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (event.endTime == null)
                      const Chip(
                        label: Text('Active'),
                        backgroundColor: Colors.orange,
                      ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Delete Downtime Event'),
                            content: const Text('Are you sure you want to delete this downtime event? This action cannot be undone.'),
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
                            final repository = ref.read(downtimeRepositoryProvider);
                            await repository.deleteDowntimeEvent(event.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Downtime event deleted successfully')),
                              );
                              ref.invalidate(allDowntimeEventsProvider(tenantId));
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Failed to delete downtime event: $e')),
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
              'Error loading downtime events',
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
              onPressed: () => ref.invalidate(allDowntimeEventsProvider(tenantId)),
              child: const Text(AppStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}
