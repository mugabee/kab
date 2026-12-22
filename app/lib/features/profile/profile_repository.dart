import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/app_localizations.dart';

/// The signed-in user's own profile.
/// The signed-in account no longer exists or was deleted.
class AccountGoneException implements Exception {
  const AccountGoneException();
}

class Profile {
  const Profile({
    required this.id,
    this.firstName,
    this.photoPath,
    this.language = 'rw',
    this.isAdmin = false,
    this.gender,
    this.about,
    this.preferences = const [],
    this.contactPhone,
  });

  final String id;
  final String? firstName;

  /// Path inside the private 'avatars' bucket, e.g. `<user id>/photo.jpg`.
  final String? photoPath;

  /// 'rw' (Kinyarwanda) or 'en' (English).
  final String language;

  /// True for KAB team members. Only decides what the app shows: the
  /// database checks again for every admin action.
  final bool isAdmin;

  /// 'female', 'male' or null (not said). Only women may post or join women-only rides;
  /// the database checks this too.
  final String? gender;

  /// A short "about me" (at most 200 characters) that others see on the profile page.
  final String? about;

  /// Ride preferences from a fixed list (see preferences.dart); the database checks the values.
  final List<String> preferences;

  /// "+2507xxxxxxxx": how the KAB team reaches this person. Typed by them, not checked
  /// by SMS. Only they and admins can read it.
  final String? contactPhone;

  bool get isFemale => gender == 'female';

  bool get hasName => (firstName ?? '').trim().isNotEmpty;

  bool get hasPhone => (contactPhone ?? '').isNotEmpty;

  Profile copyWith({
    String? firstName,
    String? photoPath,
    bool clearPhoto = false,
    String? language,
    String? gender,
    bool clearGender = false,
    String? about,
    bool clearAbout = false,
    List<String>? preferences,
    String? contactPhone,
  }) =>
      Profile(
        id: id,
        firstName: firstName ?? this.firstName,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        language: language ?? this.language,
        isAdmin: isAdmin,
        gender: clearGender ? null : (gender ?? this.gender),
        about: clearAbout ? null : (about ?? this.about),
        preferences: preferences ?? this.preferences,
        contactPhone: contactPhone ?? this.contactPhone,
      );
}

/// Loads and saves the user's first name and photo.
/// Screens use this instead of calling Supabase directly, so tests can fake it.
class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  static const _bucket = 'avatars';

  String get _userId => _client.auth.currentUser!.id;

  /// Throws [AccountGoneException] when the signed-in account no longer exists or was
  /// deleted (for example on another phone): the saved sign-in is then useless.
  Future<Profile> loadMine() async {
    final row = await _client
        .from('profiles')
        .select('id, first_name, photo_path, language, is_admin, gender, about, preferences, contact_phone, deleted_at')
        .eq('id', _userId)
        .maybeSingle();
    if (row == null || row['deleted_at'] != null) throw const AccountGoneException();
    return Profile(
      id: row['id'] as String,
      firstName: row['first_name'] as String?,
      photoPath: row['photo_path'] as String?,
      language: row['language'] as String,
      isAdmin: row['is_admin'] as bool? ?? false,
      gender: row['gender'] as String?,
      about: row['about'] as String?,
      preferences: List<String>.from(row['preferences'] as List? ?? const []),
      contactPhone: row['contact_phone'] as String?,
    );
  }

  Future<void> saveLanguage(String code) =>
      _client.from('profiles').update({'language': code}).eq('id', _userId);

  /// [gender] is 'female', 'male' or null (prefer not to say).
  Future<void> saveGender(String? gender) =>
      _client.from('profiles').update({'gender': gender}).eq('id', _userId);

  /// Empty text removes the "about me".
  Future<void> saveAbout(String about) {
    final text = about.trim();
    return _client.from('profiles').update({'about': text.isEmpty ? null : text}).eq('id', _userId);
  }

  Future<void> savePreferences(List<String> preferences) =>
      _client.from('profiles').update({'preferences': preferences}).eq('id', _userId);

  Future<void> saveFirstName(String firstName) => _client
      .from('profiles')
      .update({'first_name': firstName.trim()}).eq('id', _userId);

  /// [phone] is a full Rwandan mobile number ("+2507xxxxxxxx"); the database checks it too.
  Future<void> saveContactPhone(String phone) =>
      _client.from('profiles').update({'contact_phone': phone}).eq('id', _userId);

  /// Uploads a new photo (replacing any old one) and returns its path.
  Future<String> uploadPhoto(Uint8List jpegBytes) async {
    // The security rules only allow uploads into a folder named after your own user id.
    final path = '$_userId/photo.jpg';
    await _client.storage.from(_bucket).uploadBinary(
          path,
          jpegBytes,
          fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
        );
    await _client.from('profiles').update({'photo_path': path}).eq('id', _userId);
    return path;
  }

  Future<void> removePhoto(String path) async {
    await _client.storage.from(_bucket).remove([path]);
    await _client.from('profiles').update({'photo_path': null}).eq('id', _userId);
  }

  /// A temporary link (valid 1 hour) for showing a photo from the private bucket.
  Future<String> photoUrl(String path) =>
      _client.storage.from(_bucket).createSignedUrl(path, 3600);
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(Supabase.instance.client),
);

/// Returns an error message in the user's language, or null if the first name is fine.
/// (The database also refuses names that are empty or longer than 50 characters.)
String? validateFirstName(String input, AppLocalizations l10n) {
  final name = input.trim();
  if (name.isEmpty) return l10n.nameEmpty;
  if (name.length > 50) return l10n.nameTooLong;
  return null;
}
