/// A small agents reply (same shape as supabase/functions/agents) with a plan,
/// weather, tips, one revision round and the full trace.
Map<String, dynamic> fixtureAgentsReply({String? tripId = 'trip-1'}) => {
      'ok': true,
      'lang': 'ar',
      'intent': 'trip',
      'answer': 'إليك خطة يومين في المكلا:\n\nاليوم الأول: تاريخ المكلا\n'
          '• الصباح: حصن الغويزي — صعود الحصن والتقاط الصور.\n'
          '• المساء: خور المكلا — المشي على الممشى.\n\nالطقس:\n• مشمس ودافئ.',
      'follow_ups': ['ما أفضل الأكلات في المكلا؟', 'ماذا ألبس؟'],
      'interests': ['history', 'beach'],
      'city_ids': ['mukalla'],
      'place_ids': ['ghuwaizi', 'khor_mukalla', 'sikkat_yaqoub'],
      'places': [
        {'id': 'ghuwaizi', 'type': 'landmark', 'name': 'حصن الغويزي', 'city': 'المكلا', 'reason': 'حصن تاريخي'},
        {'id': 'khor_mukalla', 'type': 'landmark', 'name': 'خور المكلا', 'city': 'المكلا', 'reason': 'ممشى جميل'},
      ],
      'plan': {
        'summary': 'يومان بين تاريخ المكلا وبحرها.',
        'changes': 'نقلنا زيارة الحصن إلى الصباح لتجنب الحر.',
        'removed': [
          {'place_id': 'event_boat', 'place_name': 'رحلة القارب', 'reason': 'لا يوجد وقت فارغ في الخطة لزيارته.'},
        ],
        'days': [
          {
            'day': 1,
            'date': '2026-11-21',
            'title': 'تاريخ المكلا',
            'reason': 'الأماكن قريبة من بعضها.',
            'overnight_city_id': 'mukalla',
            'overnight_city_name': 'المكلا',
            'morning': {'place_id': 'ghuwaizi', 'place_name': 'حصن الغويزي', 'activity': 'صعود الحصن', 'lat': 14.55, 'lng': 49.13},
            'afternoon': {'place_id': 'sikkat_yaqoub', 'place_name': 'سكة يعقوب', 'activity': 'التجول في الحي', 'lat': 14.54, 'lng': 49.12, 'distance_km': 2.1, 'travel_minutes': 4},
            'evening': {'place_id': 'khor_mukalla', 'place_name': 'خور المكلا', 'activity': 'المشي على الممشى', 'lat': 14.53, 'lng': 49.13, 'distance_km': 1.5, 'travel_minutes': 3},
          },
          {
            'day': 2,
            'date': '2026-11-22',
            'title': 'يوم حر',
            'reason': 'راحة.',
            'overnight_city_id': 'mukalla',
            'overnight_city_name': 'المكلا',
            'morning': {'place_id': null, 'place_name': null, 'activity': 'إفطار في السوق'},
            'afternoon': {'place_id': null, 'activity': 'السفر إلى سيئون', 'move_to_city_id': 'seiyun', 'move_to_city_name': 'سيئون', 'distance_km': 300, 'travel_minutes': 300},
            'evening': {'place_id': null, 'activity': 'راحة'},
          },
        ],
      },
      'prep': {
        'weather': [
          {'day': 1, 'date': '2026-11-21', 'source': 'forecast', 'summary': 'مشمس', 'temp_max': 32.4, 'temp_min': 24.0, 'rain_chance': 0, 'weather_code': 0},
          {'day': 2, 'date': '2026-11-22', 'source': 'last_year', 'summary': 'غائم جزئيًا', 'temp_max': 30, 'temp_min': 23, 'weather_code': 2, 'rainy': true},
        ],
        'clothing': ['ملابس قطنية خفيفة ومحتشمة'],
        'items': ['ماء', 'واقي الشمس'],
        'safety': ['اشرب الماء باستمرار'],
        'place_tips': [
          {'type': 'coast', 'tip': 'تجنب الشمس وقت الظهر'},
          {'type': 'old_city', 'tip': 'استأذن قبل التصوير'},
        ],
      },
      'revisions': [
        {
          'round': 1,
          'feedback': 'Move the fort to the morning.',
          'problems': [
            {'day': 1, 'issue': 'زيارة الحصن وقت الظهر في يوم حار', 'source': 'prep'},
            {'day': 2, 'issue': 'المبيت بعيد عن نهاية اليوم', 'source': 'order_check'},
          ],
        },
      ],
      'dates': ['2026-11-21', '2026-11-22'],
      'saved': {'user': true, 'trip_id': tripId, 'chat': true},
      'trace': [
        {'agent': 'orchestrator', 'input': '{"task":"route"}', 'output': '', 'startedAt': '2026-11-20T10:00:00.000Z', 'durationMs': 800, 'round': 0, 'details': {'task': 'route', 'intent': 'trip', 'by': 'gemini'}},
        {'agent': 'discovery', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:00.800Z', 'durationMs': 1500, 'round': 0, 'details': {'places': ['حصن الغويزي', 'خور المكلا', 'سكة يعقوب']}},
        {'agent': 'expert', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:02.300Z', 'durationMs': 3900, 'round': 0, 'details': {'places': ['حصن الغويزي'], 'answered': false}},
        {'agent': 'planner', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:06.200Z', 'durationMs': 2600, 'round': 0, 'details': {'days': [{'day': 1, 'title': 'تاريخ المكلا', 'places': ['حصن الغويزي']}], 'changes': '', 'removed': []}},
        {'agent': 'order_check', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:08.800Z', 'durationMs': 0, 'round': 0, 'details': {'problems': [{'day': 2, 'issue': 'المبيت بعيد عن نهاية اليوم'}]}},
        {'agent': 'prep', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:08.800Z', 'durationMs': 2100, 'round': 0, 'details': {'needs_revision': true, 'problems': [{'day': 1, 'issue': 'زيارة الحصن وقت الظهر في يوم حار'}], 'weather': [{'day': 1, 'temp_max': 32.4, 'very_hot': false}]}},
        {'agent': 'planner', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:10.900Z', 'durationMs': 2400, 'round': 1, 'details': {'days': [{'day': 1, 'title': 'تاريخ المكلا', 'places': ['حصن الغويزي', 'خور المكلا']}], 'changes': 'نقلنا زيارة الحصن إلى الصباح لتجنب الحر.', 'removed': []}},
        {'agent': 'order_check', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:13.300Z', 'durationMs': 0, 'round': 1, 'details': {'problems': []}},
        {'agent': 'prep', 'input': '', 'output': '', 'startedAt': '2026-11-20T10:00:13.300Z', 'durationMs': 1900, 'round': 1, 'details': {'needs_revision': false, 'problems': [], 'weather': []}},
        {'agent': 'orchestrator', 'input': '{"task":"compose"}', 'output': '', 'startedAt': '2026-11-20T10:00:15.200Z', 'durationMs': 1700, 'round': 0, 'details': {'task': 'compose'}},
      ],
    };

/// The same plan as a `trips` row (request + plan_json + agent_trace_json).
Map<String, dynamic> fixtureTripRow(String id) {
  final r = fixtureAgentsReply(tripId: id);
  return {
    'id': id,
    'created_at': '2026-11-20T10:00:20Z',
    'request': {
      'message': 'خطة يومين في المكلا',
      'lang': 'ar',
      'form': {'city': 'mukalla', 'days': 2, 'interests': ['history']},
      'intent': 'trip',
      'city_ids': r['city_ids'],
      'interests': r['interests'],
      'dates': r['dates'],
    },
    'plan_json': {
      'answer': r['answer'],
      'plan': r['plan'],
      'prep': r['prep'],
      'places': r['places'],
      'place_ids': r['place_ids'],
      'revisions': r['revisions'],
    },
    'agent_trace_json': r['trace'],
  };
}
