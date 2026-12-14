import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/profile/my_profile.dart';
import 'app_localizations.dart';

/// The two languages the app speaks. Kinyarwanda comes first: it is the default.
const supportedLanguages = ['rw', 'en'];

/// Each language's name written in that language, for the language buttons.
const languageNames = {'rw': 'Ikinyarwanda', 'en': 'English'};

/// The language picked on the sign-in screen, before we know who the user is.
/// null means "not picked". When the user signs in, this choice is saved to
/// their profile (see MyProfile).
final signedOutLanguageProvider =
    NotifierProvider<SignedOutLanguage, String?>(SignedOutLanguage.new);

class SignedOutLanguage extends Notifier<String?> {
  SignedOutLanguage({this.initial});

  final String? initial;

  @override
  String? build() => initial;

  void choose(String? code) => state = code;
}

/// The last signed-in user's language, so the sign-in screen stays in that
/// language after they sign out. Only used for display: unlike
/// [signedOutLanguageProvider], it is never saved to anyone's profile.
final lastLanguageProvider = NotifierProvider<LastLanguage, String?>(LastLanguage.new);

class LastLanguage extends Notifier<String?> {
  @override
  String? build() {
    ref.listen(myProfileProvider, (_, next) {
      final language = next.value?.language;
      if (language != null) state = language;
    });
    return null;
  }
}

/// The language the app shows right now, in this order:
/// the signed-in user's saved language, the one picked on the sign-in screen,
/// the last signed-in user's language, and otherwise Kinyarwanda.
final appLanguageProvider = Provider<String>((ref) {
  // Watch all three every time, so each one keeps itself up to date.
  final saved = ref.watch(myProfileProvider).value?.language;
  final picked = ref.watch(signedOutLanguageProvider);
  final last = ref.watch(lastLanguageProvider);
  return saved ?? picked ?? last ?? 'rw';
});

/// Everything MaterialApp needs to show the app in Kinyarwanda or English.
///
/// Flutter's own built-in texts (for example "Back" or "Copy") do not exist in
/// Kinyarwanda, so for those we use the English ones. All of KAB's own texts
/// come from lib/l10n/app_rw.arb and app_en.arb.
final appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  // Kinyarwanda: Flutter's built-in texts in English.
  ...GlobalMaterialLocalizations.delegates.map(_EnglishFallback.new),
  // English: Flutter's built-in texts as normal.
  ...GlobalMaterialLocalizations.delegates,
];

const appSupportedLocales = [Locale('rw'), Locale('en')];

/// Loads Flutter's English texts when the app is in Kinyarwanda.
class _EnglishFallback extends LocalizationsDelegate<dynamic> {
  const _EnglishFallback(this._english);

  final LocalizationsDelegate<dynamic> _english;

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'rw';

  @override
  Future<dynamic> load(Locale locale) => _english.load(const Locale('en'));

  @override
  bool shouldReload(_EnglishFallback old) => false;

  // Tells Flutter which kind of texts this provides (Material, Cupertino, ...).
  @override
  Type get type => _english.type;
}

/// Short way to reach the translated texts: `context.l10n.sendCode`.
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
