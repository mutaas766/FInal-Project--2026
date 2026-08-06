/// Official emergency numbers for Somaliland — hardcoded rather than
/// user-editable, since these are fixed nationwide numbers, not something
/// that should vary per user.
///
/// Sources: Somaliland Police (police.gov.so) and UK FCDO travel advisory
/// for Somalia/Somaliland.
class EmergencyNumbers {
  static const String police = '888';
  static const String ambulance = '999';
  static const String fire = '555';

  static const List<Map<String, String>> all = [
    {'label': 'Police', 'number': police},
    {'label': 'Ambulance', 'number': ambulance},
    {'label': 'Fire Brigade', 'number': fire},
  ];
}