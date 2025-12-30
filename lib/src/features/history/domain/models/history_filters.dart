class HistoryFilters {
  final DateTime? startDate;
  final DateTime? endDate;
  final String? machineId;
  final String? status; // For tasks/alerts
  final String? reasonCode; // For downtime
  final String? searchQuery;

  const HistoryFilters({
    this.startDate,
    this.endDate,
    this.machineId,
    this.status,
    this.reasonCode,
    this.searchQuery,
  });

  HistoryFilters copyWith({
    DateTime? startDate,
    DateTime? endDate,
    String? machineId,
    String? status,
    String? reasonCode,
    String? searchQuery,
  }) {
    return HistoryFilters(
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      machineId: machineId ?? this.machineId,
      status: status ?? this.status,
      reasonCode: reasonCode ?? this.reasonCode,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  bool get hasFilters {
    return startDate != null ||
        endDate != null ||
        machineId != null ||
        status != null ||
        reasonCode != null ||
        (searchQuery != null && searchQuery!.isNotEmpty);
  }

  HistoryFilters clear() {
    return const HistoryFilters();
  }
}
