import 'package:breakdown_buddy/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ApiConfig blocks localhost and HTTP in production', () {
    const localProd = ApiConfig(
      baseUrl: 'https://localhost:8080',
      isProduction: true,
    );
    expect(localProd.validate(), contains('localhost'));

    const httpProd = ApiConfig(
      baseUrl: 'http://api.breakdownbuddy.example',
      isProduction: true,
    );
    expect(httpProd.validate(), contains('HTTPS'));

    const validProd = ApiConfig(
      baseUrl: 'https://api.breakdownbuddy.example',
      isProduction: true,
    );
    expect(validProd.validate(), isNull);
  });

  test('UnconfiguredApiClient returns explicit 503 failure, never fake success',
      () async {
    const client = UnconfiguredApiClient();
    final res = await client.healthCheck();
    expect(res.isOk, isFalse);
    expect(res.error?.code, 'API_NOT_CONFIGURED');
  });
}
