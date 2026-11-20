import 'package:material_ui/material_ui.dart';

import '../../data/app_state.dart';

/// Bilingual text used by placeholder data (Arabic first).
class LText {
  const LText(this.ar, this.en);
  final String ar;
  final String en;

  String of(BuildContext context) => AppScope.of(context).isArabic ? ar : en;
}

/// All UI strings. Keys map to [Arabic, English].
const Map<String, List<String>> _strings = {
  // Onboarding
  'onb1_title': ['لنستكشف\nاليمن', "Let's explore\nYemen"],
  'onb1_body': [
    'اكتشف المناظر الطبيعية الخلابة و الوجهات التي لا تُنسى في جميع أنحاء اليمن.',
    'Discover breathtaking landscapes and unforgettable destinations all across Yemen.'
  ],
  'onb2_title': ['لنزور المعالم\nالسياحية', "Let's visit the\nlandmarks"],
  'onb2_body': [
    'استكشف أشهر الأماكن في اليمن، من المدن القديمة إلى العجائب الطبيعية المذهلة.',
    "Explore Yemen's most famous places, from ancient cities to stunning natural wonders."
  ],
  'onb3_title': ['استعد لرحلتك\nالقادمة', 'Get ready for\nyour next trip'],
  'onb3_body': [
    'خطط لرحلتك، واحفظ أماكنك المفضلة، وابدأ مغامرتك في اليمن.',
    'Plan your trip, save your favorite places, and start your adventure in Yemen.'
  ],
  'next': ['التالي', 'Next'],
  'start': ['ابدأ الآن', 'Get started'],
  'skip': ['تخطي', 'Skip'],
  'lang_toggle': ['English', 'العربية'],

  // Auth
  'full_name': ['الاسم الكامل', 'Full name'],
  'email': ['بريد إلكتروني', 'Email'],
  'password': ['كلمة المرور', 'Password'],
  'remember_me': ['تذكرني', 'Remember me'],
  'forgot_password': ['نسيت كلمة المرور', 'Forgot password'],
  'login': ['تسجيل الدخول', 'Log in'],
  'signup': ['إنشاء حساب', 'Create account'],
  'have_account': ['لديك حساب؟', 'Have an account?'],
  'soon': ['قريبًا', 'Coming soon'],

  // Nav
  'nav_home': ['الرئيسية', 'Home'],
  'nav_landmarks': ['المعالم', 'Landmarks'],
  'nav_hotels': ['الفنادق', 'Hotels'],
  'nav_events': ['الفعاليات', 'Events'],
  'nav_account': ['حسابي', 'Account'],

  // Home
  'discover': ['اكتشف', 'Discover'],
  'welcome_to': ['مرحبًا بك في', 'Welcome to'],
  'all_destinations': ['جميع الوجهات', 'All destinations'],
  'choose_city': ['اختر مدينة', 'Choose a city'],
  'latest_plan': ['آخر خطة رحلة لك', 'Your latest trip plan'],
  'no_plan_title': ['لا توجد خطة بعد', 'No plan yet'],
  'no_plan_body': ['دع يمن AI يخطط رحلتك في دقيقة', 'Let YEMAI plan your trip in a minute'],
  'view_plan': ['عرض الخطة', 'View plan'],
  'plan_my_trip': ['خطط رحلتي', 'Plan my trip'],
  'featured_landmarks': ['معالم مميزة في', 'Featured landmarks in'],
  'featured_events': ['فعاليات مميزة في', 'Featured events in'],
  'featured_hotels': ['فنادق مميزة في', 'Featured hotels in'],
  'view_details': ['عرض التفاصيل', 'View details'],
  'see_all': ['عرض الكل', 'See all'],
  'days': ['أيام', 'days'],
  'day': ['يوم', 'day'],
  'day_n': ['اليوم', 'Day'],
  'places': ['أماكن', 'places'],

  // Lists
  'landmarks_title': ['المعالم السياحية', 'Landmarks'],
  'hotels_title': ['الفنادق', 'Hotels'],
  'events_title': ['الفعاليات', 'Events'],
  'f_city': ['المدينة', 'City'],
  'f_category': ['الفئة', 'Category'],
  'f_rating': ['التقييم', 'Rating'],
  'f_price': ['السعر', 'Price'],
  'f_type': ['النوع', 'Type'],
  'f_all': ['الكل', 'All'],
  'f_clear': ['مسح الفلاتر', 'Clear filters'],
  'rating_4': ['4 نجوم فأكثر', '4 stars & up'],
  'rating_45': ['4.5 نجوم فأكثر', '4.5 stars & up'],
  'price_low': ['أقل من 10,000', 'Under 10,000'],
  'price_mid': ['10,000 - 50,000', '10,000 - 50,000'],
  'price_high': ['أكثر من 50,000', 'Over 50,000'],
  'no_results': ['لا توجد نتائج', 'No results'],
  'currency': ['ر.ي', 'YER'],
  'free': ['مجاني', 'Free'],
  'per_night': ['/ ليلة', '/ night'],

  // Details
  'about_place': ['نبذة عن هذا المكان', 'About this place'],
  'gallery': ['معرض الصور', 'Gallery'],
  'location': ['الموقع', 'Location'],
  'reviews': ['مراجعة', 'reviews'],
  'today': ['اليوم', 'Today'],
  'add_to_plan': ['أضف إلى خطتي', 'Add to my plan'],
  'ask_yemai': ['اسأل يمن AI', 'Ask YEMAI'],
  'added_fav': ['أضيف إلى المفضلة', 'Added to favorites'],
  'removed_fav': ['أزيل من المفضلة', 'Removed from favorites'],

  // Chat
  'yemai': ['YEM AI', 'YEM AI'],
  'chat_hello': ['حياك الله، أنا يمن AI', "Welcome, I'm YEM AI"],
  'chat_intro': [
    'أساعدك على تخطيط رحلتك بخطى واثقة، والإجابة على استفساراتك حول اليمن ومعالمه، وكل ما يخص YemTrip',
    'I help you plan your trip with confidence and answer your questions about Yemen, its landmarks, and everything YemTrip.'
  ],
  'chat_hint': ['ابدأ المحادثة', 'Start the conversation'],
  'chat_typing': ['يمن AI يكتب...', 'YEM AI is typing...'],
  'chat_suggest1': ['خطط لي رحلة 3 أيام في المكلا', 'Plan me a 3-day trip in Mukalla'],
  'chat_suggest2': ['ما أفضل وقت لزيارة سقطرى؟', "What's the best time to visit Socotra?"],
  'chat_suggest3': ['أين أجد أكلات حضرمية؟', 'Where can I find Hadrami food?'],
  'new_chat': ['محادثة جديدة', 'New chat'],

  // Account
  'my_trips': ['رحلاتي', 'My Trips'],
  'favorites': ['المفضلة', 'Favorites'],
  'settings': ['الإعدادات', 'Settings'],
  'logout': ['خروج', 'Log out'],
  'language': ['اللغة', 'Language'],
  'appearance': ['المظهر', 'Appearance'],
  'theme_light': ['فاتح', 'Light'],
  'theme_dark': ['داكن', 'Dark'],
  'theme_system': ['حسب الجهاز', 'System'],
  'notifications': ['الإشعارات', 'Notifications'],
  'about_app': ['عن التطبيق', 'About the app'],
  'version': ['الإصدار', 'Version'],
  'no_favorites': ['لم تضف أي مكان إلى المفضلة بعد', "You haven't added any favorites yet"],

  // Plan trip
  'plan_title': ['خطط رحلتي', 'Plan my trip'],
  'plan_subtitle': [
    'أخبرنا بما تحب وسيجهز لك يمن AI خطة رحلة يومًا بيوم',
    'Tell us what you like and YEMAI will prepare a day-by-day plan'
  ],
  'plan_city': ['إلى أين؟', 'Where to?'],
  'plan_days': ['عدد الأيام', 'Number of days'],
  'plan_interests': ['اهتماماتك', 'Your interests'],
  'plan_generate': ['أنشئ خطتي', 'Generate my plan'],
  'plan_generating': ['يمن AI يجهز خطتك...', 'YEMAI is preparing your plan...'],
  'plan_pick_interest': ['اختر اهتمامًا واحدًا على الأقل', 'Pick at least one interest'],
  'plan_saved': ['تم حفظ الخطة في رحلاتي', 'Plan saved to My Trips'],
  'trip_to': ['رحلة إلى', 'Trip to'],
  'no_trips': ['لا توجد رحلات محفوظة بعد', 'No saved trips yet'],
  'no_trips_body': ['أنشئ أول خطة رحلة مع يمن AI', 'Create your first trip plan with YEMAI'],
  'created': ['أنشئت', 'Created'],
  'delete': ['حذف', 'Delete'],
  'free_time': ['وقت حر لاستكشاف المدينة', 'Free time to explore the city'],
  'morning': ['صباحًا', 'Morning'],
  'afternoon': ['ظهرًا', 'Afternoon'],
  'evening': ['مساءً', 'Evening'],
  'ask_yemai_plan': ['اسأل يمن AI عن هذه الخطة', 'Ask YEMAI about this plan'],

  // Interests
  'i_history': ['تاريخ', 'History'],
  'i_nature': ['طبيعة', 'Nature'],
  'i_beach': ['شواطئ', 'Beaches'],
  'i_culture': ['ثقافة وفعاليات', 'Culture & events'],
  'i_food': ['مطاعم وأكل', 'Food'],
  'i_shopping': ['أسواق', 'Markets'],

  // Search / map
  'search_hint': ['ابحث عن معلم، فندق أو فعالية', 'Search landmarks, hotels or events'],
  'map': ['الخريطة', 'Map'],
  'map_fit_all': ['عرض كل الأماكن', 'Show all places'],
  'open_google_maps': ['افتح في خرائط Google', 'Open in Google Maps'],
  'maps_open_failed': ['تعذّر فتح خرائط Google', "Couldn't open Google Maps"],
  'loc_my': ['موقعي', 'My location'],
  'loc_here': ['أنت هنا 📍', 'You are here 📍'],
  'loc_title': ['لم نتمكن من تحديد موقعك', "We couldn't find your location"],
  'loc_denied': [
    'لا بأس! لم تسمح لنا بالوصول إلى موقعك، لذلك لن نعرض مكانك على الخريطة. يمكنك الاستمرار في تصفح الأماكن بشكل طبيعي، أو المحاولة مرة أخرى متى شئت.',
    "No problem! You didn't allow location access, so we won't show where you are. You can keep exploring places, or try again anytime."
  ],
  'loc_denied_forever': [
    'إذن الموقع مرفوض حاليًا. إذا رغبت في رؤية موقعك على الخريطة، فعّل إذن الموقع لتطبيق يمن تريب من إعدادات الجهاز أو المتصفح.',
    'Location permission is turned off. To see yourself on the map, enable location for YemTrip in your device or browser settings.'
  ],
  'loc_service_off': [
    'خدمة الموقع (GPS) مغلقة في جهازك. شغّلها ثم حاول مرة أخرى.',
    'Location services (GPS) are off on your device. Turn them on and try again.'
  ],
  'loc_unavailable': [
    'تعذّر الحصول على موقعك الآن. تأكد من الاتصال وحاول مرة أخرى بعد قليل.',
    "We couldn't get your location right now. Check your connection and try again shortly."
  ],
  'loc_retry': ['حاول مرة أخرى', 'Try again'],
  'loc_ok': ['حسنًا', 'OK'],
  // Auth + data (Supabase)
  'err_fill_fields': ['يرجى تعبئة جميع الحقول', 'Please fill in all fields'],
  'err_invalid_email': ['البريد الإلكتروني غير صحيح', 'The email address is not valid'],
  'err_short_password': ['كلمة المرور يجب أن تكون 6 أحرف على الأقل', 'Password must be at least 6 characters'],
  'err_weak_password': ['كلمة المرور ضعيفة، جرّب كلمة أقوى', 'The password is too weak, try a stronger one'],
  'err_invalid_login': ['البريد أو كلمة المرور غير صحيحة', 'Wrong email or password'],
  'err_email_not_confirmed': [
    'لم يتم تأكيد بريدك بعد. افتح رسالة التأكيد في بريدك ثم سجّل الدخول.',
    'Your email is not confirmed yet. Open the confirmation email, then log in.'
  ],
  'err_email_taken': ['هذا البريد مسجّل مسبقًا، سجّل الدخول بدلًا من ذلك', 'This email is already registered, please log in'],
  'err_rate_limit': ['محاولات كثيرة، انتظر قليلًا ثم حاول مجددًا', 'Too many attempts, please wait a moment and try again'],
  'err_signup_disabled': ['التسجيل الجديد متوقف حاليًا', 'New sign-ups are currently disabled'],
  'err_network': ['تعذّر الاتصال بالخادم، تحقق من الإنترنت', "Couldn't reach the server, check your internet"],
  'err_generic': ['حدث خطأ غير متوقع، حاول مجددًا', 'Something went wrong, please try again'],
  'check_email_confirm': [
    'تم إنشاء حسابك! أرسلنا رسالة تأكيد إلى بريدك، أكّدها ثم سجّل الدخول.',
    'Account created! We sent a confirmation email — confirm it, then log in.'
  ],
  'fav_failed': ['تعذّر حفظ المفضلة، حاول مجددًا', "Couldn't update favorites, please try again"],
  'loading_content': ['جارٍ تحميل الأماكن...', 'Loading places...'],
  'content_failed': ['تعذّر تحميل البيانات. تحقق من الإنترنت ثم أعد المحاولة.', "Couldn't load the data. Check your internet and try again."],
  'retry': ['إعادة المحاولة', 'Try again'],
  'new_place': ['جديد', 'New'],
  'place_not_found': ['هذا المكان غير موجود', 'This place was not found'],
  // YEMAI agents (chat, plan, timeline)
  'chat_thinking': ['YEMAI يفكر...', 'YEMAI is thinking...'],
  'chat_history_failed': ['تعذّر تحميل المحادثات السابقة', "Couldn't load earlier messages"],
  'view_full_plan': ['عرض الخطة كاملة', 'Open the full plan'],
  'ask_place_q': ['أخبرني عن {place}: تاريخه، وماذا أفعل هناك، وأفضل وقت لزيارته', 'Tell me about {place}: its history, what to do there and the best time to visit'],
  'ai_err_network': ['لا يوجد اتصال بالإنترنت. تحقق من الشبكة ثم أعد المحاولة.', 'No internet connection. Check your network and try again.'],
  'ai_err_busy': ['يمن AI مشغول الآن بسبب كثرة الطلبات. انتظر قليلًا ثم أعد المحاولة.', 'YEMAI is busy right now. Please wait a moment and try again.'],
  'ai_err_timeout': ['استغرق الرد وقتًا أطول من المعتاد. أعد المحاولة.', 'The reply took too long. Please try again.'],
  'ai_err_auth': ['انتهت جلستك. سجّل الدخول من جديد ثم أعد المحاولة.', 'Your session has expired. Log in again and try again.'],
  'ai_err_limit': ['وصلت إلى الحد الأقصى لطلبات يمن AI (20 طلبًا في الساعة). انتظر قليلًا ثم أعد المحاولة.', 'You reached the YEMAI limit (20 requests per hour). Please wait a while and try again.'],
  'ai_err_server': ['حدث خطأ أثناء تجهيز الرد. أعد المحاولة.', 'Something went wrong while preparing the reply. Please try again.'],
  'st_route': ['نفهم طلبك...', 'Understanding your request...'],
  'st_discovery': ['نبحث عن الأماكن...', 'Finding places...'],
  'st_expert': ['نجهز التفاصيل...', 'Preparing the details...'],
  'st_planner': ['نخطط الأيام...', 'Planning the days...'],
  'st_prep': ['نراجع الطقس والخطة...', 'Checking the weather and the plan...'],
  'st_compose': ['نكتب الخطة النهائية...', 'Writing the final plan...'],
  'plan_progress_title': ['يمن AI يجهز خطتك', 'YEMAI is preparing your plan'],
  'plan_progress_note': ['يعمل خمسة وكلاء معًا، وقد يستغرق ذلك نصف دقيقة تقريبًا.', 'Five agents work together; this can take about half a minute.'],
  'plan_start_date': ['تاريخ البداية', 'Start date'],
  'plan_picked': ['مكان تريد زيارته', 'A place you want to visit'],
  'plan_failed_title': ['لم نتمكن من تجهيز الخطة', "We couldn't prepare the plan"],
  'plan_summary': ['ملخص الخطة', 'Plan summary'],
  'plan_revised': ['راجع الوكلاء الخطة وحسّنوها', 'The agents reviewed and improved this plan'],
  'plan_revised_short': ['خطة محسّنة', 'Improved plan'],
  'plan_not_saved': ['لم تُحفظ الخطة في حسابك، لكنها متاحة الآن.', "The plan wasn't saved to your account, but you can see it now."],
  'night_in': ['المبيت في', 'Night in'],
  'drive_min': ['دقيقة بالسيارة', 'min drive'],
  'km': ['كم', 'km'],
  'from_last_night': ['من مكان المبيت', 'from last night'],
  'open_maps': ['خرائط Google', 'Google Maps'],
  'removed_title': ['أماكن لم تدخل الخطة', 'Places left out'],
  'weather': ['الطقس', 'Weather'],
  'w_forecast': ['توقعات', 'Forecast'],
  'w_last_year': ['طقس معتاد (العام الماضي)', 'Typical (last year)'],
  'w_none': ['تقدير موسمي', 'Seasonal estimate'],
  'w_rain': ['مطر', 'rain'],
  'w_hot': ['حار جدًا', 'Very hot'],
  'w_rainy': ['ممطر', 'Rainy'],
  'tips_clothing': ['ماذا تلبس', 'What to wear'],
  'tips_items': ['ماذا تحضر معك', 'What to bring'],
  'tips_safety': ['السلامة', 'Safety'],
  'tips_places': ['نصائح حسب المكان', 'Tips by place'],
  'pt_coast': ['الساحل', 'Coast'],
  'pt_mountains': ['الجبال', 'Mountains'],
  'pt_desert': ['الصحراء', 'Desert'],
  'pt_old_city': ['المدن القديمة', 'Old cities'],
  'agents_how': ['كيف اشتغل الوكلاء', 'How the agents worked'],
  'agents_steps': ['{n} خطوات', '{n} steps'],
  'agents_rounds': ['{n} جولة مراجعة', '{n} revision round(s)'],
  'agents_no_rounds': ['بدون تعديل', 'No revision'],
  'agents_total': ['الوقت الكلي', 'Total time'],
  'agents_no_trace': ['لا يوجد سجل لهذه الخطة', 'No trace for this plan'],
  'sec': ['ث', 's'],
  'a_orchestrator': ['المنسّق', 'Orchestrator'],
  'a_discovery': ['مكتشف الوجهات', 'Destination Discovery'],
  'a_expert': ['خبير الوجهات', 'Destination Expert'],
  'a_planner': ['مخطِّط الرحلة', 'Trip Planner'],
  'a_order_check': ['فحص الترتيب', 'Order check'],
  'a_prep': ['التحضير للزيارة', 'Visit Preparation'],
  'badge_code': ['كود', 'Code'],
  'badge_round': ['جولة {n}', 'Round {n}'],
  'revision_round': ['جولة مراجعة {n}', 'Revision round {n}'],
  'revision_found': ['المشاكل التي وُجدت', 'Problems found'],
  'revision_sent': ['أُرسلت الملاحظات إلى مخطِّط الرحلة ليعدّل الخطة', 'Feedback sent back to the Trip Planner'],
  'revision_changed': ['ما الذي تغيّر', 'What changed'],
  'day_short': ['يوم {n}', 'Day {n}'],
  'd_route': ['فهم الطلب: {intent}', 'Understood the request: {intent}'],
  'd_route_form': ['قرأ نموذج «خطط رحلتي» مباشرة', 'Read the "Plan my trip" form directly'],
  'd_compose': ['جمع نتائج الوكلاء وكتب ردًا واحدًا واضحًا', "Combined the agents' results into one clear answer"],
  'd_discovery': ['اختار {n} أماكن تناسب الطلب', 'Picked {n} places that match the request'],
  'd_expert': ['جهّز التاريخ والأنشطة وأفضل وقت للزيارة', 'Prepared history, activities and the best time to visit'],
  'd_expert_answer': ['أجاب عن سؤالك', 'Answered your question'],
  'd_planner': ['وزّع الأماكن على {n} أيام (صباح / ظهر / مساء)', 'Spread the places over {n} days (morning / afternoon / evening)'],
  'd_planner_rev': ['عدّل الخطة حسب ملاحظات المراجعة', 'Revised the plan using the review feedback'],
  'd_order_ok': ['الترتيب الجغرافي للأيام سليم', 'The order of places makes sense on the map'],
  'd_order_bad': ['وجد {n} مشكلة في ترتيب الأماكن', 'Found {n} problem(s) in the order of places'],
  'd_prep_ok': ['جلب الطقس الحقيقي وراجع الخطة: لا توجد مشكلة', 'Got the real weather and reviewed the plan: no problem'],
  'd_prep_bad': ['جلب الطقس وراجع الخطة: وجد مشكلة وطلب تعديلها', 'Got the weather, reviewed the plan and asked for a change'],
  'd_prep_visit': ['جلب طقس الأيام القادمة وجهّز نصائح الملابس والسلامة', 'Got the weather for the coming days and prepared clothing and safety tips'],
  'intent_trip': ['خطة رحلة', 'trip plan'],
  'intent_discover': ['اقتراح أماكن', 'place suggestions'],
  'intent_place_info': ['سؤال عن مكان', 'question about a place'],
  'intent_prepare': ['تحضير للزيارة', 'visit preparation'],
  'intent_general': ['سؤال عام', 'general question'],
  'intent_off_topic': ['خارج موضوع السفر', 'off topic'],
  'intent_smalltalk': ['تحية أو شكر', 'greeting'],
  'd_smalltalk': ['ردّ على التحية مباشرة دون تشغيل باقي الوكلاء', 'Answered the greeting directly, without the other agents'],
  'd_time_limit': ['اقترب وقت الرد من حده: اعتمد أفضل خطة تمت مراجعتها دون جولة إضافية', 'Close to the time limit: kept the best reviewed plan without another round'],
  'delete_trip_q': ['حذف هذه الخطة؟', 'Delete this plan?'],
  'delete_trip_body': ['ستُحذف الخطة من رحلاتي نهائيًا.', 'The plan will be removed from My Trips for good.'],
  'cancel': ['إلغاء', 'Cancel'],
  'trip_deleted': ['تم حذف الخطة', 'Plan deleted'],
  'delete_failed': ['تعذّر حذف الخطة، حاول مجددًا', "Couldn't delete the plan, please try again"],
  'trips_failed': ['تعذّر تحميل رحلاتك. تحقق من الإنترنت.', "Couldn't load your trips. Check your internet."],
  'trip_not_found': ['هذه الخطة غير موجودة', 'This plan was not found'],
};

extension TrX on BuildContext {
  String tr(String key) {
    final v = _strings[key];
    if (v == null) return key;
    return AppScope.of(this).isArabic ? v[0] : v[1];
  }

  /// [tr] with `{name}` placeholders, e.g. trf('d_planner', {'n': 3}).
  String trf(String key, Map<String, Object> args) {
    var t = tr(key);
    args.forEach((k, v) => t = t.replaceAll('{$k}', '$v'));
    return t;
  }
}

final _arabicLetter = RegExp(r'[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]');
final _latinLetter = RegExp(r'[A-Za-z]');

/// Direction of free text written by the agents or the user (it can be Arabic
/// while the app is in English, and the other way round), so punctuation and
/// bullets sit on the right side. Mostly-Arabic letters → RTL.
TextDirection textDirectionFor(String text) {
  final ar = _arabicLetter.allMatches(text).length;
  final en = _latinLetter.allMatches(text).length;
  return ar >= en && ar > 0 ? TextDirection.rtl : TextDirection.ltr;
}
