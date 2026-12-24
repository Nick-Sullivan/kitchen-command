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

/// Every different time in [step], in order. A range gives its shorter end.
/// Leaves out times over 24 hours, the longest Android timer.
List<Duration> findStepTimes(String step) {
  final times = <Duration>{};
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
      times.add(Duration(seconds: shortest));
    }
  }
  return times.toList();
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
