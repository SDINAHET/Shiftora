enum ShiftKind { morning, evening, night, other }

class Shift {
  final String id;
  final DateTime day;
  final ShiftKind kind;
  final int start, end, pause, rateCents;
  final bool recorded;
  final int? elapsedMinutes;
  final String? contractId;
  final bool rateOverride, mealEligible, coldEligible;
  final int? mealCents; // null preserves historical contract-derived meal

  const Shift({
    required this.id,
    required this.day,
    required this.kind,
    required this.start,
    required this.end,
    required this.pause,
    required this.rateCents,
    this.recorded = false,
    this.elapsedMinutes,
    this.contractId,
    this.rateOverride=false,
    this.mealEligible=true,
    this.mealCents,
    this.coldEligible=true,
  });

  int get durationMinutes =>
      elapsedMinutes ?? (end < start ? end + 1440 - start : end - start);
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
        'recorded': recorded,
        if(contractId!=null) 'contractId':contractId!,
        if(mealCents!=null) 'mealCents':mealCents!,
        'rateOverride':rateOverride,'mealEligible':mealEligible,'coldEligible':coldEligible,
        if (elapsedMinutes != null) 'elapsedMinutes': elapsedMinutes!,
      };

  factory Shift.fromJson(Map<String, dynamic> json) => Shift(
        id: json['id'] as String,
        day: DateTime.parse(json['day'] as String),
        kind: ShiftKind.values.byName(json['kind'] as String),
        start: json['start'] as int,
        end: json['end'] as int,
        pause: json['pause'] as int,
        rateCents: json['rateCents'] as int,
        recorded: json['recorded'] as bool? ?? false,
        elapsedMinutes: json['elapsedMinutes'] as int?,
        contractId:json['contractId'] as String?,mealCents:json['mealCents'] as int?,rateOverride:json['rateOverride'] as bool? ?? false,
        mealEligible:json['mealEligible'] as bool? ?? true,coldEligible:json['coldEligible'] as bool? ?? true,
      );
}

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
String hours(int minutes) => '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
String euros(int cents) => '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €';
int minutesOf(DateTime date) => date.hour * 60 + date.minute;

class Rotation {
  final String name;
  final List<ShiftKind?> pattern;
  const Rotation(this.name, this.pattern);
}
const rotations = [
  Rotation('2×8 · 5 matin / 2 repos / 5 soir / 2 repos', [
    ShiftKind.morning, ShiftKind.morning, ShiftKind.morning, ShiftKind.morning, ShiftKind.morning, null, null,
    ShiftKind.evening, ShiftKind.evening, ShiftKind.evening, ShiftKind.evening, ShiftKind.evening, null, null,
  ]),
  Rotation('3×8 · 2 matin / 2 soir / 2 nuit / 2 repos', [
    ShiftKind.morning, ShiftKind.morning, ShiftKind.evening, ShiftKind.evening,
    ShiftKind.night, ShiftKind.night, null, null,
  ]),
  Rotation('4 jours / 4 repos', [
    ShiftKind.morning, ShiftKind.morning, ShiftKind.morning, ShiftKind.morning, null, null, null, null,
  ]),
];

/// Adds only on empty planned days; never changes historical records.
List<Shift> generateRotation({
  required DateTime start,
  required int days,
  required Rotation rotation,
  required int rateCents,
  required int pause,
  required Iterable<Shift> existing,
  int mealCents=0,
}) {
  if(days<1 || days>366 || rotation.pattern.isEmpty || pause<0 || pause>=480 || rateCents<0 || mealCents<0 || mealCents>1000000) {
    throw ArgumentError('Invalid rotation parameters');
  }
  final occupied = existing.where((s)=>!s.recorded).map((s)=>dateKey(s.day)).toSet();
  return [
    for (var i=0; i<days; i++)
      if (rotation.pattern[i % rotation.pattern.length] != null &&
          !occupied.contains(dateKey(DateTime(start.year,start.month,start.day+i))))
        _rotationShift(DateTime(start.year,start.month,start.day+i), rotation.pattern[i % rotation.pattern.length]!, rateCents, pause, mealCents)
  ];
}

Shift _rotationShift(DateTime date, ShiftKind kind, int rate, int pause, int mealCents) {
  final begin = switch(kind) {
    ShiftKind.morning => 360,
    ShiftKind.evening => 840,
    ShiftKind.night => 1320,
    ShiftKind.other => 540,
  };
  return Shift(id:'rotation-${dateKey(date)}', day:date, kind:kind,
      start:begin, end:(begin+480)%1440, pause:pause, rateCents:rate,mealCents:mealCents,mealEligible:mealCents>0);
}

String shiftsCsv(Iterable<Shift> shifts) {
  final ordered = shifts.toList()..sort((a,b) {
    final day = a.day.compareTo(b.day);
    return day != 0 ? day : a.start.compareTo(b.start);
  });
  return [
    'Date;Source;Type;Début;Fin;Pause (min);Temps payé (min);Brut estimé (EUR)',
    for(final s in ordered)
      '${dateKey(s.day)};${s.recorded?"Pointage":"Planning"};${s.kind.name};${clock(s.start)};${clock(s.end)};${s.pause};${s.paidMinutes};${(s.grossCents/100).toStringAsFixed(2).replaceAll(".",",")}'
  ].join('\n');
}

DateTime shiftStart(Shift shift) => DateTime(
    shift.day.year, shift.day.month, shift.day.day,
    shift.start ~/ 60, shift.start % 60);

DateTime shiftEnd(Shift shift) {
  if (shift.elapsedMinutes != null) {
    return shiftStart(shift).add(Duration(minutes: shift.elapsedMinutes!));
  }
  return DateTime(shift.day.year, shift.day.month,
      shift.day.day + (shift.end < shift.start ? 1 : 0),
      shift.end ~/ 60, shift.end % 60);
}

/// Only compare records of the same kind (planned OR actually worked).
bool overlaps(Shift a, Shift b) =>
    a.id != b.id && a.recorded == b.recorded &&
    shiftStart(a).isBefore(shiftEnd(b)) && shiftStart(b).isBefore(shiftEnd(a));

Shift recordFromPlan(Shift plan, String id) => Shift(
    id:id, day:plan.day, kind:plan.kind, start:plan.start, end:plan.end,
    pause:plan.pause, rateCents:plan.rateCents, recorded:true,contractId:plan.contractId,rateOverride:plan.rateOverride,mealEligible:plan.mealEligible,mealCents:plan.mealCents,coldEligible:plan.coldEligible);

/// Reject corrupt backup records before persisting.
bool validShift(Shift s) =>
    s.id.isNotEmpty && s.id.length <= 200 &&
    s.day.year >= 2000 && s.day.year <= 2100 &&
    s.start >= 0 && s.start < 1440 && s.end >= 0 && s.end < 1440 &&
    s.durationMinutes > 0 && s.durationMinutes < 1440 &&
    s.pause >= 0 && s.pause < s.durationMinutes &&
    s.rateCents >= 0 && s.rateCents <= 1000000 && (s.mealCents==null||(s.mealCents!>=0&&s.mealCents!<=1000000));
