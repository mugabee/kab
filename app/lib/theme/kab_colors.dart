import 'package:material_ui/material_ui.dart';

/// The KAB palette (docs/PROJECT_GUIDE.md, "Design"). Colour values live only here:
/// screens use Theme.of(context).colorScheme, never these values directly.
abstract final class KabColors {
  static const midnight = Color(0xFF0E1621); // primary: dark screens, main buttons, text on light
  static const gold = Color(0xFFC9A45C); // accent: logo, prices on dark, button text on midnight
  static const deepGold = Color(0xFF80652B); // accent text: prices and links on ivory or white
  static const ivory = Color(0xFFF7F3EA); // light surface; cards on midnight
  static const white = Color(0xFFFFFFFF); // raised card on ivory
  static const warmGrey = Color(0xFF6B6457); // muted text on ivory
  static const softGrey = Color(0xFF8E8A80); // muted text on midnight
  static const nightCard = Color(0xFF1A2330); // inputs and chips on midnight
  static const red = Color(0xFFC62828); // danger: SOS and serious errors
  static const plum = Color(0xFF7A3E6E); // the women-only label only

  // Dark-theme versions of red and plum: the guide's values are too faint for small text
  // on midnight (red is 3.2:1), so dark screens use these lighter shades.
  static const redOnDark = Color(0xFFF26B6B);
  static const plumOnDark = Color(0xFFD59AC6);

  // In-between shades for surfaces, borders and chips, mixed from the colours above.
  static const ivoryDeep = Color(0xFFEFE8DA); // dialogs and pressed areas on ivory
  static const ivoryDeeper = Color(0xFFE6DECC);
  static const goldTint = Color(0xFFEFE3C8); // selected chips on ivory
  static const lineLight = Color(0xFFD9D1C1); // input borders on ivory
  static const nightDeep = Color(0xFF0A1119);
  static const nightLow = Color(0xFF141D29);
  static const nightHigh = Color(0xFF222C3A);
  static const nightHighest = Color(0xFF2A3546);
  static const lineDark = Color(0xFF3A4658); // input borders on midnight
}
