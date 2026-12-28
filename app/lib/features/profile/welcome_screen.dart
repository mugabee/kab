import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import '../auth/auth_repository.dart';
import '../auth/phone_number.dart';
import 'avatar.dart';
import 'my_profile.dart';
import 'phone_field.dart';
import 'pick_photo.dart';
import 'profile_repository.dart';

/// Shown once, after the first sign-in: first name and phone number (required) and
/// photo (optional). People who joined before phone numbers were required see it once
/// too, with only the phone number to fill in.
/// When both are saved, the router moves on to Home by itself.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  /// What this person still has to give. Decided once, so that a field doesn't
  /// disappear while saving.
  late final bool _asksName;
  late final bool _asksPhone;
  Uint8List? _photo;
  bool _saving = false;
  String? _nameError;
  String? _phoneError;
  String? _error;

  @override
  void initState() {
    super.initState();
    final me = ref.read(myProfileProvider).value;
    _asksName = !(me?.hasName ?? false);
    _asksPhone = !(me?.hasPhone ?? false);
    // Someone who signed in with their phone only has to confirm the number.
    final accountPhone = normalizeRwandanPhone(ref.read(contactsProvider).phone ?? '');
    if (accountPhone != null) _phoneController.text = localPhone(accountPhone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    final bytes = await pickProfilePhoto(context);
    if (bytes != null) setState(() => _photo = bytes);
  }

  Future<void> _continue() async {
    // Close the keyboard, so an error under either field can be seen.
    FocusScope.of(context).unfocus();
    final l10n = context.l10n;
    final nameError = _asksName ? validateFirstName(_nameController.text, l10n) : null;
    final phone = normalizeRwandanPhone(_phoneController.text);
    final phoneError = !_asksPhone || phone != null
        ? null
        : (_phoneController.text.trim().isEmpty ? l10n.fieldRequired : l10n.phoneMobileInvalid);
    setState(() {
      _nameError = nameError;
      _phoneError = phoneError;
      _error = null;
    });
    if (nameError != null || phoneError != null) return;

    setState(() => _saving = true);
    final profile = ref.read(myProfileProvider.notifier);
    final couldNotSave = l10n.errorCouldNotSave;
    try {
      // Photo first: the user moves on to Home once the phone and name are saved.
      if (_photo != null) await profile.setPhoto(_photo!);
      if (_asksPhone) await profile.saveContactPhone(phone!);
      if (_asksName) await profile.saveFirstName(_nameController.text);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        setState(() => _error = couldNotSave);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return KabScreen(
      title: l10n.welcomeTitle,
      mainButton: FilledButton(
        key: const Key('welcome-continue-button'),
        onPressed: _saving ? null : _continue,
        child: _saving
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(l10n.continueButton),
      ),
      children: [
        Text(_asksName ? l10n.welcomeSubtitle : l10n.welcomePhoneSubtitle),
        const SizedBox(height: 32),
        if (_asksName) ...[
        Center(
          child: GestureDetector(
            onTap: _saving ? null : _choosePhoto,
            child: Avatar(bytes: _photo, name: _nameController.text, radius: 56),
          ),
        ),
        Center(
          child: TextButton.icon(
            key: const Key('choose-photo-button'),
            onPressed: _saving ? null : _choosePhoto,
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(_photo == null ? l10n.addPhotoOptional : l10n.changePhoto),
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          key: const Key('first-name-field'),
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: _asksPhone ? TextInputAction.next : TextInputAction.done,
          maxLength: 50,
          decoration: InputDecoration(
            labelText: l10n.firstName,
            border: const OutlineInputBorder(),
            errorText: _nameError,
          ),
          onChanged: (_) => setState(() => _nameError = null),
          onSubmitted: _asksPhone ? null : (_) => _continue(),
        ),
        ],
        if (_asksPhone) ...[
          const SizedBox(height: 16),
          PhoneField(
            key: const Key('welcome-phone-field'),
            controller: _phoneController,
            errorText: _phoneError,
            enabled: !_saving,
            onChanged: (_) => setState(() => _phoneError = null),
            onSubmitted: (_) => _continue(),
          ),
          const SizedBox(height: 8),
          Text(l10n.contactPhoneNote, style: theme.textTheme.bodySmall),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ],
    );
  }
}
