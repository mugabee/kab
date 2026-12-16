import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Things KAB asks the phone to do: call 112, open a map link, share a message.
/// Behind a provider so widget tests can check them without a real phone.
class PhoneActions {
  const PhoneActions();

  /// Opens the phone's dialler with 112 (Rwanda's emergency number) ready to call.
  Future<bool> call112() => launchUrl(Uri(scheme: 'tel', path: '112'));

  /// Opens a link in the browser or the maps app.
  Future<bool> open(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

  /// The phone's share sheet (WhatsApp, SMS, ...). [origin] places it on iPad.
  Future<void> share(String text, {Rect? origin}) =>
      SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: origin));
}

final phoneActionsProvider = Provider<PhoneActions>((ref) => const PhoneActions());

/// A Google Maps link to a point, which opens in any browser or maps app.
Uri mapsLink(double lat, double lng) => Uri.https('www.google.com', '/maps/search/', {
  'api': '1',
  'query': '$lat,$lng',
});
