import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

import 'env.dart';

/// Whether the app uses the online KAB project. Release builds (the stores) always do unless
/// told otherwise, so a forgotten setting can't ship an app that looks for this Mac.
/// Debug builds use the local database; `--dart-define=KAB_ONLINE=true` switches them.
const kabOnline = bool.fromEnvironment('KAB_ONLINE', defaultValue: kReleaseMode);

/// The Supabase address the app should use on this device.
///
/// The Android emulator cannot reach the Mac through 127.0.0.1 or localhost
/// (that means the emulator itself), so it uses its special address 10.0.2.2
/// instead. The iPhone simulator and real servers use the address as written.
String get supabaseUrl {
  if (kabOnline) return Env.onlineSupabaseUrl;
  const url = Env.supabaseUrl;
  if (!kIsWeb && Platform.isAndroid) {
    return url
        .replaceFirst('127.0.0.1', '10.0.2.2')
        .replaceFirst('localhost', '10.0.2.2');
  }
  return url;
}

const supabasePublishableKey = kabOnline ? Env.onlinePublishableKey : Env.supabasePublishableKey;
