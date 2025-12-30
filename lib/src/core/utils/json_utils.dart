import 'dart:convert';

/// Utility class for safe JSON decoding and type conversion.
/// 
/// Handles the common issue where `jsonDecode()` returns `Map<dynamic, dynamic>`
/// or `LinkedMap<dynamic, dynamic>` instead of `Map<String, dynamic>`.
class JsonUtils {
  /// Safely decodes a JSON string and ensures the result is a `Map<String, dynamic>`.
  /// 
  /// This method handles the type casting issue where `jsonDecode()` returns
  /// `Map<dynamic, dynamic>` or `LinkedMap<dynamic, dynamic>`.
  /// 
  /// Throws an exception if the JSON string is invalid or cannot be converted.
  /// 
  /// Example:
  /// ```dart
  /// final jsonString = '{"key": "value"}';
  /// final map = JsonUtils.safeJsonDecode(jsonString);
  /// // map is guaranteed to be Map<String, dynamic>
  /// ```
  static Map<String, dynamic> safeJsonDecode(String jsonString) {
    try {
      final decoded = jsonDecode(jsonString);
      return ensureStringMap(decoded) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to decode JSON string: $e');
    }
  }

  /// Recursively converts a `Map<dynamic, dynamic>` or any map-like structure
  /// to a `Map<String, dynamic>`.
  /// 
  /// This method handles:
  /// - Nested maps
  /// - Lists containing maps
  /// - Mixed data structures
  /// - Null values
  /// 
  /// Example:
  /// ```dart
  /// final dynamicMap = <dynamic, dynamic>{'key': 'value'};
  /// final stringMap = JsonUtils.ensureStringMap(dynamicMap);
  /// // stringMap is Map<String, dynamic>
  /// ```
  static Map<String, dynamic> ensureStringMap(dynamic value) {
    if (value == null) {
      throw Exception('Cannot convert null to Map<String, dynamic>');
    }

    // If already Map<String, dynamic>, return as-is
    if (value is Map<String, dynamic>) {
      return value;
    }

    // If it's a Map but not Map<String, dynamic>, convert it
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((key, val) {
        // Convert key to string
        final stringKey = key is String ? key : key.toString();
        
        // Recursively process the value
        result[stringKey] = _ensureTypedValue(val);
      });
      return result;
    }

    throw Exception('Value is not a Map: ${value.runtimeType}');
  }

  /// Recursively ensures proper typing for values in maps and lists.
  /// 
  /// Handles:
  /// - Maps (recursively converts to Map<String, dynamic>)
  /// - Lists (recursively processes each item)
  /// - Primitives (preserves as-is)
  /// - Null values
  static dynamic _ensureTypedValue(dynamic value) {
    if (value == null) {
      return null;
    }

    // Handle nested maps
    if (value is Map) {
      return ensureStringMap(value);
    }

    // Handle lists
    if (value is List) {
      return value.map((item) => _ensureTypedValue(item)).toList();
    }

    // Handle primitives (String, int, double, bool) - preserve as-is
    return value;
  }

  /// Safely decodes a JSON string that might be a list.
  /// 
  /// Returns a List<dynamic> if the JSON is a list, or throws if invalid.
  static List<dynamic> safeJsonDecodeList(String jsonString) {
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is List) {
        return decoded.map((item) => _ensureTypedValue(item)).toList();
      }
      throw Exception('JSON string does not represent a list');
    } catch (e) {
      throw Exception('Failed to decode JSON list: $e');
    }
  }
}
