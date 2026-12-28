import '../crash/crash_reports.dart';
import '../auth/account_contacts.dart';
import '../auth/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import '../profile/phone_field.dart';
import '../profile/my_profile.dart';
import '../profile/pick_photo.dart';
import 'driver_repository.dart';
import 'fuel.dart';
import 'fuel_fields.dart';
import 'my_driver.dart';
import 'plate.dart';

/// Opens the camera or gallery for a document photo. Tests replace it.
final documentPickerProvider =
    Provider<Future<Uint8List?> Function(BuildContext)>(
      (ref) => pickDocumentPhoto,
    );

/// "Become a driver": licence number and photos, then the car.
/// Also used to edit the application, or fix it after a rejection: the form
/// starts filled in with what was sent before.
class BecomeDriverScreen extends ConsumerStatefulWidget {
  const BecomeDriverScreen({super.key});

  @override
  ConsumerState<BecomeDriverScreen> createState() => _BecomeDriverScreenState();
}

class _BecomeDriverScreenState extends ConsumerState<BecomeDriverScreen> {
  late final DriverApplication? _sent = ref.read(myDriverProvider).value;
  late final _licence = TextEditingController(text: _sent?.licenceNumber);
  late final _plate = TextEditingController(
    text: _sent?.vehicle == null ? null : formatPlate(_sent!.vehicle!.plate),
  );
  late final _makeModel = TextEditingController(
    text: _sent?.vehicle?.makeModel,
  );
  late final _colour = TextEditingController(text: _sent?.vehicle?.colour);
  // The number KAB calls, shown as people write it ("0788123456").
  late final _phone = TextEditingController(
    text: _firstPhone == null ? null : localPhone(_firstPhone),
  );
  // From the last application, else the number on the profile, so nobody types it twice.
  late final String? _firstPhone =
      _sent?.contactPhone ?? ref.read(myProfileProvider).value?.contactPhone;
  late int _seats = _sent?.vehicle?.passengerSeats ?? 4;
  late final FuelDetails _savedFuel =
      _sent?.vehicle?.fuel ?? const FuelDetails();
  late FuelDetails? _fuel = _savedFuel; // null while the litres can't be read

  /// Photos picked in this form (not uploaded yet).
  final _newPhotos = <DriverDocument, Uint8List>{};

  /// After the first tap on "Send", show what's missing.
  bool _showErrors = false;
  bool _sending = false;
  String? _error;

  /// The four texts as the form opened, to tell whether the driver changed anything.
  late final List<String> _openedTexts;

  /// Set once the application is sent, so leaving needs no question.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _openedTexts = [_licence.text, _plate.text, _makeModel.text, _colour.text, _phone.text];
  }

  /// True when leaving now would lose something the driver typed or picked.
  bool get _changed =>
      _newPhotos.isNotEmpty ||
      _seats != (_sent?.vehicle?.passengerSeats ?? 4) ||
      _fuel?.type != _savedFuel.type ||
      _fuel?.litresPer100km != _savedFuel.litresPer100km ||
      [
            _licence.text,
            _plate.text,
            _makeModel.text,
            _colour.text,
            _phone.text,
          ].join('\u0000') !=
          _openedTexts.join('\u0000');

  /// Back (arrow or phone button) on a changed form: ask before throwing the work away.
  Future<void> _confirmLeave() async {
    final l10n = context.l10n;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.leaveApplicationQuestion),
        content: Text(l10n.leaveApplicationBody),
        actions: [
          TextButton(
            key: const Key('keep-editing'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepEditing),
          ),
          TextButton(
            key: const Key('discard-application'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.discardApplication),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      setState(() => _done = true);
      context.pop();
    }
  }

  @override
  void dispose() {
    for (final c in [_licence, _plate, _makeModel, _colour, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _hasPhoto(DriverDocument doc) =>
      _newPhotos[doc] != null || _sent?.pathOf(doc) != null;

  String? _licenceError(AppLocalizations l10n) {
    final text = _licence.text.trim();
    if (text.isEmpty) return l10n.fieldRequired;
    if (text.length < 3 || text.length > 40) return l10n.licenceInvalid;
    return null;
  }

  String? _plateError(AppLocalizations l10n) {
    if (_plate.text.trim().isEmpty) return l10n.fieldRequired;
    return isValidPlate(_plate.text) ? null : l10n.plateInvalid;
  }

  String? _requiredError(TextEditingController c, AppLocalizations l10n) =>
      c.text.trim().isEmpty ? l10n.fieldRequired : null;

  /// True when this driver gives a number for an admin to call: phones are checked
  /// by a call, and the account has no phone confirmed by SMS.
  bool get _asksForPhone =>
      ref.read(contactsProvider).phone == null &&
      (ref.read(phoneCheckedByCallProvider).value ?? false);

  String? _phoneError(AppLocalizations l10n) {
    if (!_asksForPhone) return null;
    if (_phone.text.trim().isEmpty) return l10n.fieldRequired;
    return rwandanMobile(_phone.text) == null ? l10n.phoneMobileInvalid : null;
  }

  bool _formIsValid(AppLocalizations l10n) =>
      _phoneError(l10n) == null &&
      _licenceError(l10n) == null &&
      _plateError(l10n) == null &&
      _requiredError(_makeModel, l10n) == null &&
      _requiredError(_colour, l10n) == null &&
      _fuel != null &&
      DriverDocument.values.every(_hasPhoto);

  Future<void> _pick(DriverDocument doc) async {
    // Close the keyboard, or it pops back up after the photo is chosen.
    FocusScope.of(context).unfocus();
    final bytes = await ref.read(documentPickerProvider)(context);
    if (bytes != null) setState(() => _newPhotos[doc] = bytes);
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    FocusScope.of(context).unfocus();
    setState(() {
      _showErrors = true;
      _error = null;
    });
    if (!_formIsValid(l10n)) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(myDriverProvider.notifier)
          .submit(
            licenceNumber: _licence.text,
            plate: normalizePlate(_plate.text),
            makeModel: _makeModel.text,
            colour: _colour.text,
            passengerSeats: _seats,
            fuel: _fuel!,
            newPhotos: _newPhotos,
            contactPhone: _asksForPhone ? rwandanMobile(_phone.text) : null,
          );
      if (mounted) {
        setState(() => _done = true);
        context.pop();
      }
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        setState(
          () => _error = isPlateTakenError(e)
              ? l10n.plateTaken
              : e is PostgrestException && e.code == 'KB002'
              ? l10n.driverNeedsPhone
              : l10n.errorCouldNotSave,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    String? show(String? error) => _showErrors ? error : null;

    Widget field(
      String key,
      TextEditingController c,
      String label, {
      String? hint,
      String? error,
      TextCapitalization caps = TextCapitalization.words,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        key: Key(key),
        controller: c,
        enabled: !_sending,
        textCapitalization: caps,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          errorText: show(error),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );

    // Drivers need a phone number: confirmed on their account by SMS, or (while SMS
    // codes can't reach real phones) typed in the form for an admin to call.
    // The database checks too; this says so before the form is filled in.
    final byCall = ref.watch(phoneCheckedByCallProvider);
    final hasAccountPhone = ref.watch(contactsProvider).phone != null;
    if (!hasAccountPhone && byCall.isLoading) {
      return KabScreen(
        title: l10n.becomeDriver,
        children: const [Center(child: CircularProgressIndicator())],
      );
    }
    if (!hasAccountPhone && !(byCall.value ?? false)) {
      return KabScreen(
        title: l10n.becomeDriver,
        mainButton: FilledButton(
          key: const Key('driver-add-phone'),
          onPressed: () => addContact(context, ref, email: false),
          child: Text(l10n.addPhoneTitle),
        ),
        children: [Text(l10n.driverNeedsPhone, key: const Key('driver-needs-phone'), style: theme.textTheme.bodyLarge)],
      );
    }

    return PopScope(
      canPop: _done || _sending || !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: KabScreen(
        scrollKey: const Key('apply-form'),
        title: l10n.becomeDriver,
        // A problem with sending shows right above the button, where the driver is looking.
        mainButton: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  key: const Key('apply-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            FilledButton(
              key: const Key('send-application-button'),
              onPressed: _sending ? null : _send,
              child: _sending
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.sendApplication),
            ),
          ],
        ),
        children: [
          if (_asksForPhone) ...[
            Text(l10n.driverPhoneSection, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(l10n.driverPhoneCallNote, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextField(
                key: const Key('driver-phone-field'),
                controller: _phone,
                enabled: !_sending,
                keyboardType: TextInputType.phone,
                autocorrect: false,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')),
                  LengthLimitingTextInputFormatter(16),
                ],
                decoration: InputDecoration(
                  labelText: l10n.driverPhoneLabel,
                  hintText: '078 123 4567',
                  border: const OutlineInputBorder(),
                  errorText: show(_phoneError(l10n)),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(l10n.documentsSection, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l10n.documentsPrivate, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          field(
            'licence-field',
            _licence,
            l10n.licenceNumber,
            error: _licenceError(l10n),
            caps: TextCapitalization.characters,
          ),
          _DocumentTile(
            doc: DriverDocument.nationalId,
            label: l10n.nationalIdPhoto,
            newPhoto: _newPhotos[DriverDocument.nationalId],
            savedPath: _sent?.pathOf(DriverDocument.nationalId),
            error: show(
              _hasPhoto(DriverDocument.nationalId) ? null : l10n.photoRequired,
            ),
            onTap: _sending ? null : () => _pick(DriverDocument.nationalId),
          ),
          _DocumentTile(
            doc: DriverDocument.licence,
            label: l10n.licencePhoto,
            newPhoto: _newPhotos[DriverDocument.licence],
            savedPath: _sent?.pathOf(DriverDocument.licence),
            error: show(
              _hasPhoto(DriverDocument.licence) ? null : l10n.photoRequired,
            ),
            onTap: _sending ? null : () => _pick(DriverDocument.licence),
          ),
          const SizedBox(height: 24),
          Text(l10n.carSection, style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: TextField(
              key: const Key('plate-field'),
              controller: _plate,
              enabled: !_sending,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 \-]')),
                LengthLimitingTextInputFormatter(16),
              ],
              decoration: InputDecoration(
                labelText: l10n.plate,
                hintText: 'RAB 123 C',
                border: const OutlineInputBorder(),
                errorText: show(_plateError(l10n)),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          field(
            'make-model-field',
            _makeModel,
            l10n.makeModel,
            hint: l10n.makeModelHint,
            error: _requiredError(_makeModel, l10n),
          ),
          field(
            'colour-field',
            _colour,
            l10n.colour,
            error: _requiredError(_colour, l10n),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.passengerSeats,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              IconButton.outlined(
                key: const Key('seats-minus'),
                onPressed: _sending || _seats <= 1
                    ? null
                    : () => setState(() => _seats--),
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '$_seats',
                  key: const Key('seats-value'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton.outlined(
                key: const Key('seats-plus'),
                onPressed: _sending || _seats >= 7
                    ? null
                    : () => setState(() => _seats++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FuelFields(
            initial: _savedFuel,
            showErrors: _showErrors,
            enabled: !_sending,
            onChanged: (fuel) => setState(() => _fuel = fuel),
          ),
          const SizedBox(height: 16),
          _DocumentTile(
            doc: DriverDocument.registration,
            label: l10n.registrationPhoto,
            newPhoto: _newPhotos[DriverDocument.registration],
            savedPath: _sent?.pathOf(DriverDocument.registration),
            error: show(
              _hasPhoto(DriverDocument.registration)
                  ? null
                  : l10n.photoRequired,
            ),
            onTap: _sending ? null : () => _pick(DriverDocument.registration),
          ),
        ],
      ),
    );
  }
}

/// One document photo: a small preview (or a camera icon) and its name.
class _DocumentTile extends ConsumerWidget {
  const _DocumentTile({
    required this.doc,
    required this.label,
    required this.onTap,
    this.newPhoto,
    this.savedPath,
    this.error,
  });

  final DriverDocument doc;
  final String label;
  final Uint8List? newPhoto;
  final String? savedPath;
  final String? error;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    ImageProvider? image;
    if (newPhoto != null) {
      image = MemoryImage(newPhoto!);
    } else if (savedPath != null) {
      final url = ref.watch(documentUrlProvider(savedPath!)).value;
      if (url != null) image = NetworkImage(url);
    }
    final hasPhoto = newPhoto != null || savedPath != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        key: Key('doc-${doc.name}'),
        onTap: onTap,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: error != null
                ? theme.colorScheme.error
                : theme.colorScheme.outline,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        leading: SizedBox.square(
          dimension: 48,
          child: image != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image(
                    image: image,
                    fit: BoxFit.cover,
                    // A photo that can't be shown still counts as added.
                    errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
                  ),
                )
              : const Icon(Icons.badge_outlined),
        ),
        title: Text(label),
        subtitle: error != null
            ? Text(error!, style: TextStyle(color: theme.colorScheme.error))
            : null,
        trailing: Text(
          hasPhoto ? l10n.changePhoto : l10n.addPhoto,
          style: TextStyle(color: theme.colorScheme.primary),
        ),
      ),
    );
  }
}
