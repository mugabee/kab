import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../notifications/push_service.dart';

/// Everything the app needs from sign-in, in one place.
/// Screens use this instead of calling Supabase directly, so tests can
/// replace it with a fake.
class AuthRepository {
  AuthRepository(this._client, {this.beforeSignOut});

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  /// Runs before signing out (removes this phone from phone notifications).
  final Future<void> Function()? beforeSignOut;

  bool get isSignedIn => _auth.currentSession != null;

  /// Emits true/false whenever the user signs in or out.
  Stream<bool> get signedInChanges =>
      _auth.onAuthStateChange.map((state) => state.session != null);

  /// Sends a 6-digit sign-in code: by SMS to a phone ("+250780000001")
  /// or by email to an address (anything with an "@").
  Future<void> sendCode(String to) =>
      isEmail(to) ? _auth.signInWithOtp(email: to) : _auth.signInWithOtp(phone: to);

  /// False while SMS codes can't reach real phones (setting `driver_phone_check`):
  /// signing in is then by email only. Works before signing in.
  Future<bool> smsCodesOn() async => await _client.rpc<bool>('sms_codes_on');

  /// Checks the code. On success the user is signed in.
  Future<void> verifyCode(String to, String code) => isEmail(to)
      ? _auth.verifyOTP(email: to, token: code, type: OtpType.email)
      : _auth.verifyOTP(phone: to, token: code, type: OtpType.sms);

  /// The signed-in user's phone ("250780000001", without "+") and email, if they have them.
  ({String? phone, String? email}) get contacts {
    final user = _auth.currentUser;
    String? nonEmpty(String? s) => s == null || s.isEmpty ? null : s;
    return (phone: nonEmpty(user?.phone), email: nonEmpty(user?.email));
  }

  /// Adds a phone or an email to the signed-in account: a code is sent to it,
  /// and it is only added once [confirmContact] gets the right code.
  Future<void> addContact(String to) =>
      _auth.updateUser(isEmail(to) ? UserAttributes(email: to) : UserAttributes(phone: to));

  Future<void> confirmContact(String to, String code) => isEmail(to)
      ? _auth.verifyOTP(email: to, token: code, type: OtpType.emailChange)
      : _auth.verifyOTP(phone: to, token: code, type: OtpType.phoneChange);

  Future<void> signOut() async {
    await beforeSignOut?.call();
    await _auth.signOut();
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    Supabase.instance.client,
    beforeSignOut: () => ref.read(pushServiceProvider).unregisterThisPhone(),
  ),
);

/// Whether SMS codes work. No value yet (or offline) means "not known".
final smsCodesOnProvider = FutureProvider<bool>(
  (ref) => ref.watch(authRepositoryProvider).smsCodesOn(),
);

/// The signed-in user's phone and email (reload after adding one).
final contactsProvider = Provider.autoDispose<({String? phone, String? email})>(
  (ref) => ref.watch(authRepositoryProvider).contacts,
);

bool isEmail(String to) => to.contains('@');

/// A simple check before sending: something@something.something, no spaces.
bool looksLikeEmail(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());

/// True when the server couldn't be reached (no internet, or the server is down).
/// Database calls throw the http package's ClientException, which isn't one of our
/// own dependencies, so it is recognised by name.
bool isConnectionError(Object error) =>
    error is AuthRetryableFetchException ||
    error is TimeoutException ||
    RegExp('SocketException|ClientException').hasMatch('$error');

/// Turns a sign-in error into a short message in the user's language.
/// [sendingTo] is the phone or email a code was being sent to, if that is what failed.
String authErrorMessage(Object error, AppLocalizations l10n, {String? sendingTo}) {
  if (error is AuthRetryableFetchException) {
    // With a status code, the server did answer, so the internet is fine: something on
    // the server failed. When asking for a phone code, that is the SMS (for example, no
    // SMS credit left).
    if (error.statusCode == null) return l10n.errorNoConnection;
    return sendingTo != null && !isEmail(sendingTo) ? l10n.errorSmsFailed : l10n.errorGeneric;
  }
  if (error is AuthException) {
    switch (error.code) {
      case 'otp_expired':
        return l10n.errorWrongCode;
      case 'over_sms_send_rate_limit':
      case 'over_request_rate_limit':
        return l10n.errorTooManyTries;
      case 'sms_send_failed':
        return l10n.errorSmsFailed;
      case 'over_email_send_rate_limit':
        return l10n.errorTooManyTries;
      case 'email_address_invalid':
        return l10n.errorEmailInvalid;
      case 'email_exists':
      case 'phone_exists':
        return l10n.errorContactTaken;
    }
  }
  return l10n.errorGeneric;
}
