import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/date_utils.dart' as AppDateUtils;
import '../providers/history_providers.dart';
import '../../domain/models/history_filters.dart';

class HistoryFiltersDialog extends ConsumerStatefulWidget {
  const HistoryFiltersDialog({super.key});

  @override
  ConsumerState<HistoryFiltersDialog> createState() => _HistoryFiltersDialogState();
}

class _HistoryFiltersDialogState extends ConsumerState<HistoryFiltersDialog> {
  late HistoryFilters _filters;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _selectedMachine;
  String? _selectedStatus;
  String? _searchQuery;

  @override
  void initState() {
    super.initState();
    _filters = ref.read(historyFiltersProvider);
    _startDate = _filters.startDate;
    _endDate = _filters.endDate;
    _selectedMachine = _filters.machineId;
    _selectedStatus = _filters.status;
    _searchQuery = _filters.searchQuery;
  }

  @override
  Widget build(BuildContext context) {
    final machineNamesAsync = ref.watch(machineNamesProvider);

    return AlertDialog(
      title: const Text(AppStrings.filter),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Date Range
            const Text('Date Range:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _startDate != null
                          ? AppDateUtils.DateUtils.formatDate(_startDate!)
                          : 'Start Date',
                    ),
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _startDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        setState(() {
                          _startDate = date;
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _endDate != null
                          ? AppDateUtils.DateUtils.formatDate(_endDate!)
                          : 'End Date',
                    ),
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _endDate ?? DateTime.now(),
                        firstDate: _startDate ?? DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        setState(() {
                          _endDate = date;
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Machine Filter
            const Text('Machine:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            machineNamesAsync.when(
              data: (machines) {
                final allMachines = [AppStrings.allMachines, ...machines];
                return DropdownButton<String>(
                  value: _selectedMachine ?? AppStrings.allMachines,
                  isExpanded: true,
                  items: allMachines.map((machine) {
                    return DropdownMenuItem(
                      value: machine,
                      child: Text(machine),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedMachine = value == AppStrings.allMachines ? null : value;
                    });
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Text('Error loading machines'),
            ),
            const SizedBox(height: 16),
            
            // Search
            const Text('Search:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search by keywords...',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.isEmpty ? null : value;
                });
              },
              controller: TextEditingController(text: _searchQuery ?? ''),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            setState(() {
              _startDate = null;
              _endDate = null;
              _selectedMachine = null;
              _selectedStatus = null;
              _searchQuery = null;
            });
          },
          child: const Text(AppStrings.clearFilters),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(AppStrings.cancel),
        ),
        ElevatedButton(
          onPressed: () {
            final newFilters = HistoryFilters(
              startDate: _startDate,
              endDate: _endDate,
              machineId: _selectedMachine,
              status: _selectedStatus,
              searchQuery: _searchQuery,
            );
            ref.read(historyFiltersProvider.notifier).state = newFilters;
            Navigator.pop(context);
          },
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
