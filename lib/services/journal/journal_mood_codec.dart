class JournalMoodCodec {
  static const String good = 'good';
  static const String proud = 'proud';
  static const String excited = 'excited';
  static const String tired = 'tired';
  static const String drained = 'drained';
  static const String worried = 'worried';

  static const List<String> ordered = <String>[
    good,
    proud,
    excited,
    tired,
    drained,
    worried,
  ];

  static const Set<String> _positive = <String>{good, proud, excited};
  static const Set<String> _negative = <String>{tired, drained, worried};

  static const Map<String, String> _aliases = <String, String>{
    // Canonical.
    good: good,
    proud: proud,
    excited: excited,
    tired: tired,
    drained: drained,
    worried: worried,

    // Legacy Korean labels.
    '좋아요': good,
    '뿌듯해요': proud,
    '설레요': excited,
    '피곤해요': tired,
    '무기력해요': drained,
    '걱정돼요': worried,

    // English display labels seen in older/manual data.
    'feeling good': good,
    'great': good,
    'proud today': proud,
    'tired today': tired,
    'feeling tired': tired,
    'feeling drained': drained,
    'worried today': worried,
  };

  static String? normalize(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final exact = _aliases[trimmed];
    if (exact != null) {
      return exact;
    }
    return _aliases[trimmed.toLowerCase()];
  }

  static bool isPositive(String? raw) {
    final mood = normalize(raw);
    return mood != null && _positive.contains(mood);
  }

  static bool isNegative(String? raw) {
    final mood = normalize(raw);
    return mood != null && _negative.contains(mood);
  }
}
