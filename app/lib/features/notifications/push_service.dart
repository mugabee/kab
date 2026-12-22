import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/env.dart';
import '../../router.dart';
import '../auth/auth_repository.dart';
import '../profile/my_profile.dart';
import '../trips/places_repository.dart';
import 'notification_repository.dart';
import 'notifications_screen.dart';

/// Phone notifications (Firebase Cloud Messaging).
///
/// The server sends them (send-push); the app only:
/// - asks permission once after sign-in and registers this phone for the person;
/// - removes this phone before signing out, so the next person on it gets nothing of theirs;
/// - opens the right screen when a notification is tapped.
/// While the app is open, the bell already updates live, so no banner is shown then.
abstract class PushService {
  /// Registers this phone for the signed-in person (asks permission the first time).
  Future<void> registerThisPhone();

  /// Removes this phone from the signed-in person (before signing out).
  Future<void> unregisterThisPhone();

  /// Tapped notifications open their screen through [router]. When a tap starts the
  /// app, it waits for [ready] (signed in, profile loaded) so start-up doesn't cover it.
  void listenForTaps(GoRouter router, PlacesRepository places, {Future<void> Function()? ready});
}

/// Used when Firebase isn't set up (tests, builds without the Firebase settings).
class NoPushService implements PushService {
  const NoPushService();
  @override
  Future<void> registerThisPhone() async {}
  @override
  Future<void> unregisterThisPhone() async {}
  @override
  void listenForTaps(GoRouter router, PlacesRepository places, {Future<void> Function()? ready}) {}
}

/// True when this build has the Firebase settings for this kind of phone.
bool get firebaseConfigured {
  if (kIsWeb || Env.firebaseProjectId.isEmpty || Env.firebaseSenderId.isEmpty) return false;
  if (Platform.isAndroid) {
    return Env.firebaseAndroidApiKey.isNotEmpty && Env.firebaseAndroidAppId.isNotEmpty;
  }
  if (Platform.isIOS) return Env.firebaseIosApiKey.isNotEmpty && Env.firebaseIosAppId.isNotEmpty;
  return false;
}

/// Starts Firebase at app start, if this build has its settings. Never stops the app.
Future<void> initFirebase() async {
  if (!firebaseConfigured) return;
  try {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: Platform.isIOS ? Env.firebaseIosApiKey : Env.firebaseAndroidApiKey,
        appId: Platform.isIOS ? Env.firebaseIosAppId : Env.firebaseAndroidAppId,
        messagingSenderId: Env.firebaseSenderId,
        projectId: Env.firebaseProjectId,
      ),
    );
  } catch (e) {
    debugPrint('Firebase not started: $e');
  }
}

class FirebasePushService implements PushService {
  FirebasePushService(this._client);

  final SupabaseClient _client;
  StreamSubscription<String>? _refresh;
  bool _tapsListening = false;

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  String get _platform => Platform.isIOS ? 'ios' : 'android';

  @override
  Future<void> registerThisPhone() async {
    if (Firebase.apps.isEmpty || _client.auth.currentSession == null) return;
    try {
      final settings = await _fcm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // On iPhone, Firebase can only make a token once Apple has given the phone
      // its own push token, which can take a few seconds after permission.
      if (Platform.isIOS) {
        for (var i = 0; i < 20 && await _fcm.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      // Registration tokens (getToken) are what the server's FCM v1 "token" field takes.
      // The newer register()/onRegistered uses installation IDs, which are off by default.
      // ignore: deprecated_member_use
      final token = await _fcm.getToken();
      if (token != null) await _register(token);
      // Firebase may change this phone's token later; keep the server up to date.
      // ignore: deprecated_member_use
      _refresh ??= _fcm.onTokenRefresh.listen((t) => _register(t));
    } catch (e) {
      // e.g. iPhone without Apple's push key yet: the app works without push.
      debugPrint('Phone notifications not available: $e');
    }
  }

  Future<void> _register(String token) async {
    if (_client.auth.currentSession == null) return;
    await _client.rpc(
      'register_device',
      params: {'p_token': token, 'p_platform': _platform},
    );
  }

  @override
  Future<void> unregisterThisPhone() async {
    if (Firebase.apps.isEmpty) return;
    try {
      await _refresh?.cancel();
      _refresh = null;
      // ignore: deprecated_member_use
      final token = await _fcm.getToken().timeout(const Duration(seconds: 5));
      if (token != null) {
        await _client
            .rpc('unregister_device', params: {'p_token': token})
            .timeout(const Duration(seconds: 5));
      }
    } catch (e) {
      // Never block signing out; the server forgets dead phones by itself.
      debugPrint('Phone not unregistered: $e');
    }
  }

  @override
  void listenForTaps(GoRouter router, PlacesRepository places, {Future<void> Function()? ready}) {
    if (Firebase.apps.isEmpty || _tapsListening) return;
    _tapsListening = true;
    void open(RemoteMessage m) {
      final kind = m.data['kind'];
      final rideId = m.data['ride_id'];
      if (kind is! String) return;
      openNotificationTarget(
        router: router,
        places: places,
        kind: notificationKindFrom(kind),
        rideId: rideId is String && rideId.isNotEmpty ? rideId : null,
      );
    }

    // Tapped while KAB was in the background...
    FirebaseMessaging.onMessageOpenedApp.listen(open);
    // ...or while it was closed (it opened KAB): wait until start-up has reached Home.
    _fcm.getInitialMessage().then((m) async {
      if (m == null) return;
      await ready?.call();
      open(m);
    });
  }
}

final pushServiceProvider = Provider<PushService>(
  (ref) => firebaseConfigured
      ? FirebasePushService(Supabase.instance.client)
      : const NoPushService(),
);

/// Keeps phone notifications going while the app runs: registers this phone whenever
/// someone is signed in, and opens tapped notifications. Watched by KabApp.
final pushStarterProvider = Provider<void>((ref) {
  final push = ref.watch(pushServiceProvider);
  if (push is NoPushService) return;
  push.listenForTaps(
    ref.watch(routerProvider),
    ref.watch(placesRepositoryProvider),
    ready: () async {
      // Signed in with a loaded profile (the router then leaves the loading screen).
      for (var i = 0; i < 60; i++) {
        if (ref.read(myProfileProvider).value?.hasName ?? false) break;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    },
  );
  final auth = ref.watch(authRepositoryProvider);
  if (auth.isSignedIn) push.registerThisPhone();
  final sub = auth.signedInChanges.distinct().listen((signedIn) {
    if (signedIn) push.registerThisPhone();
  });
  ref.onDispose(sub.cancel);
});
