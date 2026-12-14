import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import 'avatar.dart';
import 'my_profile.dart';
import 'pick_photo.dart';
import 'profile_repository.dart';

/// Shown once, after the first sign-in: first name (required) and photo (optional).
/// When the name is saved, the router moves on to Home by itself.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _nameController = TextEditingController();
  Uint8List? _photo;
  bool _saving = false;
  String? _nameError;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    final bytes = await pickProfilePhoto(context);
    if (bytes != null) setState(() => _photo = bytes);
  }

  Future<void> _continue() async {
    final nameError = validateFirstName(_nameController.text, context.l10n);
    setState(() {
      _nameError = nameError;
      _error = null;
    });
    if (nameError != null) return;

    setState(() => _saving = true);
    final profile = ref.read(myProfileProvider.notifier);
    final couldNotSave = context.l10n.errorCouldNotSave;
    try {
      // Photo first: saving the name is what moves the user on to Home.
      if (_photo != null) await profile.setPhoto(_photo!);
      await profile.saveFirstName(_nameController.text);
    } catch (_) {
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
        Text(l10n.welcomeSubtitle),
        const SizedBox(height: 32),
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
          textInputAction: TextInputAction.done,
          maxLength: 50,
          decoration: InputDecoration(
            labelText: l10n.firstName,
            border: const OutlineInputBorder(),
            errorText: _nameError,
          ),
          onChanged: (_) => setState(() => _nameError = null),
          onSubmitted: (_) => _continue(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ],
    );
  }
}
