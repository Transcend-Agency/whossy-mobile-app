import 'package:country_picker/country_picker.dart';

/// Where someone lives is saved as a two-letter country code
/// (users/{uid}.country_of_residence), so web and mobile match it exactly even
/// though their country lists word some names differently. This turns it back
/// into a name for display.
String? countryNameForCode(String? code) {
  if (code == null || code.trim().isEmpty) return null;
  return Country.tryParse(code.trim().toUpperCase())?.name ?? code;
}
