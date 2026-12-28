import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import 'location_models.dart';
import 'map_links.dart';

/// Location selection screen with Google Maps link preview, external launch,
/// clipboard copy, and manual coordinate/landmark fallback.
class LocationScreen extends StatefulWidget {
  const LocationScreen({
    super.key,
    required this.locationService,
    this.initialLocation,
    this.onLocationConfirmed,
  });

  final LocationService locationService;
  final SelectedLocation? initialLocation;
  final ValueChanged<SelectedLocation>? onLocationConfirmed;

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  String? _gpsMessage;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _labelCtrl =
        TextEditingController(text: widget.initialLocation?.label ?? '');
    _latCtrl = TextEditingController(
      text: widget.initialLocation?.coordinates?.latitude.toString() ?? '',
    );
    _lngCtrl = TextEditingController(
      text: widget.initialLocation?.coordinates?.longitude.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  static const String _dartDefineMapsKey =
      String.fromEnvironment('MAPS_API_KEY');

  bool get _hasGoogleMapsKey => _dartDefineMapsKey.trim().isNotEmpty;

  GeoPoint? _parsedCoords() {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    if (lat == null || lng == null) return null;
    final pt = GeoPoint(latitude: lat, longitude: lng);
    return pt.isValid ? pt : null;
  }

  Uri? _currentMapUri() {
    final coords = _parsedCoords();
    final label = _labelCtrl.text.trim();
    if (coords == null && label.isEmpty) return null;
    return MapLinks.googleMapsSearchUri(query: label, coordinates: coords);
  }

  Future<void> _openGoogleMaps() async {
    final uri = _currentMapUri();
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a landmark or coordinates first.'),
        ),
      );
      return;
    }
    final opened = await MapLinks.openExternal(uri);
    if (!opened && mounted) {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google Maps link copied: $uri')),
      );
    }
  }

  Future<void> _copyGoogleMapsLink() async {
    final uri = _currentMapUri();
    if (uri == null) return;
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Google Maps link copied to clipboard.')),
    );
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
      final loc = result.location!;
      setState(() {
        _labelCtrl.text = loc.label;
        if (loc.coordinates != null) {
          _latCtrl.text = loc.coordinates!.latitude.toStringAsFixed(6);
          _lngCtrl.text = loc.coordinates!.longitude.toStringAsFixed(6);
        }
      });
      widget.onLocationConfirmed?.call(loc);
    }
  }

  void _confirmManual() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.onLocationConfirmed?.call(
      SelectedLocation(
        label: _labelCtrl.text.trim(),
        coordinates: _parsedCoords(),
        isManual: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final previewUri = _currentMapUri();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Location & Google Maps')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const StatusBadge(
                        label: 'Google Maps Link Ready',
                        tone: StatusTone.success,
                        icon: Icons.map_outlined,
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      Text(
                        'Pin your breakdown spot manually or via GPS, then open or share a direct Google Maps link with your provider.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      Wrap(
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          AppButton(
                            label: 'Use GPS',
                            icon: Icons.my_location,
                            isLoading: _isBusy,
                            onPressed: _requestGps,
                          ),
                          AppButton(
                            label: 'Open in Google Maps',
                            icon: Icons.open_in_new,
                            variant: AppButtonVariant.secondary,
                            onPressed: _openGoogleMaps,
                          ),
                          if (previewUri != null)
                            AppButton(
                              label: 'Copy Map Link',
                              icon: Icons.copy,
                              variant: AppButtonVariant.text,
                              onPressed: _copyGoogleMapsLink,
                            ),
                        ],
                      ),
                      if (previewUri != null) ...[
                        const SizedBox(height: AppTokens.spaceSm),
                        SelectableText(
                          previewUri.toString(),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                      if (_gpsMessage != null) ...[
                        const SizedBox(height: AppTokens.spaceSm),
                        Text(
                          _gpsMessage!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                        const SizedBox(height: AppTokens.spaceXs),
                        AppButton(
                          label: 'Retry GPS',
                          icon: Icons.refresh,
                          variant: AppButtonVariant.text,
                          onPressed: _isBusy ? null : _requestGps,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                if (_hasGoogleMapsKey && _parsedCoords() != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
                    child: AppCard(
                      padding: EdgeInsets.zero,
                      child: SizedBox(
                        height: 260,
                        child: GoogleMap(
                          initialCameraPosition: CameraPosition(
                            target: LatLng(
                              _parsedCoords()!.latitude,
                              _parsedCoords()!.longitude,
                            ),
                            zoom: 15,
                          ),
                          myLocationEnabled: true,
                          myLocationButtonEnabled: true,
                          zoomControlsEnabled: true,
                          zoomGesturesEnabled: true,
                          markers: {
                            Marker(
                              markerId: const MarkerId('customer_location'),
                              position: LatLng(
                                _parsedCoords()!.latitude,
                                _parsedCoords()!.longitude,
                              ),
                              infoWindow: InfoWindow(
                                title: _labelCtrl.text.trim().isEmpty
                                    ? 'Breakdown Location'
                                    : _labelCtrl.text.trim(),
                              ),
                            ),
                          },
                        ),
                      ),
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(bottom: AppTokens.spaceMd),
                    child: AppCard(
                      child: StatusBadge(
                        label:
                            'Google Maps SDK tile view disabled — set MAPS_API_KEY in android/local.properties or --dart-define',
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
                          'Set Breakdown Location',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceSm),
                        AppTextField(
                          label: 'Landmark or street address',
                          controller: _labelCtrl,
                          prefixIcon: Icons.place_outlined,
                          onChanged: (_) => setState(() {}),
                          validator: (v) => (v ?? '').trim().length < 3
                              ? 'Enter a street address or landmark.'
                              : null,
                        ),
                        const SizedBox(height: AppTokens.spaceSm),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'Latitude (optional)',
                                controller: _latCtrl,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  signed: true,
                                  decimal: true,
                                ),
                                validator: (v) => (v ?? '').trim().isEmpty
                                    ? null
                                    : GeoPoint.validateLatitude(v),
                              ),
                            ),
                            const SizedBox(width: AppTokens.spaceSm),
                            Expanded(
                              child: AppTextField(
                                label: 'Longitude (optional)',
                                controller: _lngCtrl,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  signed: true,
                                  decimal: true,
                                ),
                                validator: (v) => (v ?? '').trim().isEmpty
                                    ? null
                                    : GeoPoint.validateLongitude(v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        AppButton(
                          label: 'Save Location',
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
        ),
      ),
    );
  }
}
