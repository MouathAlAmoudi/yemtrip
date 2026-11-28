// Typed view of the YEMAI agents response (supabase/functions/agents).
// Parsing is lenient: a missing or wrong field becomes an empty value, so an
// older saved trip (or a partial reply) never crashes the UI.

List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? [for (final x in v) if (x is Map) x.cast<String, dynamic>()] : const [];

List<String> _strings(Object? v) => v is List ? [for (final x in v) if (x != null) '$x'] : const [];

String _str(Object? v) => v == null ? '' : '$v';
String? _strOrNull(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
double? _num(Object? v) => v is num ? v.toDouble() : null;
int? _int(Object? v) => v is num ? v.round() : null;
Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};

/// Why the request failed — each kind has its own friendly message.
enum AgentErrorKind { network, busy, limit, timeout, auth, server }

class AgentException implements Exception {
  const AgentException(this.kind, [this.detail = '']);
  final AgentErrorKind kind;
  final String detail;

  /// app_strings key for the message shown to the user.
  String get messageKey => switch (kind) {
        AgentErrorKind.network => 'ai_err_network',
        AgentErrorKind.busy => 'ai_err_busy',
        AgentErrorKind.limit => 'ai_err_limit',
        AgentErrorKind.timeout => 'ai_err_timeout',
        AgentErrorKind.auth => 'ai_err_auth',
        AgentErrorKind.server => 'ai_err_server',
      };

  /// Maps a server error to a kind. The server sends a fixed [code]
  /// (`auth`, `rate_limited`, `busy`, `timeout`, `bad_request`, `too_large`,
  /// `server`) with a generic message; older replies only had the text.
  static AgentException fromServer(int? status, String detail, {String? code}) {
    switch (code) {
      case 'auth':
        return AgentException(AgentErrorKind.auth, detail);
      case 'rate_limited':
        return AgentException(AgentErrorKind.limit, detail);
      case 'busy':
        return AgentException(AgentErrorKind.busy, detail);
      case 'timeout':
        return AgentException(AgentErrorKind.timeout, detail);
      case 'bad_request' || 'too_large' || 'server':
        return AgentException(AgentErrorKind.server, detail);
    }
    final d = detail.toLowerCase();
    if (status == 401 || status == 403) return AgentException(AgentErrorKind.auth, detail);
    // The user's own limit (20 requests / hour), not Gemini's quota.
    if (d.contains('rate_limited')) return AgentException(AgentErrorKind.limit, detail);
    if (d.contains('429') || d.contains('503') || d.contains('quota') || d.contains('overloaded') ||
        d.contains('unavailable') || status == 429 || status == 503) {
      return AgentException(AgentErrorKind.busy, detail);
    }
    if (d.contains('did not answer in time') || d.contains('timeout') || status == 504 || status == 546) {
      return AgentException(AgentErrorKind.timeout, detail);
    }
    return AgentException(AgentErrorKind.server, detail);
  }

  @override
  String toString() => 'AgentException($kind, $detail)';
}

class PlaceDetailsInfo {
  const PlaceDetailsInfo({this.history = '', this.nature = '', this.activities = const [], this.bestTime = '', this.tip = ''});
  final String history;
  final String nature;
  final List<String> activities;
  final String bestTime;
  final String tip;

  factory PlaceDetailsInfo.fromJson(Map<String, dynamic> j) => PlaceDetailsInfo(
        history: _str(j['history']),
        nature: _str(j['nature']),
        activities: _strings(j['activities']),
        bestTime: _str(j['best_time']),
        tip: _str(j['tip']),
      );
}

/// A place the agents talked about. [id] is a catalog id (null = not in our DB).
class AgentPlace {
  const AgentPlace({required this.id, required this.name, this.type = '', this.city = '', this.reason = '', this.details});
  final String? id;
  final String name;
  final String type;
  final String city;
  final String reason;
  final PlaceDetailsInfo? details;

  factory AgentPlace.fromJson(Map<String, dynamic> j) => AgentPlace(
        id: _strOrNull(j['id']),
        name: _str(j['name']),
        type: _str(j['type']),
        city: _str(j['city']),
        reason: _str(j['reason']),
        details: j['details'] is Map ? PlaceDetailsInfo.fromJson(_map(j['details'])) : null,
      );
}

class PlanSlot {
  const PlanSlot({
    this.placeId,
    this.placeName,
    this.activity = '',
    this.lat,
    this.lng,
    this.distanceKm,
    this.travelMinutes,
    this.fromPreviousDay = false,
    this.moveToCityId,
    this.moveToCityName,
  });
  final String? placeId;
  final String? placeName;
  final String activity;
  final double? lat;
  final double? lng;
  final double? distanceKm;
  final int? travelMinutes;
  final bool fromPreviousDay;
  final String? moveToCityId;
  final String? moveToCityName;

  bool get isDrive => placeId == null && moveToCityId != null;

  factory PlanSlot.fromJson(Map<String, dynamic> j) => PlanSlot(
        placeId: _strOrNull(j['place_id']),
        placeName: _strOrNull(j['place_name']),
        activity: _str(j['activity']),
        lat: _num(j['lat']),
        lng: _num(j['lng']),
        distanceKm: _num(j['distance_km']),
        travelMinutes: _int(j['travel_minutes']),
        fromPreviousDay: j['from_previous_day'] == true,
        moveToCityId: _strOrNull(j['move_to_city_id']),
        moveToCityName: _strOrNull(j['move_to_city_name']),
      );
}

class PlanDay {
  const PlanDay({
    required this.day,
    this.date = '',
    this.title = '',
    this.reason = '',
    this.overnightCityId,
    this.overnightCityName,
    required this.slots,
  });
  final int day;
  final String date;
  final String title;
  final String reason;
  final String? overnightCityId;
  final String? overnightCityName;

  /// morning, afternoon, evening (always 3).
  final List<PlanSlot> slots;

  factory PlanDay.fromJson(Map<String, dynamic> j) => PlanDay(
        day: _int(j['day']) ?? 1,
        date: _str(j['date']),
        title: _str(j['title']),
        reason: _str(j['reason']),
        overnightCityId: _strOrNull(j['overnight_city_id']),
        overnightCityName: _strOrNull(j['overnight_city_name']),
        slots: [for (final k in const ['morning', 'afternoon', 'evening']) PlanSlot.fromJson(_map(j[k]))],
      );
}

class RemovedPlace {
  const RemovedPlace({this.placeId, required this.name, required this.reason});
  final String? placeId;
  final String name;
  final String reason;
}

class AgentPlan {
  const AgentPlan({this.summary = '', this.changes = '', this.removed = const [], required this.days});
  final String summary;
  final String changes;
  final List<RemovedPlace> removed;
  final List<PlanDay> days;

  /// Catalog ids in plan order (no repeats).
  List<String> get placeIds => {
        for (final d in days)
          for (final s in d.slots)
            if (s.placeId != null) s.placeId!,
      }.toList();

  factory AgentPlan.fromJson(Map<String, dynamic> j) => AgentPlan(
        summary: _str(j['summary']),
        changes: _str(j['changes']),
        removed: [
          for (final r in _maps(j['removed']))
            RemovedPlace(placeId: _strOrNull(r['place_id']), name: _str(r['place_name']), reason: _str(r['reason'])),
        ],
        days: [for (final d in _maps(j['days'])) PlanDay.fromJson(d)],
      );
}

class DayWeather {
  const DayWeather({
    required this.day,
    this.date = '',
    this.source = 'none',
    this.summary = '',
    this.tempMax,
    this.tempMin,
    this.rainMm,
    this.rainChance,
    this.windKmh,
    this.uv,
    this.code,
    this.rainy = false,
    this.veryHot = false,
  });
  final int day;
  final String date;

  /// forecast | last_year | none
  final String source;
  final String summary;
  final double? tempMax;
  final double? tempMin;
  final double? rainMm;
  final int? rainChance;
  final double? windKmh;
  final double? uv;
  final int? code;
  final bool rainy;
  final bool veryHot;

  factory DayWeather.fromJson(Map<String, dynamic> j) => DayWeather(
        day: _int(j['day']) ?? 1,
        date: _str(j['date']),
        source: _str(j['source']).isEmpty ? 'none' : _str(j['source']),
        summary: _str(j['summary']),
        tempMax: _num(j['temp_max']),
        tempMin: _num(j['temp_min']),
        rainMm: _num(j['precipitation_mm']),
        rainChance: _int(j['rain_chance']),
        windKmh: _num(j['wind_max_kmh']),
        uv: _num(j['uv_max']),
        code: _int(j['weather_code']),
        rainy: j['rainy'] == true,
        veryHot: j['very_hot'] == true,
      );
}

class PlaceTip {
  const PlaceTip(this.type, this.tip);

  /// coast | mountains | desert | old_city
  final String type;
  final String tip;
}

class AgentPrep {
  const AgentPrep({
    this.weather = const [],
    this.clothing = const [],
    this.items = const [],
    this.safety = const [],
    this.placeTips = const [],
  });
  final List<DayWeather> weather;
  final List<String> clothing;
  final List<String> items;
  final List<String> safety;
  final List<PlaceTip> placeTips;

  bool get hasTips => clothing.isNotEmpty || items.isNotEmpty || safety.isNotEmpty || placeTips.isNotEmpty;

  DayWeather? weatherFor(int day) {
    for (final w in weather) {
      if (w.day == day) return w;
    }
    return null;
  }

  factory AgentPrep.fromJson(Map<String, dynamic> j) => AgentPrep(
        weather: [for (final w in _maps(j['weather'])) DayWeather.fromJson(w)],
        clothing: _strings(j['clothing']),
        items: _strings(j['items']),
        safety: _strings(j['safety']),
        placeTips: [for (final t in _maps(j['place_tips'])) PlaceTip(_str(t['type']), _str(t['tip']))],
      );
}

class RevisionProblem {
  const RevisionProblem({required this.day, required this.issue, required this.source});
  final int? day;
  final String issue;

  /// order_check | prep
  final String source;
}

class Revision {
  const Revision({required this.round, required this.problems, this.feedback = ''});
  final int round;
  final List<RevisionProblem> problems;
  final String feedback;

  factory Revision.fromJson(Map<String, dynamic> j) => Revision(
        round: _int(j['round']) ?? 1,
        feedback: _str(j['feedback']),
        problems: [
          for (final p in _maps(j['problems']))
            RevisionProblem(day: _int(p['day']), issue: _str(p['issue']), source: _str(p['source'])),
        ],
      );
}

/// One step of the agent trace (`_shared/trace.ts`).
class TraceStep {
  const TraceStep({
    required this.agent,
    this.input = '',
    this.output = '',
    this.startedAt,
    this.durationMs = 0,
    this.round = 0,
    this.details = const {},
    this.error,
  });
  final String agent;
  final String input;
  final String output;
  final DateTime? startedAt;
  final int durationMs;
  final int round;

  /// Small readable facts (newer trips only; older ones fall back to the result).
  final Map<String, dynamic> details;
  final String? error;

  factory TraceStep.fromJson(Map<String, dynamic> j) => TraceStep(
        agent: _str(j['agent']),
        input: _str(j['input']),
        output: _str(j['output']),
        startedAt: DateTime.tryParse(_str(j['startedAt'])),
        durationMs: _int(j['durationMs']) ?? 0,
        round: _int(j['round']) ?? 0,
        details: _map(j['details']),
        error: _strOrNull(j['error']),
      );
}

/// Everything one agents call returned (also rebuilt from a saved trip).
class AgentResult {
  const AgentResult({
    this.lang = 'ar',
    this.intent = '',
    this.answer = '',
    this.followUps = const [],
    this.interests = const [],
    this.cityIds = const [],
    this.placeIds = const [],
    this.places = const [],
    this.plan,
    this.prep,
    this.revisions = const [],
    this.dates = const [],
    this.trace = const [],
    this.savedTripId,
  });

  final String lang;
  final String intent;
  final String answer;
  final List<String> followUps;
  final List<String> interests;
  final List<String> cityIds;
  final List<String> placeIds;
  final List<AgentPlace> places;
  final AgentPlan? plan;
  final AgentPrep? prep;
  final List<Revision> revisions;
  final List<String> dates;
  final List<TraceStep> trace;
  final String? savedTripId;

  bool get hasPlan => plan != null && plan!.days.isNotEmpty;

  /// The same result with another trace (loaded later for a saved trip).
  AgentResult withTrace(List<TraceStep> steps) => AgentResult(
        lang: lang,
        intent: intent,
        answer: answer,
        followUps: followUps,
        interests: interests,
        cityIds: cityIds,
        placeIds: placeIds,
        places: places,
        plan: plan,
        prep: prep,
        revisions: revisions,
        dates: dates,
        trace: steps,
        savedTripId: savedTripId,
      );

  int get totalMs => trace.fold(0, (s, t) => s + t.durationMs);

  factory AgentResult.fromJson(Map<String, dynamic> j) => AgentResult(
        lang: _str(j['lang']).isEmpty ? 'ar' : _str(j['lang']),
        intent: _str(j['intent']),
        answer: _str(j['answer']),
        followUps: _strings(j['follow_ups']),
        interests: _strings(j['interests']),
        cityIds: _strings(j['city_ids']),
        placeIds: _strings(j['place_ids']),
        places: [for (final p in _maps(j['places'])) AgentPlace.fromJson(p)],
        plan: j['plan'] is Map ? AgentPlan.fromJson(_map(j['plan'])) : null,
        prep: j['prep'] is Map ? AgentPrep.fromJson(_map(j['prep'])) : null,
        revisions: [for (final r in _maps(j['revisions'])) Revision.fromJson(r)],
        dates: _strings(j['dates']),
        trace: [for (final t in _maps(j['trace'])) TraceStep.fromJson(t)],
        savedTripId: _strOrNull(_map(j['saved'])['trip_id']),
      );
}

/// Parses a stored `agent_trace_json` (a list of steps; anything else = none).
List<TraceStep> parseTrace(Object? json) => [for (final t in _maps(json)) TraceStep.fromJson(t)];

/// A row of the `trips` table: the request + the agents' result + the trace.
class SavedTrip {
  const SavedTrip({
    required this.id,
    required this.createdAt,
    required this.result,
    this.message = '',
    this.formCityId,
    this.interests = const [],
    this.traceLoaded = true,
  });

  final String id;
  final DateTime createdAt;
  final AgentResult result;
  final String message;
  final String? formCityId;
  final List<String> interests;

  /// False when the row came from the My Trips list, which leaves out
  /// `agent_trace_json`; the trace is loaded when the trip details open.
  final bool traceLoaded;

  /// The same trip with its trace (from [Backend.fetchTripTrace]).
  SavedTrip withTrace(List<TraceStep> steps) => SavedTrip(
        id: id,
        createdAt: createdAt,
        result: result.withTrace(steps),
        message: message,
        formCityId: formCityId,
        interests: interests,
      );

  /// True for a plan kept in memory only (the save on the server failed).
  bool get isLocal => id.startsWith('local-');
  int get daysCount => result.plan?.days.length ?? 0;
  int get placesCount => result.plan?.placeIds.length ?? 0;

  factory SavedTrip.fromRow(Map<String, dynamic> r) {
    final req = _map(r['request']);
    final planJson = _map(r['plan_json']);
    final form = _map(req['form']);
    final result = AgentResult.fromJson({
      ...planJson,
      'lang': req['lang'],
      'intent': req['intent'],
      'interests': req['interests'],
      'city_ids': req['city_ids'],
      'dates': req['dates'],
      'trace': r['agent_trace_json'],
      'saved': {'trip_id': r['id']},
    });
    return SavedTrip(
      id: _str(r['id']),
      createdAt: DateTime.tryParse(_str(r['created_at']))?.toLocal() ?? DateTime.now(),
      result: result,
      message: _str(req['message']),
      formCityId: _strOrNull(form['city']),
      interests: form['interests'] is List ? _strings(form['interests']) : result.interests,
      traceLoaded: r.containsKey('agent_trace_json'),
    );
  }

  /// A just-finished result (saved on the server as [id], or local).
  factory SavedTrip.fromResult(AgentResult r, {required String id, String message = '', String? cityId, List<String>? interests}) =>
      SavedTrip(
        id: id,
        createdAt: DateTime.now(),
        result: r,
        message: message,
        formCityId: cityId,
        interests: interests ?? r.interests,
      );
}

/// A message of the YEMAI chat (from `chat_messages` or this session).
class ChatEntry {
  const ChatEntry({required this.fromUser, required this.text, this.result, this.createdAt});
  final bool fromUser;
  final String text;

  /// The full reply for messages of this session (follow-ups, plan link…).
  final AgentResult? result;
  final DateTime? createdAt;
}
