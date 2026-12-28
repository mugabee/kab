import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import 'ride_repository.dart';

/// A place found by typing its name.
class PlaceHit {
  const PlaceHit({required this.name, required this.address, required this.point});

  final String name; // "Kimironko Market"
  final String address; // "KG 11 Ave, Kigali, Rwanda"
  final GeoPoint point;
}

/// Searches places in Rwanda through our server function `places-search`
/// (supabase/functions/places-search). The Google key stays on the server.
class PlaceSearch {
  PlaceSearch(this._client);

  final SupabaseClient _client;

  Future<List<PlaceHit>> search(String query, {GeoPoint? near}) async {
    final response = await _client.functions.invoke('places-search', body: {
      'query': query,
      if (near != null) 'lat': near.lat,
      if (near != null) 'lng': near.lng,
    });
    final places = (response.data as Map<String, dynamic>)['places'] as List;
    return [
      for (final p in places)
        PlaceHit(
          name: p['name'] as String,
          address: p['address'] as String,
          point: GeoPoint((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()),
        ),
    ];
  }
}

final placeSearchProvider = Provider<PlaceSearch>((ref) => PlaceSearch(Supabase.instance.client));

/// The search box on the map: type a name, pick one of the places found.
/// Searches 400 ms after typing stops, from 3 letters, so each word typed isn't a paid request.
class PlaceSearchBox extends ConsumerStatefulWidget {
  const PlaceSearchBox({super.key, required this.near, required this.onPicked});

  /// Where the map is now: places close to it come first.
  final GeoPoint Function() near;
  final ValueChanged<PlaceHit> onPicked;

  @override
  ConsumerState<PlaceSearchBox> createState() => _PlaceSearchBoxState();
}

enum _State { idle, searching, results, nothing, failed }

class _PlaceSearchBoxState extends ConsumerState<PlaceSearchBox> {
  final _text = TextEditingController();
  Timer? _wait;
  int _asked = 0; // only the answer to the latest search is shown
  var _state = _State.idle;
  var _hits = const <PlaceHit>[];

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _wait?.cancel();
    final query = value.trim();
    if (query.length < 3) {
      setState(() => _state = _State.idle);
      return;
    }
    _wait = Timer(const Duration(milliseconds: 400), () => _search(query));
  }

  Future<void> _search(String query) async {
    final ask = ++_asked;
    setState(() => _state = _State.searching);
    try {
      final hits = await ref.read(placeSearchProvider).search(query, near: widget.near());
      if (!mounted || ask != _asked) return;
      setState(() {
        _hits = hits;
        _state = hits.isEmpty ? _State.nothing : _State.results;
      });
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted || ask != _asked) return;
      setState(() => _state = _State.failed);
    }
  }

  void _pick(PlaceHit hit) {
    FocusManager.instance.primaryFocus?.unfocus();
    _wait?.cancel();
    _asked++;
    setState(() {
      _text.text = hit.name;
      _state = _State.idle;
    });
    widget.onPicked(hit);
  }

  void _clear() {
    _wait?.cancel();
    _asked++;
    _text.clear();
    setState(() => _state = _State.idle);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    Widget note(String text, String key) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(text, key: Key(key), style: theme.textTheme.bodySmall),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          elevation: 2,
          borderRadius: BorderRadius.circular(14),
          color: theme.colorScheme.surfaceContainerLow,
          child: TextField(
            key: const Key('place-search'),
            controller: _text,
            onChanged: _changed,
            textInputAction: TextInputAction.search,
            // Place names (often Kinyarwanda) must not be "corrected" by the phone.
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.words,
            onSubmitted: (value) {
              if (value.trim().length >= 2) {
                _wait?.cancel();
                _search(value.trim());
              }
            },
            decoration: InputDecoration(
              hintText: l10n.searchPlaceHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _state == _State.searching
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : _text.text.isEmpty
                      ? null
                      : IconButton(
                          key: const Key('place-search-clear'),
                          tooltip: l10n.clearSearch,
                          icon: const Icon(Icons.close),
                          onPressed: _clear,
                        ),
            ),
          ),
        ),
        if (_state == _State.results || _state == _State.nothing || _state == _State.failed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(14),
              color: theme.colorScheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              child: switch (_state) {
                _State.nothing => note(l10n.noPlacesFound, 'place-search-nothing'),
                _State.failed => note(l10n.placeSearchFailed, 'place-search-failed'),
                _ => ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
                    child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final (i, hit) in _hits.indexed)
                          ListTile(
                            key: Key('place-hit-$i'),
                            leading: const Icon(Icons.place_outlined),
                            title: Text(hit.name),
                            subtitle: hit.address.isEmpty ? null : Text(hit.address, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () => _pick(hit),
                          ),
                      ],
                    ),
                  ),
              },
            ),
          ),
      ],
    );
  }
}
