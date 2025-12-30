import 'package:cloud_firestore/cloud_firestore.dart';

/// Utility class for converting between Firestore format (with Timestamp objects)
/// and JSON-serializable format (with ISO8601 strings).
/// 
/// This is necessary because Timestamp objects cannot be directly JSON-encoded,
/// which is required when storing sync queue items in local storage.
class FirestoreSerializer {
  /// Converts a Firestore data map (with Timestamp objects) to a JSON-serializable map
  /// (with ISO8601 date strings).
  /// 
  /// Recursively processes nested Maps and Lists to ensure all Timestamp objects
  /// are converted to ISO8601 strings.
  /// 
  /// Example:
  /// ```dart
  /// final firestoreData = {
  ///   'createdAt': Timestamp.fromDate(DateTime.now()),
  ///   'nested': {'date': Timestamp.fromDate(DateTime.now())}
  /// };
  /// final jsonData = FirestoreSerializer.toJsonSerializable(firestoreData);
  /// // jsonData['createdAt'] is now an ISO8601 string
  /// ```
  static Map<String, dynamic> toJsonSerializable(Map<String, dynamic> firestoreData) {
    try {
      return _convertToJsonSerializable(firestoreData) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to convert Firestore data to JSON-serializable format: $e');
    }
  }

  /// Converts a JSON-serializable map (with ISO8601 date strings) back to Firestore format
  /// (with Timestamp objects).
  /// 
  /// Recursively processes nested Maps and Lists to convert ISO8601 date strings
  /// back to Timestamp objects. This is used before writing to Firestore.
  /// 
  /// Example:
  /// ```dart
  /// final jsonData = {
  ///   'createdAt': '2025-01-01T12:00:00.000Z',
  ///   'nested': {'date': '2025-01-01T12:00:00.000Z'}
  /// };
  /// final firestoreData = FirestoreSerializer.toFirestoreFormat(jsonData);
  /// // firestoreData['createdAt'] is now a Timestamp object
  /// ```
  static Map<String, dynamic> toFirestoreFormat(Map<String, dynamic> jsonData) {
    try {
      return _convertToFirestoreFormat(jsonData) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to convert JSON data to Firestore format: $e');
    }
  }

  /// Internal recursive method to convert Firestore format to JSON-serializable format.
  static dynamic _convertToJsonSerializable(dynamic value) {
    if (value == null) {
      return null;
    }

    // Handle Timestamp objects
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }

    // Handle Maps - recurse into each key-value pair
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((key, val) {
        if (key is String) {
          result[key] = _convertToJsonSerializable(val);
        } else {
          // Handle non-string keys by converting to string
          result[key.toString()] = _convertToJsonSerializable(val);
        }
      });
      return result;
    }

    // Handle Lists - recurse into each item
    if (value is List) {
      return value.map((item) => _convertToJsonSerializable(item)).toList();
    }

    // Handle other types - preserve as-is (String, int, double, bool, etc.)
    return value;
  }

  /// Internal recursive method to convert JSON-serializable format to Firestore format.
  static dynamic _convertToFirestoreFormat(dynamic value) {
    if (value == null) {
      return null;
    }

    // Handle Maps - recurse into each key-value pair
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((key, val) {
        if (key is String) {
          result[key] = _convertToFirestoreFormat(val);
        } else {
          // Handle non-string keys by converting to string
          result[key.toString()] = _convertToFirestoreFormat(val);
        }
      });
      return result;
    }

    // Handle Lists - recurse into each item
    if (value is List) {
      return value.map((item) => _convertToFirestoreFormat(item)).toList();
    }

    // Handle ISO8601 date strings - convert to Timestamp
    if (value is String) {
      // Check if the string is a valid ISO8601 date string
      if (_isIso8601DateString(value)) {
        try {
          final dateTime = DateTime.parse(value);
          return Timestamp.fromDate(dateTime);
        } catch (e) {
          // If parsing fails, return the string as-is
          // This handles edge cases where a string might look like a date but isn't
          return value;
        }
      }
    }

    // Handle other types - preserve as-is (int, double, bool, Timestamp already, etc.)
    return value;
  }

  /// Checks if a string is a valid ISO8601 date string.
  /// 
  /// This is a heuristic check - we look for common ISO8601 patterns:
  /// - Contains 'T' separator between date and time
  /// - Contains 'Z' or timezone offset
  /// - Or matches basic date-time pattern
  static bool _isIso8601DateString(String value) {
    // Basic pattern matching for ISO8601 dates
    // Examples: "2025-01-01T12:00:00.000Z", "2025-01-01T12:00:00Z", "2025-01-01T12:00:00+00:00"
    final iso8601Pattern = RegExp(
      r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$',
    );
    
    // Also check for simpler patterns without timezone
    final simplePattern = RegExp(
      r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?$',
    );

    return iso8601Pattern.hasMatch(value) || simplePattern.hasMatch(value);
  }
}
