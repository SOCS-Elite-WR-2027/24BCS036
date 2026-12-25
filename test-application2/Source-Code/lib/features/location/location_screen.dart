import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import 'location_models.dart';

/// Location selection screen with permission rationale and manual fallback.
///
/// Never initiates background tracking or logs precise coordinates.
class LocationScreen extends StatefulWidget {
  const LocationScreen({
    super.key,
    required this.locationService,
    this.onLocationConfirmed,
  });

  final LocationService locationService;
  final ValueChanged<SelectedLocation>? onLocationConfirmed;

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _labelCtrl = TextEditingController();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  String? _gpsMessage;
  bool _isBusy = false;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestGps() async {
    setState(() {
      _isBusy = true;
      _gpsMessage = null;
    });
    final result = await widget.locationService.requestCurrentLocation();
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _gpsMessage = result.message;
    });
    if (result.location != null) {
      widget.onLocationConfirmed?.call(result.location!);
    }
  }

  void _confirmManual() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    GeoPoint? coords;
    final latText = _latCtrl.text.trim();
    final lngText = _lngCtrl.text.trim();
    if (latText.isNotEmpty && lngText.isNotEmpty) {
      coords = GeoPoint(
        latitude: double.parse(latText),
        longitude: double.parse(lngText),
      );
    }
    widget.onLocationConfirmed?.call(
      SelectedLocation(
        label: _labelCtrl.text.trim(),
        coordinates: coords,
        isManual: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Location & Map')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTokens.spaceMd),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StatusBadge(
                    label: 'Shared only with your assigned provider',
                    tone: StatusTone.info,
                    icon: Icons.privacy_tip_outlined,
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  const Text(
                    'BreakdownBuddy requests location only when you tap the button below to help locate your vehicle. Continuous background tracking is never enabled.',
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  AppButton(
                    label: 'Use current location',
                    icon: Icons.my_location,
                    isLoading: _isBusy,
                    expand: true,
                    onPressed: _requestGps,
                  ),
                  if (_gpsMessage != null) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    Text(
                      _gpsMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            if (!widget.locationService.isMapProviderConfigured)
              const Padding(
                padding: EdgeInsets.only(bottom: AppTokens.spaceMd),
                child: AppCard(
                  child: StatusBadge(
                    label: 'Interactive map disabled — MAPS_API_KEY not configured',
                    tone: StatusTone.warning,
                    icon: Icons.map_outlined,
                  ),
                ),
              ),
            AppCard(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Manual Location Fallback',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    AppTextField(
                      label: 'Landmark or address',
                      controller: _labelCtrl,
                      prefixIcon: Icons.place_outlined,
                      validator: (v) => (v ?? '').trim().length < 3
                          ? 'Enter a street address or landmark.'
                          : null,
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    AppTextField(
                      label: 'Latitude (optional)',
                      controller: _latCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(signed: true, decimal: true),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? null
                          : GeoPoint.validateLatitude(v),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    AppTextField(
                      label: 'Longitude (optional)',
                      controller: _lngCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(signed: true, decimal: true),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? null
                          : GeoPoint.validateLongitude(v),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    AppButton(
                      label: 'Confirm Manual Location',
                      variant: AppButtonVariant.secondary,
                      expand: true,
                      onPressed: _confirmManual,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
