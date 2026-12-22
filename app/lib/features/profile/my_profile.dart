import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/language.dart';
import '../auth/auth_repository.dart';
import 'profile_repository.dart';

/// True while someone is signed in. Updates on every sign-in and sign-out.
final signedInProvider = NotifierProvider<SignedIn, bool>(SignedIn.new);

class SignedIn extends Notifier<bool> {
  @override
  bool build() {
    final auth = ref.watch(authRepositoryProvider);
    final subscription = auth.signedInChanges.listen((value) => state = value);
    ref.onDispose(subscription.cancel);
    return auth.isSignedIn;
  }
}

/// The signed-in user's profile, or null when nobody is signed in.
/// Reloads automatically when the user signs in or out.
final myProfileProvider =
    AsyncNotifierProvider<MyProfile, Profile?>(MyProfile.new, retry: _retryProfile);

/// Without a connection, keep trying every few seconds for as long as it takes, so the
/// app opens by itself once the phone is online. Other errors: Riverpod's usual limit.
Duration? _retryProfile(int retryCount, Object error) {
  if (!isConnectionError(error)) return ProviderContainer.defaultRetry(retryCount, error);
  return retryCount < 4 ? Duration(milliseconds: 500 << retryCount) : const Duration(seconds: 5);
}

class MyProfile extends AsyncNotifier<Profile?> {
  ProfileRepository get _repo => ref.read(profileRepositoryProvider);

  @override
  Future<Profile?> build() async {
    if (!ref.watch(signedInProvider)) return null;
    final repo = ref.watch(profileRepositoryProvider);
    final Profile profile;
    try {
      profile = await repo.loadMine();
    } on AccountGoneException {
      // No point retrying: sign out, and the app shows the sign-in screen.
      await ref.read(authRepositoryProvider).signOut();
      return null;
    }

    // If the user picked a language on the sign-in screen, keep it.
    final picked = ref.read(signedOutLanguageProvider);
    if (picked != null && picked != profile.language) {
      await repo.saveLanguage(picked);
      return profile.copyWith(language: picked);
    }
    return profile;
  }

  Future<void> setLanguage(String code) async {
    await _repo.saveLanguage(code);
    // Forget any sign-in screen choice so it can't override this one later.
    ref.read(signedOutLanguageProvider.notifier).choose(null);
    state = AsyncData(state.value!.copyWith(language: code));
  }

  Future<void> saveFirstName(String name) async {
    await _repo.saveFirstName(name);
    state = AsyncData(state.value!.copyWith(firstName: name.trim()));
  }

  Future<void> saveContactPhone(String phone) async {
    await _repo.saveContactPhone(phone);
    state = AsyncData(state.value!.copyWith(contactPhone: phone));
  }

  Future<void> setGender(String? gender) async {
    await _repo.saveGender(gender);
    state = AsyncData(state.value!.copyWith(gender: gender, clearGender: gender == null));
  }

  Future<void> saveAbout(String about) async {
    await _repo.saveAbout(about);
    final text = about.trim();
    state = AsyncData(state.value!.copyWith(about: text, clearAbout: text.isEmpty));
  }

  Future<void> setPreferences(List<String> preferences) async {
    await _repo.savePreferences(preferences);
    state = AsyncData(state.value!.copyWith(preferences: preferences));
  }

  Future<void> setPhoto(Uint8List jpegBytes) async {
    final path = await _repo.uploadPhoto(jpegBytes);
    // The path stays the same when a photo is replaced, so forget the old link.
    ref.invalidate(photoUrlProvider(path));
    state = AsyncData(state.value!.copyWith(photoPath: path));
  }

  Future<void> removePhoto() async {
    final path = state.value?.photoPath;
    if (path == null) return;
    await _repo.removePhoto(path);
    state = AsyncData(state.value!.copyWith(clearPhoto: true));
  }
}

/// A temporary link to show the photo stored at [path].
final photoUrlProvider = FutureProvider.family<String, String>(
  (ref, path) => ref.watch(profileRepositoryProvider).photoUrl(path),
);
