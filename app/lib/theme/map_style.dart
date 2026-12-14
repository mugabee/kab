import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'kab_colors.dart';

/// The Google map's look in the dark theme: midnight land, night-card roads,
/// soft grey labels, so the map matches the rest of KAB at night.
/// Built from the KAB colours, so no colour values live in screens.
/// In the light theme the map keeps Google's normal look (null).
String? kabMapStyle(Brightness brightness) => brightness == Brightness.dark ? _darkMapStyle : null;

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

final String _darkMapStyle = jsonEncode([
  _rule(element: 'geometry', color: KabColors.midnight),
  _rule(element: 'labels.text.fill', color: KabColors.softGrey),
  _rule(element: 'labels.text.stroke', color: KabColors.midnight),
  _rule(feature: 'administrative', element: 'geometry', color: KabColors.nightHigh),
  _rule(feature: 'poi', element: 'geometry', color: KabColors.nightLow),
  _rule(feature: 'poi.park', element: 'geometry', color: KabColors.nightLow),
  _rule(feature: 'road', element: 'geometry', color: KabColors.nightCard),
  _rule(feature: 'road', element: 'geometry.stroke', color: KabColors.nightDeep),
  _rule(feature: 'road.highway', element: 'geometry', color: KabColors.nightHighest),
  _rule(feature: 'road', element: 'labels.text.fill', color: KabColors.softGrey),
  _rule(feature: 'transit', element: 'geometry', color: KabColors.nightLow),
  _rule(feature: 'water', element: 'geometry', color: KabColors.nightDeep),
  _rule(feature: 'water', element: 'labels.text.fill', color: KabColors.softGrey),
]);

Map<String, Object> _rule({String? feature, required String element, required Color color}) => {
      'featureType': ?feature,
      'elementType': element,
      'stylers': [
        {'color': _hex(color)},
      ],
    };
