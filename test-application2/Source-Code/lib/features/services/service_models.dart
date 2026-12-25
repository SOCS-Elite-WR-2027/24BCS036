import 'package:material_ui/material_ui.dart';

enum ServiceCategoryId { mechanic, towing, fuel, flatTyre, battery }

/// Definition of a supported BreakdownBuddy roadside service category.
class AssistanceCategory {
  const AssistanceCategory({
    required this.id,
    required this.title,
    required this.shortDescription,
    required this.icon,
    required this.inclusions,
    required this.exclusions,
    required this.baseEstimateUsd,
    required this.isFixedPrice,
    this.currency = 'USD',
  });

  final ServiceCategoryId id;
  final String title;
  final String shortDescription;
  final IconData icon;
  final List<String> inclusions;
  final List<String> exclusions;
  final double baseEstimateUsd;
  final bool isFixedPrice;
  final String currency;

  String get priceLabel => isFixedPrice
      ? '$currency ${baseEstimateUsd.toStringAsFixed(2)} fixed'
      : 'Estimate from $currency ${baseEstimateUsd.toStringAsFixed(2)} — quote required';
}

/// Configured service catalog. Does not claim real-time provider availability.
abstract final class ServiceCatalog {
  static const List<AssistanceCategory> categories = [
    AssistanceCategory(
      id: ServiceCategoryId.mechanic,
      title: 'Mechanic',
      shortDescription: 'On-site inspection and minor roadside diagnostics.',
      icon: Icons.build_outlined,
      inclusions: ['Callout inspection', 'Basic fault assessment'],
      exclusions: ['Major engine/transmission repairs', 'Replacement parts'],
      baseEstimateUsd: 45,
      isFixedPrice: false,
    ),
    AssistanceCategory(
      id: ServiceCategoryId.towing,
      title: 'Towing',
      shortDescription: 'Vehicle recovery to a nearby repair facility.',
      icon: Icons.local_shipping_outlined,
      inclusions: ['Standard vehicle hook-up', 'Initial 10 km tow'],
      exclusions: ['Extra distance per km', 'Off-road winching'],
      baseEstimateUsd: 80,
      isFixedPrice: false,
    ),
    AssistanceCategory(
      id: ServiceCategoryId.fuel,
      title: 'Emergency Fuel',
      shortDescription: 'Emergency fuel delivery when your tank runs dry.',
      icon: Icons.local_gas_station_outlined,
      inclusions: ['Delivery callout fee'],
      exclusions: ['Cost of fuel', 'Incorrect fuel draining'],
      baseEstimateUsd: 30,
      isFixedPrice: false,
    ),
    AssistanceCategory(
      id: ServiceCategoryId.flatTyre,
      title: 'Flat Tyre',
      shortDescription: 'Safe spare-tyre swap or inflation assistance.',
      icon: Icons.tire_repair_outlined,
      inclusions: ['On-site spare wheel mounting', 'Pressure check'],
      exclusions: ['New tyre purchase', 'Severely damaged rim repair'],
      baseEstimateUsd: 40,
      isFixedPrice: false,
    ),
    AssistanceCategory(
      id: ServiceCategoryId.battery,
      title: 'Dead Battery',
      shortDescription: 'Battery check and jump-start assistance.',
      icon: Icons.battery_alert_outlined,
      inclusions: ['Battery voltage check', 'Jump-start attempt'],
      exclusions: ['Battery replacement unit'],
      baseEstimateUsd: 35,
      isFixedPrice: false,
    ),
  ];

  static AssistanceCategory byId(ServiceCategoryId id) =>
      categories.firstWhere((c) => c.id == id);
}
