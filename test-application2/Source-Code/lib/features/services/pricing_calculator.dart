import 'service_models.dart';

class PriceEstimate {
  const PriceEstimate({
    required this.category,
    required this.baseFee,
    required this.distanceFee,
    required this.total,
    required this.currency,
    required this.isFixedPrice,
  });

  final AssistanceCategory category;
  final double baseFee;
  final double distanceFee;
  final double total;
  final String currency;
  final bool isFixedPrice;

  String get label => isFixedPrice
      ? 'Fixed price: $currency ${total.toStringAsFixed(2)}'
      : 'Estimate (quote required): $currency ${total.toStringAsFixed(2)}';
}

/// Authoritative-style pricing calculator.
///
/// Final amounts must still be recalculated and validated on a backend server
/// once connected. Never accept client-submitted totals as final.
abstract final class PricingCalculator {
  static const double towingPerKmBeyond10 = 2.50;
  static const double includedTowingKm = 10.0;

  static PriceEstimate estimate({
    required AssistanceCategory category,
    double? distanceKm,
  }) {
    if (distanceKm != null && (!distanceKm.isFinite || distanceKm < 0)) {
      throw ArgumentError.value(
        distanceKm,
        'distanceKm',
        'Distance must be a non-negative finite number.',
      );
    }

    final baseFee = _round2(category.baseEstimateUsd);
    var distanceFee = 0.0;
    if (category.id == ServiceCategoryId.towing &&
        distanceKm != null &&
        distanceKm > includedTowingKm) {
      distanceFee =
          _round2((distanceKm - includedTowingKm) * towingPerKmBeyond10);
    }

    return PriceEstimate(
      category: category,
      baseFee: baseFee,
      distanceFee: distanceFee,
      total: _round2(baseFee + distanceFee),
      currency: category.currency,
      isFixedPrice: category.isFixedPrice,
    );
  }

  static double _round2(double value) => (value * 100).roundToDouble() / 100;
}
