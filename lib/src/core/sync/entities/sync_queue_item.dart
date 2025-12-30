import 'package:equatable/equatable.dart';

class SyncQueueItem extends Equatable {
  final String id;
  final String endpoint;
  final String method;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int retryCount;
  final String? errorMessage;

  const SyncQueueItem({
    required this.id,
    required this.endpoint,
    required this.method,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
    this.errorMessage,
  });

  SyncQueueItem copyWith({
    String? id,
    String? endpoint,
    String? method,
    Map<String, dynamic>? payload,
    DateTime? createdAt,
    int? retryCount,
    String? errorMessage,
  }) {
    return SyncQueueItem(
      id: id ?? this.id,
      endpoint: endpoint ?? this.endpoint,
      method: method ?? this.method,
      payload: payload ?? this.payload,
      createdAt: createdAt ?? this.createdAt,
      retryCount: retryCount ?? this.retryCount,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        id,
        endpoint,
        method,
        payload,
        createdAt,
        retryCount,
        errorMessage,
      ];
}
