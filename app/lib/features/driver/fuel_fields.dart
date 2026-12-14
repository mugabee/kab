import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import 'fuel.dart';

/// Petrol or diesel, and litres per 100 km. Used in the driver application and
/// on "Post a ride". Calls [onChanged] with null while the litres can't be read.
class FuelFields extends StatefulWidget {
  const FuelFields({super.key, required this.initial, required this.onChanged, this.showErrors = false, this.enabled = true});

  final FuelDetails initial;
  final ValueChanged<FuelDetails?> onChanged;
  final bool showErrors;
  final bool enabled;

  @override
  State<FuelFields> createState() => _FuelFieldsState();
}

class _FuelFieldsState extends State<FuelFields> {
  late FuelType _type = widget.initial.type;
  late final _litres = TextEditingController(text: FuelDetails.formatLitres(widget.initial.litresPer100km));

  @override
  void dispose() {
    _litres.dispose();
    super.dispose();
  }

  void _changed() {
    final litres = FuelDetails.parseLitres(_litres.text);
    widget.onChanged(litres == null ? null : FuelDetails(type: _type, litresPer100km: litres));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final litresOk = FuelDetails.parseLitres(_litres.text) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.fuelType, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 8),
        SegmentedButton<FuelType>(
          key: const Key('fuel-type'),
          segments: [
            ButtonSegment(value: FuelType.petrol, label: Text(l10n.petrol)),
            ButtonSegment(value: FuelType.diesel, label: Text(l10n.diesel)),
          ],
          selected: {_type},
          onSelectionChanged: widget.enabled
              ? (s) {
                  setState(() => _type = s.first);
                  _changed();
                }
              : null,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('litres-field'),
          controller: _litres,
          enabled: widget.enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')), LengthLimitingTextInputFormatter(4)],
          decoration: InputDecoration(
            labelText: l10n.litresPer100km,
            helperText: l10n.litresHint,
            helperMaxLines: 3,
            errorText: widget.showErrors && !litresOk ? l10n.litresInvalid : null,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) {
            setState(() {});
            _changed();
          },
        ),
      ],
    );
  }
}
