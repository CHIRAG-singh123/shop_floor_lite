import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;
import '../../../../core/utils/responsive_utils.dart';
import '../../../../core/widgets/responsive_image.dart';
import '../../../downtime/domain/entities/downtime_event.dart';
import '../providers/history_providers.dart';

class DowntimeHistoryList extends ConsumerWidget {
  const DowntimeHistoryList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(historyFiltersProvider);
    final downtimeAsync = ref.watch(downtimeHistoryProvider(filters.hasFilters ? filters : null));

    return downtimeAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.history, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                Text(
                  AppStrings.noHistoryFound,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'No downtime events found for the selected filters',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(downtimeHistoryProvider(filters.hasFilters ? filters : null));
          },
          child: ListView.builder(
            padding: ResponsiveUtils.responsivePadding(context),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              return _DowntimeEventCard(event: event);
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
                ref.invalidate(downtimeHistoryProvider(filters.hasFilters ? filters : null));
              },
              child: const Text(AppStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _DowntimeEventCard extends StatefulWidget {
  final DowntimeEvent event;

  const _DowntimeEventCard({required this.event});

  @override
  State<_DowntimeEventCard> createState() => _DowntimeEventCardState();
}

class _DowntimeEventCardState extends State<_DowntimeEventCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final duration = event.duration;

    final isMobile = ResponsiveUtils.isMobile(context);
    
    return Card(
      margin: EdgeInsets.only(bottom: isMobile ? 8 : 12),
      child: ExpansionTile(
        leading: Icon(
          Icons.timer,
          color: event.endTime == null ? Colors.orange : Colors.green,
          size: isMobile ? 20 : 24,
        ),
        title: Text(
          event.machineId,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 14, tablet: 16, desktop: 18),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Duration: ${AppDateUtils.DateUtils.formatDuration(duration)}',
              style: TextStyle(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
            if (event.reasonLabel != null)
              Text(
                'Reason: ${event.reasonLabel}',
                style: TextStyle(
                  fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                ),
              ),
            Text(
              'Started: ${AppDateUtils.DateUtils.formatDateTime(event.startTime)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 11, tablet: 12, desktop: 13),
              ),
            ),
          ],
        ),
        trailing: event.isSynced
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
                _buildDetailRow(context, 'Machine ID', event.machineId),
                _buildDetailRow(context, 'Start Time', AppDateUtils.DateUtils.formatDateTime(event.startTime)),
                if (event.endTime != null)
                  _buildDetailRow(context, 'End Time', AppDateUtils.DateUtils.formatDateTime(event.endTime!)),
                _buildDetailRow(context, 'Duration', AppDateUtils.DateUtils.formatDuration(duration)),
                if (event.reasonCode != null)
                  _buildDetailRow(context, 'Reason Code', event.reasonCode!),
                if (event.reasonLabel != null)
                  _buildDetailRow(context, 'Reason', event.reasonLabel!),
                if (event.subReasonCode != null)
                  _buildDetailRow(context, 'Sub-Reason Code', event.subReasonCode!),
                if (event.subReasonLabel != null)
                  _buildDetailRow(context, 'Sub-Reason', event.subReasonLabel!),
                _buildDetailRow(context, 'Created', AppDateUtils.DateUtils.formatDateTime(event.createdAt)),
                _buildDetailRow(context, 'Synced', event.isSynced ? 'Yes' : 'No'),
                if (event.photoBase64 != null || event.localImagePath != null) ...[
                  SizedBox(height: isMobile ? 12 : 16),
                  const Divider(),
                  SizedBox(height: isMobile ? 6 : 8),
                  Text(
                    'Photo:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: ResponsiveUtils.responsiveFontSize(context, mobile: 14, tablet: 16, desktop: 18),
                    ),
                  ),
                  SizedBox(height: isMobile ? 6 : 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final imageHeight = isMobile 
                          ? constraints.maxWidth * 0.6
                          : 200.0;
                      return ResponsiveImage(
                        base64: event.photoBase64,
                        localPath: event.localImagePath,
                        imageUrl: event.imageUrl, // Firebase Storage URL (web)
                        height: imageHeight,
                        width: double.infinity,
                      );
                    },
                  ),
                ],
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
