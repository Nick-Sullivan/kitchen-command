/// Finds the times a step mentions ("bake for 30 minutes"), so each can have a
/// timer button.
library;

const _fractions = {
  '¼': 1 / 4, '½': 1 / 2, '¾': 3 / 4, '⅓': 1 / 3, '⅔': 2 / 3, //
};

const _words = {
  'a': 1, 'an': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, //
  'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'twelve': 12,
  'fifteen': 15, 'twenty': 20, 'thirty': 30, 'forty': 40, 'sixty': 60,
};

final _fractionChars = _fractions.keys.join();

/// "30", "1.5", "1 1/2", "1½", "2 and a half", "half an", "an", "five".
final _number =
    '(?:\\d+[\\s-]+\\d+[/⁄]\\d+|\\d+[/⁄]\\d+|\\d+\\s+and\\s+a\\s+half|'
    '\\d+\\s*[$_fractionChars]|\\d+(?:\\.\\d+)?|[$_fractionChars]|'
    '(?:a\\s+)?half(?:\\s+an?)?|(?:${_words.keys.join('|')})\\b)';

const _hour = r'(?:hours?|hrs?|h)\b\.?';
const _minute = r'(?:minutes?|mins?)\b\.?';
const _second = r'(?:seconds?|secs?)\b\.?';
const _and = r'(?:\s*,)?\s*(?:(?:and|plus)\s+)?';
const _andHalf = r'(?:\s+and\s+a\s+half\b)?';

String _of(String unit) => '$_number(?:\\s+an)?[\\s-]*$unit';

/// One time, which may be in two units: "1 hour and 15 minutes".
final _time =
    '(?:${_of(_hour)}(?:$_and${_of(_minute)}|$_andHalf)|'
    '${_of(_minute)}(?:$_and${_of(_second)}|$_andHalf)|'
    '${_of(_second)})';

/// Between the ends of a range: "25-30", "2- to 3-minute", "1 or up to 2".
const _to = r'(?:\s*-?\s*\b(?:to|or)\s+(?:up\s+to\s+)?|\s*[-–—]\s*)';

/// A time, or a range with the unit on both ends or only the last. Not the
/// end of a word or number, nor "three quarters of an hour". "1-1/2 hours" is
/// one and a half, not a range.
final _timeOrRange = RegExp(
  '(?<![\\w.,/⁄$_fractionChars]|\\bof\\s)'
  '(?:(?!\\d+-\\d+[/⁄])($_number)$_to)?($_time)(?:$_to($_time))?',
  caseSensitive: false,
);

final _part = RegExp(
  '($_number)(?:\\s+an)?[\\s-]*(?:($_hour)|($_minute)|$_second)($_andHalf)',
  caseSensitive: false,
);

/// What a time can be for. Only the plain form, as steps are instructions.
final _method = RegExp(
  r'\b(bake|barbecue|bbq|blanch|blend|blitz|boil|braise|broil|brown|caramelise|'
  r'caramelize|char|chill|cook|cool|fry|freeze|grill|heat|infuse|knead|'
  r'marinate|marinade|microwave|mix|poach|preheat|prove|proof|reduce|'
  r'refrigerate|rest|rise|roast|sauté|saute|sear|simmer|smoke|soak|stand|'
  r'steam|steep|stew|stir-fry|stir|sweat|toast|whisk)\b',
  caseSensitive: false,
);

/// A time in a step, called after its method, such as "Bake".
typedef StepTimer = ({String name, Duration length});

/// Every different time in [step], in order. A range gives its shorter end.
/// Leaves out times over 24 hours, the longest Android timer.
List<Duration> findStepTimes(String step) => [
  for (final t in findStepTimers(step)) t.length,
];

/// The same times, each called after the last method before it or, failing
/// that, the first one after.
List<StepTimer> findStepTimers(String step) {
  String nameAt(RegExpMatch time) {
    final method =
        _method.allMatches(step.substring(0, time.start)).lastOrNull ??
        _method.firstMatch(step.substring(time.end));
    if (method == null) return 'This step';
    final name = method[0]!.toLowerCase();
    return name[0].toUpperCase() + name.substring(1);
  }

  final times = <Duration, String>{};
  for (final m in _timeOrRange.allMatches(step)) {
    // "Add a second egg" isn't a time.
    if (RegExp(r'^an?\s+second\b', caseSensitive: false).hasMatch(m[0]!)) {
      continue;
    }
    final ends = [
      _seconds(m[2]!),
      if (m[1] != null) _value(m[1]!) * _unit(_part.firstMatch(m[2]!)!),
      if (m[3] != null) _seconds(m[3]!),
    ];
    final shortest = ends.reduce((a, b) => a < b ? a : b).round();
    if (shortest > 0 && shortest <= Duration.secondsPerDay) {
      times.putIfAbsent(Duration(seconds: shortest), () => nameAt(m));
    }
  }
  return [for (final e in times.entries) (name: e.value, length: e.key)];
}

/// What to do to start each method. The rest are left as written.
const _starts = {
  'bake': 'Put in the oven',
  'roast': 'Put in the oven',
  'microwave': 'Put in the microwave',
  'chill': 'Put in the fridge',
  'refrigerate': 'Put in the fridge',
  'freeze': 'Put in the freezer',
  'boil': 'Start boiling',
  'fry': 'Start frying',
  'grill': 'Start grilling',
  'poach': 'Start poaching',
  'simmer': 'Start simmering',
  'steam': 'Start steaming',
  'cool': 'Leave to cool',
  'marinate': 'Leave to marinate',
  'rest': 'Leave to rest',
  'soak': 'Leave to soak',
};

final _onlyMethod = RegExp(
  '^\\s*(${_starts.keys.join('|')})\\b'
  '(\\s+at\\s+\\d+\\s*(?:°|degrees?)?\\s*[CF]?)?(?:\\s+for)?\\s+'
  '${_timeOrRange.pattern}[\\s.!]*\$',
  caseSensitive: false,
);

/// [step] as something to do and tick off: "Put in the oven" for "Bake for 25
/// mins". Only if a method and its time is all it says; otherwise it already
/// tells you what to do, and stays as written.
String startOfStep(String step) {
  final m = _onlyMethod.firstMatch(step);
  return m == null ? step : '${_starts[m[1]!.toLowerCase()]}${m[2] ?? ''}';
}

double _seconds(String time) {
  var total = 0.0;
  for (final m in _part.allMatches(time)) {
    total += (_value(m[1]!) + (m[4]!.isEmpty ? 0 : 0.5)) * _unit(m);
  }
  return total;
}

int _unit(RegExpMatch part) => part[2] != null
    ? Duration.secondsPerHour
    : part[3] != null
    ? Duration.secondsPerMinute
    : 1;

double _value(String number) {
  final n = number.toLowerCase().trim();
  if (_words[n] case final word?) return word.toDouble();
  var total = n.contains('half') ? 0.5 : 0.0;
  for (final m in RegExp(
    '(\\d+)[/⁄](\\d+)|(\\d+(?:\\.\\d+)?)|([$_fractionChars])',
  ).allMatches(n)) {
    if (m[1] != null) {
      final bottom = int.parse(m[2]!);
      if (bottom != 0) total += int.parse(m[1]!) / bottom;
    } else {
      total += m[3] != null ? double.parse(m[3]!) : _fractions[m[4]]!;
    }
  }
  return total;
}
