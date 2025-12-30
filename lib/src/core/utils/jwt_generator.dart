import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Utility class to generate mock JWT tokens
/// Challenge requirement: "Accept any email and persist a mock JWT string"
class JWTGenerator {
  /// Generates a mock JWT token string
  /// Format: base64(header).base64(payload).signature
  /// This is a simplified mock JWT - not a real JWT implementation
  static String generateMockJWT({
    required String email,
    required String role,
    required String tenantId,
  }) {
    // Mock JWT Header
    final header = {
      'alg': 'HS256',
      'typ': 'JWT',
    };

    // Mock JWT Payload
    final payload = {
      'email': email,
      'role': role,
      'tenantId': tenantId,
      'iat': DateTime.now().millisecondsSinceEpoch ~/ 1000, // Issued at
      'exp': (DateTime.now().add(const Duration(days: 365)).millisecondsSinceEpoch ~/ 1000), // Expires in 1 year
    };

    // Encode header and payload
    final encodedHeader = base64Url.encode(utf8.encode(jsonEncode(header)));
    final encodedPayload = base64Url.encode(utf8.encode(jsonEncode(payload)));

    // Create a simple signature (mock - not cryptographically secure)
    final signatureInput = '$encodedHeader.$encodedPayload';
    final signature = sha256.convert(utf8.encode(signatureInput));
    final encodedSignature = base64Url.encode(signature.bytes);

    // Return mock JWT string
    return '$encodedHeader.$encodedPayload.$encodedSignature';
  }
}
