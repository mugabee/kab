import 'dart:async';
import 'dart:io' show HttpException, SocketException, TlsException;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show NetworkImageLoadException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/supabase_config.dart';

/// Crash reports (Firebase Crashlytics), so the KAB team learns about problems on people's phones.
///
/// A report says what went wrong and where in the code, the KAB version and the phone model.
/// Never who: no account is attached, and [describeError] leaves out everything personal.
/// Everyone can turn reports off in Profile. Only store builds send them.
abstract class CrashReporter {
  /// False in builds that never send reports (tests, local testing).
  bool get available;
  bool get enabled;
  Future<void> setEnabled(bool on);
  void send(String problem, StackTrace? stack, {required bool fatal});
}

class NoCrashReporter implements CrashReporter {
  const NoCrashReporter();
  @override
  bool get available => false;
  @override
  bool get enabled => false;
  @override
  Future<void> setEnabled(bool on) async {}
  @override
  void send(String problem, StackTrace? stack, {required bool fatal}) {}
}

class FirebaseCrashReporter implements CrashReporter {
  FirebaseCrashlytics get _crashlytics => FirebaseCrashlytics.instance;

  @override
  bool get available => true;

  // Crashlytics itself remembers the person's choice on the phone.
  @override
  bool get enabled => _crashlytics.isCrashlyticsCollectionEnabled;

  @override
  Future<void> setEnabled(bool on) async {
    if (!on) await _crashlytics.deleteUnsentReports();
    await _crashlytics.setCrashlyticsCollectionEnabled(on);
  }

  @override
  void send(String problem, StackTrace? stack, {required bool fatal}) {
    if (!enabled) return;
    // A report that can't be sent must never cause another error.
    unawaited(
      _crashlytics
          .recordError(problem, stack, fatal: fatal, printDetails: false)
          .catchError((Object _) {}),
    );
  }
}

/// The reporter of this build; set once at app start.
CrashReporter crashReporter = const NoCrashReporter();

final crashReporterProvider = Provider<CrashReporter>((ref) => crashReporter);

/// `--dart-define=KAB_CRASH_TEST=true`: a debug build that sends one made-up problem and one
/// made-up crash after it starts, to check that reports arrive. Never in a store build.
const _crashTest = !kReleaseMode && bool.fromEnvironment('KAB_CRASH_TEST');

/// Starts crash reports. Call after Firebase has started.
Future<void> startCrashReports() async {
  if (Firebase.apps.isEmpty || !((kReleaseMode && kabOnline) || _crashTest)) return;
  crashReporter = FirebaseCrashReporter();
  if (_crashTest) await crashReporter.setEnabled(true);

  final showError = FlutterError.onError;
  FlutterError.onError = (details) {
    showError?.call(details);
    // "silent" errors are ones Flutter itself says not to report.
    if (!details.silent) reportProblem(details.exception, details.stack, fatal: true);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reportProblem(error, stack, fatal: true);
    return true;
  };

  if (_crashTest) {
    Timer(const Duration(seconds: 5), () {
      reportProblem(StateError('KAB test problem +250 780 000 000 test@example.com'), StackTrace.current);
      throw StateError('KAB test crash +250780000000 test@example.com');
    });
  }
}

final _alreadySent = <String>{};

@visibleForTesting
void forgetSentProblems() => _alreadySent.clear();

/// Tells the KAB team about a problem the app caught (the person sees "Something went wrong").
/// Everyday cases are left out: no internet, a wrong code, a rule of KAB that said no.
void reportProblem(Object error, StackTrace? stack, {bool fatal = false}) {
  final cause = error is ProviderException ? error.exception : error;
  if (isEverydayError(cause)) return;
  final problem = describeError(cause);
  // KAB retries loading by itself, and one failure can reach several screens: send it once
  // each time the app runs. Crashes are always sent.
  final place = stack.toString().split('\n').first;
  if (!fatal && !_alreadySent.add('$problem $place')) return;
  crashReporter.send(problem, stack, fatal: fatal);
}

/// Errors that are part of normal use, not mistakes in KAB.
@visibleForTesting
bool isEverydayError(Object error) {
  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error is TlsException ||
      error is NetworkImageLoadException ||
      error.runtimeType.toString().contains('ClientException')) {
    return true;
  }
  if (error is AuthException) {
    // A wrong or old code is normal. The server failing to send a code is not.
    final status = int.tryParse(error.statusCode ?? '') ?? 0;
    return status < 500;
  }
  if (error is PostgrestException) {
    final code = error.code ?? '';
    // KB…: KAB's own rules. P0001, 23505, 23514: refused by a rule or limit in the database.
    // PGRST301/303: the sign-in had just expired; the app renews it.
    return code.startsWith('KB') ||
        const {'P0001', '23505', '23514', 'PGRST301', 'PGRST303'}.contains(code);
  }
  return false;
}

/// What a report says about [error]. Messages can hold personal details (a server answer, a
/// phone number), so only the kind of error and its code are sent. Mistakes in the code itself
/// ([Error]) keep their message, without anything that looks personal.
@visibleForTesting
String describeError(Object error) {
  final kind = error.runtimeType.toString();
  return switch (error) {
    PostgrestException e => '$kind ${e.code ?? 'without a code'}',
    AuthException e => '$kind ${e.statusCode ?? ''} ${e.code ?? ''}'.trimRight(),
    FunctionException e => '$kind ${e.status}',
    StorageException e => '$kind ${e.statusCode ?? ''}'.trimRight(),
    Error e => '$kind: ${withoutPersonalDetails(e.toString())}',
    _ => kind,
  };
}

/// Removes emails, web addresses, ids, quoted text and long numbers (phones, positions, codes).
@visibleForTesting
String withoutPersonalDetails(String text) {
  final clean = text
      .replaceAll(RegExp(r'[^\s@"<>]+@[^\s@"<>]+'), '[email]')
      .replaceAll(RegExp(r'\b\w+://\S+'), '[address]')
      .replaceAll(RegExp(r'\b[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}\b'), '[id]')
      .replaceAll(RegExp(r'"[^"]*"'), '"…"')
      .replaceAll(RegExp(r'[-+]?\d+\.\d+'), '[number]')
      .replaceAll(RegExp(r'\+?\d(?:[\s().-]?\d){3,}'), '[number]');
  return clean.length <= 300 ? clean : clean.substring(0, 300);
}

/// Reports data that could not be loaded (the screens show "Something went wrong").
final class CrashObserver extends ProviderObserver {
  const CrashObserver();
  @override
  void providerDidFail(ProviderObserverContext context, Object error, StackTrace stackTrace) {
    // An error passed on by another provider was already reported there.
    if (error is ProviderException) return;
    reportProblem(error, stackTrace);
  }
}
