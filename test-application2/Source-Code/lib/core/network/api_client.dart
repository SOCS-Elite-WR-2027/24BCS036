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
