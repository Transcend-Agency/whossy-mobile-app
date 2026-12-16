import 'dart:convert';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Where someone lives is saved as a two-letter country code
/// (users/{uid}.country_of_residence), so web and mobile match it exactly even
/// though their country lists word some names differently. This turns it back
/// into a name for display.
String? countryNameForCode(String? code) {
  if (code == null || code.trim().isEmpty) return null;
  return Country.tryParse(code.trim().toUpperCase())?.name ?? code;
}

/// One state or region of a country: its code (saved as
/// users/{uid}.state_of_residence) and its name.
typedef StateOption = ({String code, String name});

/// The states of every country, from assets/data/states.json (the web app has
/// the same file in src/data/states.json). Keyed by two-letter country code,
/// each list sorted by name. Every listed country has at least one entry;
/// countries missing from the file have no states.
Map<String, List<StateOption>> _states = const {};
Future<void>? _loading;

/// Reads the states file once. main() waits for it before the app starts, so
/// the helpers below can be used straight away everywhere else.
Future<void> loadStates() => _loading ??= () async {
      _states = parseStates(
        await rootBundle.loadString('assets/data/states.json'),
      );
    }();

Map<String, List<StateOption>> parseStates(String json) {
  final raw = jsonDecode(json) as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      e.key: [
        for (final s in e.value as List)
          (code: (s as List)[0] as String, name: s[1] as String),
      ],
  };
}

String? _clean(String? code) {
  final c = code?.trim();
  return c == null || c.isEmpty ? null : c;
}

/// The states of [countryCode], sorted by name; empty when it has none.
List<StateOption> statesFor(String? countryCode) {
  final c = _clean(countryCode)?.toUpperCase();
  return c == null ? const [] : _states[c] ?? const [];
}

bool countryHasStates(String? countryCode) =>
    statesFor(countryCode).isNotEmpty;

/// The name of [stateCode] in [countryCode], or null when it isn't one of
/// that country's states.
String? stateName(String? countryCode, String? stateCode) {
  final s = _clean(stateCode);
  if (s == null) return null;
  for (final state in statesFor(countryCode)) {
    if (state.code == s) return state.name;
  }
  return null;
}

/// The code of a country's only state, which is picked for people
/// automatically (such as Vatican City), or null.
String? onlyStateOf(String? countryCode) {
  final states = statesFor(countryCode);
  return states.length == 1 ? states.first.code : null;
}

/// "Where you live is complete": a country, and one of its states when it
/// has any.
bool isResidenceComplete(String? countryCode, String? stateCode) {
  if (_clean(countryCode) == null) return false;
  return !countryHasStates(countryCode) ||
      stateName(countryCode, stateCode) != null;
}

/// Whether a saved user (users/{uid}) still has to say where they live.
bool needsResidence(Map<String, dynamic>? user) {
  final country = user?['country_of_residence'];
  final state = user?['state_of_residence'];
  return !isResidenceComplete(
    country is String ? country : null,
    state is String ? state : null,
  );
}

/// Where someone lives, for display: "Lagos, Nigeria", the country alone when
/// there's no valid state, or null when there's no country.
String? residenceLabel(String? countryCode, String? stateCode) {
  final country = countryNameForCode(countryCode);
  if (country == null) return null;
  final state = stateName(countryCode, stateCode);
  return state == null ? country : '$state, $country';
}
