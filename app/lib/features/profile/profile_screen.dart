import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import '../auth/auth_repository.dart';
import 'avatar.dart';
import 'my_profile.dart';
import 'pick_photo.dart';
import 'profile_repository.dart';

/// Change your first name or photo, and sign out.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  bool _busy = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final name = ref.read(myProfileProvider).value?.firstName ?? '';
    _nameController = TextEditingController(text: name);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Runs [action] with a spinner, and shows [done] or an error message after.
  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final couldNotSave = context.l10n.errorCouldNotSave;
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(couldNotSave)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveName() async {
    final error = validateFirstName(_nameController.text, context.l10n);
    setState(() => _nameError = error);
    if (error != null) return;
    FocusScope.of(context).unfocus();
    await _run(
      () => ref.read(myProfileProvider.notifier).saveFirstName(_nameController.text),
      context.l10n.nameSaved,
    );
  }

  Future<void> _changePhoto() async {
    final bytes = await pickProfilePhoto(context);
    if (bytes == null || !mounted) return;
    await _run(
      () => ref.read(myProfileProvider.notifier).setPhoto(bytes),
      context.l10n.photoSaved,
    );
  }

  Future<void> _removePhoto() =>
      _run(() => ref.read(myProfileProvider.notifier).removePhoto(), context.l10n.photoRemoved);

  // The new language shows at once; the snackbar is in the new language too.
  Future<void> _setLanguage(String code) => _run(
        () => ref.read(myProfileProvider.notifier).setLanguage(code),
        languageNames[code]!,
      );

  Future<void> _setGender(String? gender) =>
      _run(() => ref.read(myProfileProvider.notifier).setGender(gender), context.l10n.genderSaved);

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(myProfileProvider).value;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final savedName = profile?.firstName ?? '';
    final nameChanged = _nameController.text.trim() != savedName;

    return KabScreen(
      title: l10n.profileTitle,
      mainButton: FilledButton(
        key: const Key('save-name-button'),
        onPressed: _busy || !nameChanged ? null : _saveName,
        child: Text(l10n.saveName),
      ),
      children: [
        Center(child: Avatar(photoPath: profile?.photoPath, name: savedName, radius: 56)),
        // Wrap: with big text the two buttons go one under the other.
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              key: const Key('change-photo-button'),
              onPressed: _busy ? null : _changePhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(profile?.photoPath == null ? l10n.addPhoto : l10n.changePhoto),
            ),
            if (profile?.photoPath != null)
              TextButton(
                key: const Key('remove-photo-button'),
                onPressed: _busy ? null : _removePhoto,
                child: Text(l10n.removePhoto),
              ),
          ],
        ),
        const SizedBox(height: 24),
        TextField(
          key: const Key('profile-name-field'),
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          maxLength: 50,
          decoration: InputDecoration(
            labelText: l10n.firstName,
            border: const OutlineInputBorder(),
            errorText: _nameError,
          ),
          onChanged: (_) => setState(() => _nameError = null),
          onSubmitted: (_) => _saveName(),
        ),
        const SizedBox(height: 24),
        Text(l10n.language, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          key: const Key('language-selector'),
          segments: [
            for (final code in supportedLanguages) ButtonSegment(value: code, label: Text(languageNames[code]!)),
          ],
          selected: {profile?.language ?? 'rw'},
          showSelectedIcon: false,
          onSelectionChanged: _busy ? null : (picked) => _setLanguage(picked.single),
        ),
        const SizedBox(height: 24),
        Text(l10n.gender, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(l10n.genderNote, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        // Wrap: at large text sizes the three choices go on more lines.
        Wrap(
          key: const Key('gender-choice'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label) in [
              ('female', l10n.genderFemale),
              ('male', l10n.genderMale),
              (null, l10n.genderNotSaid),
            ])
              ChoiceChip(
                key: Key('gender-${value ?? 'none'}'),
                label: Text(label),
                selected: profile?.gender == value,
                // Tapping the chosen one again does nothing (it stays highlighted, not greyed out).
                onSelected: _busy
                    ? null
                    : (_) {
                        if (profile?.gender != value) _setGender(value);
                      },
              ),
          ],
        ),
        const SizedBox(height: 32),
        TextButton.icon(
          key: const Key('about-button'),
          onPressed: () => context.push('/about'),
          icon: const Icon(Icons.help_outline),
          label: Text(l10n.aboutTitle),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('sign-out-button'),
          onPressed: _busy ? null : () => ref.read(authRepositoryProvider).signOut(),
          icon: const Icon(Icons.logout),
          label: Text(l10n.signOut),
          style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
        ),
      ],
    );
  }
}
