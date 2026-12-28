import '../crash/crash_reports.dart';
import '../crash/crash_reports_switch.dart';
import '../auth/account_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import '../auth/auth_repository.dart';
import 'avatar.dart';
import 'delete_account.dart';
import 'my_profile.dart';
import 'phone_field.dart';
import 'pick_photo.dart';
import 'profile_repository.dart';
import 'preferences.dart';
import '../safety/blocked_people_section.dart';

/// Change your first name or photo, and sign out.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _aboutController;
  bool _busy = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final name = ref.read(myProfileProvider).value?.firstName ?? '';
    _nameController = TextEditingController(text: name);
    _aboutController = TextEditingController(text: ref.read(myProfileProvider).value?.about ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _aboutController.dispose();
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
    } catch (e, stack) {
      reportProblem(e, stack);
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

  Future<void> _saveAbout() async {
    FocusScope.of(context).unfocus();
    await _run(() => ref.read(myProfileProvider.notifier).saveAbout(_aboutController.text), context.l10n.aboutSaved);
  }

  /// Turns one preference on or off, keeping the fixed order.
  Future<void> _togglePreference(List<String> current, String key) {
    final next = [for (final k in ridePreferences) if ((k == key) != current.contains(k)) k];
    return _run(() => ref.read(myProfileProvider.notifier).setPreferences(next), context.l10n.preferencesSaved);
  }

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
        const SizedBox(height: 24),
        Text(l10n.aboutYou, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(l10n.aboutYouNote, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        TextField(
          key: const Key('about-field'),
          controller: _aboutController,
          maxLength: 200,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            key: const Key('about-save'),
            onPressed: _busy || _aboutController.text.trim() == (profile?.about ?? '').trim() ? null : _saveAbout,
            child: Text(l10n.save),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.ridePreferencesTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(l10n.ridePreferencesNote, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(
          key: const Key('preferences-choice'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in ridePreferences)
              FilterChip(
                key: Key('pref-choice-$key'),
                avatar: Icon(preferenceIcon(key), size: 18),
                showCheckmark: false,
                label: Text(preferenceLabel(l10n, key)),
                selected: profile?.preferences.contains(key) ?? false,
                onSelected: _busy || profile == null ? null : (_) => _togglePreference(profile.preferences, key),
              ),
          ],
        ),
        const SizedBox(height: 32),
        const ContactPhoneSection(),
        const BlockedPeopleSection(),
        const SizedBox(height: 32),
        const SignInMethods(),
        const CrashReportsSwitch(),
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
        const SizedBox(height: 24),
        const DeleteAccountButton(),
      ],
    );
  }
}
