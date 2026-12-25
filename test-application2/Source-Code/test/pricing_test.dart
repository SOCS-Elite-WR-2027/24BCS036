import 'package:breakdown_buddy/features/services/pricing_calculator.dart';
import 'package:breakdown_buddy/features/services/service_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('towing estimate adds distance fee beyond 10 km', () {
    final towing = ServiceCatalog.byId(ServiceCategoryId.towing);
    final shortTow = PricingCalculator.estimate(category: towing, distanceKm: 8);
    expect(shortTow.distanceFee, 0);
    expect(shortTow.total, 80);
    expect(shortTow.label, contains('quote required'));

    final longTow = PricingCalculator.estimate(category: towing, distanceKm: 14.2);
    expect(longTow.distanceFee, 10.5);
    expect(longTow.total, 90.5);
  });

  test('rejects negative or non-finite distance', () {
    final mechanic = ServiceCatalog.byId(ServiceCategoryId.mechanic);
    expect(
      () => PricingCalculator.estimate(category: mechanic, distanceKm: -1),
      throwsArgumentError,
    );
    expect(
      () => PricingCalculator.estimate(
        category: mechanic,
        distanceKm: double.nan,
      ),
      throwsArgumentError,
    );
  });
}
