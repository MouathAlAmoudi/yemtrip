-- YEMTRIP seed: all app content (the app reads these tables via supabase_flutter)
-- + extra real places. Image paths are the bundled HD assets (see CREDITS.md).
-- Added places have Wikimedia Commons photos (CREDITS.md) and coordinates
-- from OpenStreetMap / Wikidata. Still approximate (approx_location = true):
-- hotel_view, hotel_royal, event_comedy (not found in OSM / Wikidata).
-- Safe to re-run: content tables are reset first.

truncate public.events, public.hotels, public.landmarks, public.cities;

-- ---------- Cities ----------
insert into public.cities (id, name_ar, name_en, image, lat, lng, sort_order) values
  ('mukalla',        'المكلا',        'Mukalla',          'assets/images/city_mukalla.jpg',  14.53333, 49.13333, 1),
  ('aden',           'عدن',           'Aden',             'assets/images/city_aden.jpg',     12.8,     45.03333, 2),
  ('sanaa',          'صنعاء',         'Sana''a',          'assets/images/city_sanaa.jpg',    15.34833, 44.20639, 3),
  ('hawf',           'حوف',           'Hawf',             'assets/images/city_hawf.jpg',     16.58333, 52.83333, 4),
  ('socotra',        'سقطرى',         'Socotra',          'assets/images/socotra_lagoon.jpg',12.65,    54.01667, 5),
  ('seiyun',         'سيئون',         'Seiyun',           'assets/images/seiyun_palace.jpg', 15.94408, 48.79258, 6),
  -- added
  ('wadi_hadramawt', 'وادي حضرموت',   'Wadi Hadramawt',   'assets/images/city_wadi_hadramawt.jpg', 15.9431,  48.7879,  7),
  ('taiz',           'تعز',           'Taiz',             'assets/images/city_taiz.jpg', 13.5795,  44.0209,  8),
  ('doan',           'دوعن',          'Do''an',           'assets/images/city_doan.jpg',     15.21595, 48.38646, 9);

-- ---------- Landmarks ----------
insert into public.landmarks
  (id, name_ar, name_en, city_id, area_ar, area_en, category, category_ar, category_en,
   images, large_image, lat, lng, approx_location, is_featured, rating, reviews_count, price_yer, interests,
   description_ar, description_en) values
('ghuwaizi', 'حصن الغويزي', 'Al-Ghuwaizi Fort', 'mukalla', 'الغويزي', 'Al-Ghuwaizi', 'history', 'تاريخي', 'Historic',
 '{assets/images/ghuwaizi.jpg,assets/images/khor_mukalla.jpg,assets/images/sikkat_yaqoub.jpg,assets/images/city_mukalla.jpg}', null,
 14.55838, 49.13646, false, true, 4.9, 104, 0, '{history}',
 'حصن تاريخي يعود إلى القرن التاسع عشر، يقف شامخًا فوق صخرة عند المدخل الشمالي لمدينة المكلا، وكان برج مراقبة يحرس المدينة. اليوم يُعد من أشهر رموز المكلا وأجمل أماكن التصوير فيها.',
 'A 19th-century fort perched on a rock at the northern entrance of Mukalla, once a watchtower guarding the city. Today it is one of the most iconic symbols of Mukalla and a favorite photo spot.'),

('khor_mukalla', 'خور المكلا', 'Khor Al-Mukalla', 'mukalla', 'باجعمان', 'Bajaman', 'nature', 'طبيعة', 'Nature',
 '{assets/images/khor_mukalla.jpg,assets/images/city_mukalla.jpg,assets/images/event_boat.jpg}', null,
 14.53671, 49.1273, false, true, 4.8, 87, 0, '{nature,beach,food}',
 'ممشى مائي جميل يخترق قلب المدينة، تحيط به المقاهي والمطاعم، ويعد المكان المفضل للعائلات في المساء.',
 'A beautiful waterfront promenade running through the heart of the city, lined with cafés and restaurants — the favorite evening spot for families.'),

('bqshan', 'قصر بقشان', 'Bugshan Palace', 'doan', 'خيلة بقشان', 'Khaila Bugshan', 'history', 'تاريخي', 'Historic',
 '{assets/images/bqshan.jpg,assets/images/city_doan.jpg}', null,
 15.21595, 48.38646, false, false, 4.8, 61, 4000, '{history,culture}',
 'قصر طيني ملون بديع في وادي دوعن، يجمع بين العمارة الحضرمية التقليدية والألوان الزاهية.',
 'A stunning colorful mud-brick palace in Wadi Do''an, blending traditional Hadrami architecture with vivid colors.'),

('sikkat_yaqoub', 'سكة يعقوب', 'Sikkat Yaqoub', 'mukalla', 'الأحياء القديمة', 'Old quarters', 'history', 'تاريخي', 'Historic',
 '{assets/images/sikkat_yaqoub.jpg,assets/images/ghuwaizi.jpg}', null,
 14.52812, 49.13774, false, false, 4.7, 45, 0, '{history,shopping}',
 'من أقدم أحياء المكلا، بأزقتها الضيقة وبيوتها البيضاء وأسواقها الشعبية التي تحكي تاريخ المدينة.',
 'One of Mukalla''s oldest quarters, with narrow alleys, white houses and folk markets that tell the city''s story.'),

('socotra', 'جزيرة سقطرى', 'Socotra Island', 'socotra', 'اليمن', 'Yemen', 'nature', 'طبيعة', 'Nature',
 '{assets/images/socotra_lagoon.jpg,assets/images/socotra_beach.jpg,assets/images/socotra_tree.jpg,assets/images/socotra_hero.jpg,assets/images/onboarding3.jpg}',
 'assets/images/socotra_hero.jpg',
 12.51, 53.92, false, true, 5.0, 99, 0, '{nature,beach}',
 E'تُعد جزيرة سقطرى واحدة من أكثر الوجهات تميزاً في اليمن، إذ تشتهر بتنوعها البيولوجي النادر ومياهها الصافية وجمالها الطبيعي البكر؛ فهي تتيح للزوار تجربة استثنائية لا تُنسى وسط أحضان الطبيعة.\n\nتوفر زيارة سقطرى ملاذاً هادئاً في كنف الطبيعة البكر، حيث يمكن للمسافرين استكشاف الثقافة المحلية والاستمتاع بالمغامرات في الهواء الطلق، مما يجعلها وجهة مثالية للباحثين عن تجربة سفر أصيلة.',
 E'Socotra Island is one of Yemen''s most remarkable destinations, famous for its rare biodiversity, crystal-clear waters and untouched natural beauty — an unforgettable experience in the heart of nature.\n\nA visit to Socotra offers a peaceful retreat in pristine nature, where travelers can explore local culture and enjoy outdoor adventures, making it ideal for anyone seeking an authentic journey.'),

('detwah', 'بحيرة ديطوح', 'Detwah Lagoon', 'socotra', 'قلنسية', 'Qalansiyah', 'nature', 'طبيعة', 'Nature',
 '{assets/images/socotra_lagoon.jpg,assets/images/socotra_beach.jpg}', null,
 12.70377, 53.50299, false, false, 4.9, 58, 0, '{nature,beach}',
 'بحيرة ساحلية ساحرة برمالها البيضاء ومياهها الفيروزية، من أجمل مناظر سقطرى.',
 'A magical coastal lagoon with white sand and turquoise water — one of the most beautiful views in Socotra.'),

('shuab', 'شاطئ شوعب', 'Shu''ab Beach', 'socotra', 'غرب الجزيرة', 'West of the island', 'nature', 'طبيعة', 'Nature',
 '{assets/images/socotra_beach.jpg,assets/images/socotra_lagoon.jpg}', null,
 12.54885, 53.38331, false, false, 4.9, 40, 0, '{beach,nature}',
 'شاطئ معزول لا يُصل إليه إلا بالقارب، تحيط به المنحدرات وتزوره الدلافين.',
 'A secluded beach reachable only by boat, framed by cliffs and visited by dolphins.'),

('tawila', 'صهاريج الطويلة', 'Tawila Cisterns', 'aden', 'كريتر', 'Crater', 'history', 'تاريخي', 'Historic',
 '{assets/images/tawila.jpg,assets/images/city_aden.jpg}', null,
 12.7743, 45.029, false, true, 4.6, 73, 2000, '{history}',
 'صهاريج مياه تاريخية منحوتة في الصخر بمدينة كريتر، من أبرز معالم عدن.',
 'Historic rock-cut water cisterns in Crater, one of Aden''s most famous landmarks.'),

('old_sanaa', 'صنعاء القديمة', 'Old Sana''a', 'sanaa', 'باب اليمن', 'Bab Al-Yemen', 'history', 'تاريخي', 'Historic',
 '{assets/images/old_sanaa.jpg,assets/images/city_sanaa.jpg,assets/images/onboarding1.jpg}', null,
 15.3551, 44.2145, false, true, 4.9, 120, 0, '{history,shopping,culture}',
 'مدينة مأهولة منذ أكثر من 2500 عام، مدرجة في التراث العالمي، بمبانيها البرجية المزخرفة وأسواقها العريقة.',
 'A city inhabited for over 2,500 years and a World Heritage site, with decorated tower houses and ancient souqs.'),

('hawf_reserve', 'محمية حوف', 'Hawf Reserve', 'hawf', 'المهرة', 'Al-Mahra', 'nature', 'طبيعة', 'Nature',
 '{assets/images/city_hawf.jpg}', null,
 16.58333, 52.83333, false, false, 4.8, 27, 0, '{nature}',
 'غابات ضبابية خضراء على ساحل المهرة، تتحول في موسم الخريف إلى لوحة طبيعية نادرة في الجزيرة العربية.',
 'Misty green forests on the Mahra coast that turn into a rare natural painting in the Arabian Peninsula during the monsoon season.'),

-- ===== added: real places (photos: CREDITS.md, coords: OSM / Wikidata) =====
('mukalla_corniche', 'كورنيش المكلا', 'Mukalla Corniche', 'mukalla', 'كورنيش المحضار', 'Al-Muhdhar Corniche', 'nature', 'طبيعة', 'Nature',
 '{assets/images/mukalla_corniche.jpg}', null, 14.51143, 49.16091, false, false, null, 0, 0, '{beach,food}',
 'واجهة بحرية تمتد على خليج المكلا، يقصدها الأهالي للمشي ومشاهدة الغروب مساءً.',
 'A seafront along the Mukalla bay where locals walk in the evening and watch the sunset.'),

('shibam', 'مدينة شبام التاريخية', 'Old Walled City of Shibam', 'wadi_hadramawt', 'شبام', 'Shibam', 'history', 'تاريخي', 'Historic',
 '{assets/images/shibam.jpg}', null, 15.9267, 48.6267, false, true, null, 0, null, '{history,culture}',
 'مدينة مسوّرة من القرن السادس عشر بأبراجها الطينية الشاهقة، تُلقب بـ«منهاتن الصحراء» ومدرجة في قائمة التراث العالمي لليونسكو.',
 'A 16th-century walled city of tall mud-brick tower houses, nicknamed "the Manhattan of the Desert" and listed as a UNESCO World Heritage site.'),

('seiyun_palace', 'قصر سيئون (قصر الكثيري)', 'Seiyun Palace (Al-Kathiri Palace)', 'seiyun', 'سيئون', 'Seiyun', 'history', 'تاريخي', 'Historic',
 '{assets/images/seiyun_palace.jpg}', null, 15.94579, 48.78471, false, false, null, 0, null, '{history,culture}',
 'قصر طيني أبيض ضخم في قلب سيئون، كان مقر السلطنة الكثيرية ويضم اليوم متحفًا ومكتبة.',
 'A huge white mud-brick palace in the heart of Seiyun, once the seat of the Kathiri Sultanate and now home to a museum and library.'),

('tarim_mihdhar', 'مسجد المحضار', 'Al-Muhdhar Mosque', 'wadi_hadramawt', 'تريم', 'Tarim', 'history', 'تاريخي', 'Historic',
 '{assets/images/tarim_mihdhar.jpg}', null, 16.05452, 48.99838, false, false, null, 0, 0, '{history,culture}',
 'مسجد في مدينة تريم العلمية، تشتهر مئذنته الطينية المربعة الشاهقة التي تُعد من أطول المآذن الطينية في العالم.',
 'A mosque in the scholarly city of Tarim, famous for its tall square mud-brick minaret, among the tallest mud minarets in the world.'),

('sira_fortress', 'قلعة صيرة', 'Sira Fortress', 'aden', 'كريتر', 'Crater', 'history', 'تاريخي', 'Historic',
 '{assets/images/sira_fortress.jpg}', null, 12.78004, 45.04982, false, false, null, 0, null, '{history}',
 'قلعة تاريخية على جزيرة صيرة الصخرية المطلة على كريتر، حرست ميناء عدن لقرون.',
 'A historic fortress on the rocky Sira island overlooking Crater, guarding Aden''s harbor for centuries.'),

('dar_al_hajar', 'دار الحجر', 'Dar al-Hajar (Rock Palace)', 'sanaa', 'وادي ظهر', 'Wadi Dhahr', 'history', 'تاريخي', 'Historic',
 '{assets/images/dar_al_hajar.jpg}', null, 15.44101, 44.12516, false, true, null, 0, null, '{history,nature}',
 'قصر من عدة طوابق مبني فوق صخرة شاهقة في وادي ظهر قرب صنعاء، من أشهر رموز العمارة اليمنية.',
 'A multi-storey palace built on top of a tall rock in Wadi Dhahr near Sana''a, one of the best-known symbols of Yemeni architecture.'),

('great_mosque_sanaa', 'الجامع الكبير بصنعاء', 'Great Mosque of Sana''a', 'sanaa', 'صنعاء القديمة', 'Old Sana''a', 'history', 'تاريخي', 'Historic',
 '{assets/images/great_mosque_sanaa.jpg}', null, 15.35304, 44.21493, false, false, null, 0, 0, '{history,culture}',
 'من أقدم المساجد في العالم الإسلامي، يعود بناؤه إلى القرن الأول الهجري داخل صنعاء القديمة.',
 'One of the oldest mosques in the Islamic world, dating back to the first Islamic century, inside Old Sana''a.'),

('dixam', 'هضبة ديكسم', 'Diksam Plateau', 'socotra', 'وسط الجزيرة', 'Central Socotra', 'nature', 'طبيعة', 'Nature',
 '{assets/images/dixam.jpg}', null, 12.47000, 54.01083, false, false, null, 0, 0, '{nature}',
 'هضبة مرتفعة تنتشر فيها أشجار دم الأخوين الشهيرة، وتطل على وادي درهور العميق.',
 'A high plateau dotted with the famous dragon''s blood trees, overlooking the deep Dirhur canyon.'),

('hoq_cave', 'كهف حوق', 'Hoq Cave', 'socotra', 'شرق الجزيرة', 'East of the island', 'nature', 'طبيعة', 'Nature',
 '{assets/images/hoq_cave.jpg}', null, 12.58647, 54.35425, false, false, null, 0, null, '{nature}',
 'كهف كلسي ضخم بتكوينات صخرية مذهلة، عُثر فيه على نقوش قديمة تركها بحارة عابرون.',
 'A huge limestone cave with striking rock formations, where ancient inscriptions left by passing sailors were found.'),

('cairo_castle', 'قلعة القاهرة', 'Cairo Castle', 'taiz', 'جبل صبر', 'Mount Sabir slopes', 'history', 'تاريخي', 'Historic',
 '{assets/images/cairo_castle.jpg}', null, 13.56662, 44.01302, false, true, null, 0, null, '{history}',
 'قلعة تاريخية على سفح جبل صبر تطل على مدينة تعز، تعود أصولها إلى العصور الإسلامية المبكرة.',
 'A historic castle on the slopes of Mount Sabir overlooking Taiz, with origins in the early Islamic era.'),

('ashrafiya', 'جامع الأشرفية', 'Al-Ashrafiya Mosque', 'taiz', 'تعز القديمة', 'Old Taiz', 'history', 'تاريخي', 'Historic',
 '{assets/images/ashrafiya.jpg}', null, 13.56931, 44.01102, false, false, null, 0, 0, '{history,culture}',
 'جامع ومدرسة من العصر الرسولي بقبابه المزخرفة ومئذنتيه، من أجمل معالم تعز.',
 'A Rasulid-era mosque and school with decorated domes and twin minarets, one of the finest landmarks of Taiz.');

-- ---------- Hotels ----------
insert into public.hotels
  (id, name_ar, name_en, city_id, area_ar, area_en, category, category_ar, category_en,
   images, lat, lng, approx_location, is_featured, rating, reviews_count, price_yer,
   description_ar, description_en) values
('hotel_nesto', 'فندق نستو', 'Nesto Hotel', 'mukalla', 'شارع الستين', '60th Street', 'hotel', 'فندق', 'Hotel',
 '{assets/images/hotel_nesto.jpg,assets/images/hotel_view.jpg}', 14.52126, 49.08868, false, true, 4.9, 104, 112500,
 'فندق حديث في قلب المكلا، قريب من الخور والأسواق، بغرف واسعة وإطلالات على المدينة.',
 'A modern hotel in the heart of Mukalla, close to the Khor and markets, with spacious rooms and city views.'),
('hotel_view', 'فندق ذا فيو', 'The View Hotel', 'mukalla', 'حي الشهيد خالد', 'Al-Shaheed Khaled', 'hotel', 'فندق', 'Hotel',
 '{assets/images/hotel_view.jpg}', 14.539, 49.123, true, false, 4.6, 52, 45000,
 'فندق بإطلالة بحرية وخدمة مميزة، مناسب للعائلات ورجال الأعمال.',
 'A sea-view hotel with great service, suitable for families and business travelers.'),
('hotel_ramada', 'منتجع وفندق رمادا المكلا', 'Ramada Mukalla Resort', 'mukalla', 'خلف', 'Khalf', 'resort', 'منتجع', 'Resort',
 '{assets/images/hotel_ramada.jpg}', 14.5419, 49.17129, false, true, 4.7, 88, 95000,
 'منتجع على البحر مع مسبح خارجي وإطلالات رائعة على خليج المكلا.',
 'A beachfront resort with an outdoor pool and wonderful views over the Mukalla bay.'),
('hotel_royal', 'فندق رويال المكلا', 'Royal Mukalla Hotel', 'mukalla', 'خور المكلا', 'Khor Al-Mukalla', 'hotel', 'فندق', 'Hotel',
 '{assets/images/hotel_royal.jpg}', 14.535, 49.129, true, false, 4.5, 32, 8000,
 'فندق أنيق بتصميم داخلي حضرمي، على بعد خطوات من الخور.',
 'An elegant hotel with Hadrami interior design, steps from the Khor.');

-- ---------- Events ----------
-- Dates in the app are labels only ("Aug 15", "Every Friday"); exact
-- event_date / start_time stay empty until real dates are known.
insert into public.events
  (id, name_ar, name_en, city_id, area_ar, area_en, category, category_ar, category_en,
   images, lat, lng, approx_location, is_featured, rating, reviews_count, price_yer, interests,
   date_label_ar, date_label_en, description_ar, description_en) values
('event_comedy', 'ستاند أب كوميدي', 'Stand-up Comedy', 'mukalla', 'المكلا', 'Mukalla', 'comedy', 'كوميدي', 'Comedy',
 '{assets/images/event_comedy.jpg,assets/images/event_museum.jpg}', 14.53333, 49.13333, true, true, 4.9, 104, 5000, '{culture}',
 '15 أغسطس', 'Aug 15',
 'أمسية كوميدية مع نخبة من الكوميديين الشباب في المكلا.',
 'An evening of comedy with Mukalla''s best young comedians.'),
('event_museum', 'متحف المكلا', 'Mukalla Museum', 'mukalla', 'المكلا', 'Mukalla', 'museum', 'متحف', 'Museum',
 '{assets/images/event_museum.jpg}', 14.5315, 49.12737, false, false, 4.8, 104, 3000, '{history,culture}',
 'يوميًا', 'Daily',
 'قصر السلطان القعيطي سابقًا، يضم مقتنيات تحكي تاريخ حضرموت.',
 'The former Qu''aiti Sultan palace, housing collections that tell the history of Hadramout.'),
('event_beach', 'موسم البلدة', 'Al-Balda Season', 'mukalla', 'المكلا', 'Mukalla', 'beach', 'شاطئ', 'Beach',
 '{assets/images/event_beach.jpg}', 14.51072, 49.16345, false, true, 4.8, 32, 0, '{beach,culture}',
 'يوليو', 'July',
 'موسم شعبي سنوي يرتبط بظهور نجم البلدة، حيث يسبح الناس في مياه البحر الباردة وتقام فعاليات تراثية.',
 'An annual folk season tied to the Balda star, when people swim in the cool sea and heritage events take place.'),
('event_boat', 'قارب البلدة', 'Balda Boat Trip', 'mukalla', 'المكلا', 'Mukalla', 'sea_trip', 'رحلة بحرية', 'Sea trip',
 '{assets/images/event_boat.jpg}', 14.52207, 49.14962, false, false, 4.7, 32, 15000, '{beach,nature}',
 'كل جمعة', 'Every Friday',
 'رحلة بحرية على طول ساحل المكلا لمشاهدة المدينة من البحر.',
 'A boat trip along the Mukalla coast to see the city from the sea.');
