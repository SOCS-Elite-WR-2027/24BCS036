import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import '../location/location_models.dart';
import '../location/map_links.dart';

/// Unique BreakdownBuddy SOS & Roadside Safety Toolkit:
/// 1) Interactive pre-breakdown safety checklist
/// 2) 1-tap shareable SOS message builder with Google Maps link
/// 3) Emergency helpline reference (user-initiated)
class SosToolkitScreen extends StatefulWidget {
  const SosToolkitScreen({
    super.key,
    this.selectedLocation,
    this.driverName = 'Driver',
  });

  final SelectedLocation? selectedLocation;
  final String driverName;

  @override
  State<SosToolkitScreen> createState() => _SosToolkitScreenState();
}

class _SosToolkitScreenState extends State<SosToolkitScreen> {
  final Map<String, bool> _checklist = {
    'Hazard warning lights turned ON': false,
    'Vehicle moved off active traffic lane': false,
    'Parking brake engaged & engine off': false,
    'Passengers standing in a safe area': false,
  };

  late final TextEditingController _vehicleCtrl = TextEditingController();
  late final TextEditingController _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _vehicleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _buildSosMessage() {
    final locLabel = widget.selectedLocation?.label ?? 'Location not set';
    final mapUri = MapLinks.googleMapsSearchUri(
      query: locLabel,
      coordinates: widget.selectedLocation?.coordinates,
    );
    final vehicle = _vehicleCtrl.text.trim().isEmpty
        ? 'Vehicle not specified'
        : _vehicleCtrl.text.trim();
    final note = _noteCtrl.text.trim().isEmpty
        ? 'Need roadside assistance.'
        : _noteCtrl.text.trim();

    return 'SOS from ${widget.driverName} (BreakdownBuddy)\n'
        'Vehicle: $vehicle\n'
        'Issue: $note\n'
        'Location: $locLabel\n'
        'Google Maps: $mapUri';
  }

  Future<void> _copySos() async {
    await Clipboard.setData(ClipboardData(text: _buildSosMessage()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('SOS message & Google Maps link copied to clipboard.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completedCount = _checklist.values.where((v) => v).length;

    return Scaffold(
      appBar: AppBar(title: const Text('SOS & Safety Toolkit')),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Roadside Safety Checklist',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          StatusBadge(
                            label: '$completedCount/${_checklist.length} done',
                            tone: completedCount == _checklist.length
                                ? StatusTone.success
                                : StatusTone.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      ..._checklist.entries.map(
                        (entry) => CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: entry.value,
                          title: Text(entry.key),
                          onChanged: (v) => setState(
                            () => _checklist[entry.key] = v ?? false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Share SOS + Google Maps Link',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceXs),
                      Text(
                        'Generate a ready-to-paste emergency message with your Google Maps link.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      AppTextField(
                        label: 'Vehicle (e.g. 2022 Toyota Corolla)',
                        controller: _vehicleCtrl,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      AppTextField(
                        label: 'Quick note (e.g. Flat rear tyre)',
                        controller: _noteCtrl,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      Container(
                        padding: const EdgeInsets.all(AppTokens.spaceSm),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusSm),
                        ),
                        child: SelectableText(
                          _buildSosMessage(),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      Wrap(
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          AppButton(
                            label: 'Copy SOS + Map Link',
                            icon: Icons.copy,
                            onPressed: _copySos,
                          ),
                          AppButton(
                            label: 'Open Location in Google Maps',
                            icon: Icons.open_in_new,
                            variant: AppButtonVariant.secondary,
                            onPressed: () {
                              final uri = MapLinks.googleMapsSearchUri(
                                query: widget.selectedLocation?.label ??
                                    'roadside assistance',
                                coordinates:
                                    widget.selectedLocation?.coordinates,
                              );
                              MapLinks.openExternal(uri);
                            },
                          ),
                        ],
                      ),
                    ],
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
