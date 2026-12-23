import 'dart:async';
import 'dart:convert';
import 'dart:io' show IOException;

import 'package:http/http.dart' as http;

/// Production API host.
const String defaultBaseUrl = 'https://stablecoin.hot';
const String _userAgent = 'stablecoin-hot-submit-dart/0.1.0';

/// Successful submission: where to send the user next and the new row id.
class SubmitResult {
  const SubmitResult({required this.redirect, required this.submissionId});

  /// `/directory/submit/thanks/` for free listings, a checkout URL otherwise.
  final String redirect;

  /// Server-assigned submission id (empty if the server omitted it).
  final String submissionId;
}

/// Raised for every failure. [status] is 0 for network/timeout errors.
class StablecoinHotException implements Exception {
  const StablecoinHotException(
    this.message, {
    this.status = 0,
    this.code = 'request_failed',
    this.issues = const [],
    this.body,
  });

  final String message;
  final int status;

  /// API error code such as `rate_limited`, `invalid_payload`, `invalid_token`.
  final String code;

  /// Validation issues returned with `invalid_payload`.
  final List<Object?> issues;

  /// Decoded JSON response body, when there was one.
  final Object? body;

  @override
  String toString() => 'StablecoinHotException($status, $code): $message';
}

/// Client for `POST /api/v1/submit`. Tokens are created at
/// https://stablecoin.hot/developers/.
class SubmitClient {
  SubmitClient(
    String token, {
    String baseUrl = defaultBaseUrl,
    this.timeout = const Duration(seconds: 15),
    http.Client? httpClient,
  })  : _token = token.trim(),
        baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
        _http = httpClient {
    if (_token.isEmpty) {
      throw const StablecoinHotException('A stablecoin.hot API token is required.', code: 'missing_token');
    }
    if (timeout <= Duration.zero) {
      throw const StablecoinHotException('timeout must be positive.', code: 'invalid_argument');
    }
    final parsed = Uri.tryParse(this.baseUrl);
    if (parsed == null || !(parsed.isScheme('http') || parsed.isScheme('https')) || parsed.host.isEmpty) {
      throw const StablecoinHotException('baseUrl must be an http(s) URL.', code: 'invalid_argument');
    }
  }

  final String _token;
  final String baseUrl;
  final Duration timeout;
  final http.Client? _http;

  /// Sends one submission. Never retries.
  Future<SubmitResult> submit(Map<String, Object?> payload) async {
    final String encoded;
    try {
      encoded = jsonEncode(payload);
    } on JsonUnsupportedObjectError {
      throw const StablecoinHotException('Submission payload is not JSON-serializable.', code: 'invalid_payload');
    }
    final response = await _post(encoded);
    return _parse(response);
  }

  Future<http.Response> _post(String encoded) async {
    final client = _http ?? http.Client();
    try {
      return await client
          .post(
            Uri.parse('$baseUrl/api/v1/submit'),
            headers: {
              'authorization': 'Bearer $_token',
              'content-type': 'application/json',
              'accept': 'application/json',
              'user-agent': _userAgent,
            },
            body: encoded,
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const StablecoinHotException('Request timed out.', code: 'timeout');
    } on http.ClientException catch (e) {
      throw StablecoinHotException('Could not reach stablecoin.hot: ${e.message}', code: 'network_error');
    } on IOException catch (e) {
      // TLS handshake failures (HandshakeException) are not wrapped by package:http.
      throw StablecoinHotException('Could not reach stablecoin.hot: $e', code: 'network_error');
    } finally {
      if (_http == null) client.close();
    }
  }

  SubmitResult _parse(http.Response response) {
    final status = response.statusCode;
    Object? decoded;
    try {
      decoded = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      decoded = null;
    }
    final map = decoded is Map<String, Object?> ? decoded : null;

    if (status < 200 || status >= 300) {
      final error = map?['error'];
      final code = error is String && error.isNotEmpty ? error : 'http_$status';
      final issues = map?['issues'];
      throw StablecoinHotException(
        'Submission failed: $code',
        status: status,
        code: code,
        issues: issues is List<Object?> ? issues : const [],
        body: decoded,
      );
    }
    final redirect = map?['redirect'];
    if (redirect is! String || redirect.isEmpty) {
      throw StablecoinHotException(
        'Unexpected response from the submit API.',
        status: status,
        code: 'invalid_response',
        body: decoded,
      );
    }
    final id = map?['submission_id'];
    return SubmitResult(redirect: redirect, submissionId: id is String ? id : '');
  }
}
