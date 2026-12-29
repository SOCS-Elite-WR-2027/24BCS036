import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Standardized API error envelope.
class ApiError implements Exception {
  const ApiError({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => 'ApiError($statusCode, $code): $message';
}

/// Standardized API response wrapper.
class ApiResponse<T> {
  const ApiResponse.success(this.data, {this.statusCode = 200}) : error = null;
  const ApiResponse.failure(this.error)
      : data = null,
        statusCode = 0;

  final T? data;
  final ApiError? error;
  final int statusCode;

  bool get isOk => error == null;
}

class ApiConfig {
  const ApiConfig({
    required this.baseUrl,
    this.isProduction = false,
    this.timeout = const Duration(seconds: 15),
  });

  final String baseUrl;
  final bool isProduction;
  final Duration timeout;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  /// Validates base URL safety rules (forbids localhost/http in production).
  String? validate() {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return null; // offline-first local mode
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'API_BASE_URL must be a valid absolute URL.';
    }
    if (isProduction) {
      if (uri.scheme != 'https') {
        return 'Production API_BASE_URL must use HTTPS.';
      }
      final host = uri.host.toLowerCase();
      if (host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2') {
        return 'Production API_BASE_URL must not point to localhost.';
      }
    }
    return null;
  }
}

/// Abstract mobile API client boundary.
abstract class ApiClient {
  ApiConfig get config;
  Future<ApiResponse<Map<String, dynamic>>> healthCheck();
}

/// Honest unconfigured client — never fabricates a successful server response.
class UnconfiguredApiClient implements ApiClient {
  const UnconfiguredApiClient({
    this.config = const ApiConfig(baseUrl: ''),
  });

  @override
  final ApiConfig config;

  @override
  Future<ApiResponse<Map<String, dynamic>>> healthCheck() async {
    return const ApiResponse.failure(
      ApiError(
        statusCode: 503,
        code: 'API_NOT_CONFIGURED',
        message: 'No backend API_BASE_URL is configured in this build.',
      ),
    );
  }
}

/// Real HTTP JSON client for BreakdownBuddy backend REST endpoints.
class HttpApiClient implements ApiClient {
  HttpApiClient({
    required this.config,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  @override
  final ApiConfig config;
  final http.Client _http;

  Uri _uri(String path) {
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$normalizedPath');
  }

  Map<String, String> _headers({String? bearerToken}) => {
        'Content-Type': 'application/json',
        if (bearerToken != null && bearerToken.isNotEmpty)
          'Authorization': 'Bearer $bearerToken',
      };

  @override
  Future<ApiResponse<Map<String, dynamic>>> healthCheck() => getJson('/health');

  Future<ApiResponse<Map<String, dynamic>>> getJson(
    String path, {
    String? bearerToken,
  }) =>
      _send(
        () => _http.get(_uri(path), headers: _headers(bearerToken: bearerToken)),
      );

  Future<ApiResponse<Map<String, dynamic>>> postJson(
    String path, {
    Map<String, dynamic>? body,
    String? bearerToken,
  }) =>
      _send(
        () => _http.post(
          _uri(path),
          headers: _headers(bearerToken: bearerToken),
          body: body == null ? null : jsonEncode(body),
        ),
      );

  Future<ApiResponse<Map<String, dynamic>>> patchJson(
    String path, {
    Map<String, dynamic>? body,
    String? bearerToken,
  }) =>
      _send(
        () => _http.patch(
          _uri(path),
          headers: _headers(bearerToken: bearerToken),
          body: body == null ? null : jsonEncode(body),
        ),
      );

  Future<ApiResponse<Map<String, dynamic>>> _send(
    Future<http.Response> Function() request,
  ) async {
    try {
      final response = await request().timeout(config.timeout);
      Map<String, dynamic> decoded = const {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse.success(decoded, statusCode: response.statusCode);
      }
      return ApiResponse.failure(
        ApiError(
          statusCode: response.statusCode,
          code: (decoded['code'] as String?) ?? 'HTTP_${response.statusCode}',
          message: (decoded['message'] as String?) ??
              'Server returned HTTP ${response.statusCode}.',
        ),
      );
    } on TimeoutException {
      return const ApiResponse.failure(
        ApiError(
          statusCode: 504,
          code: 'TIMEOUT',
          message: 'Backend request timed out.',
        ),
      );
    } catch (_) {
      return const ApiResponse.failure(
        ApiError(
          statusCode: 503,
          code: 'NETWORK_UNAVAILABLE',
          message: 'Unable to reach backend server.',
        ),
      );
    }
  }
}
