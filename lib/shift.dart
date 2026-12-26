enum ShiftKind { morning, evening, night, other }

class Shift {
  final String id;
  final DateTime day;
  final ShiftKind kind;
  final int start, end, pause, rateCents;

  const Shift({
    required this.id,
    required this.day,
    required this.kind,
    required this.start,
    required this.end,
    required this.pause,
    required this.rateCents,
  });

  int get durationMinutes => end < start ? end + 1440 - start : end - start;
  int get paidMinutes => durationMinutes - pause;
  int get grossCents => (paidMinutes * rateCents / 60).round();

  Map<String, Object> toJson() => {
        'id': id,
        'day': dateKey(day),
        'kind': kind.name,
        'start': start,
        'end': end,
        'pause': pause,
        'rateCents': rateCents,
      };

  factory Shift.fromJson(Map<String, dynamic> json) => Shift(
        id: json['id'] as String,
        day: DateTime.parse(json['day'] as String),
        kind: ShiftKind.values.byName(json['kind'] as String),
        start: json['start'] as int,
        end: json['end'] as int,
        pause: json['pause'] as int,
        rateCents: json['rateCents'] as int,
      );
}

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

String hours(int minutes) => '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
String euros(int cents) => '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €';
