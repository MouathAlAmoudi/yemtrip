import '../core/l10n/app_strings.dart';
import 'models.dart';

/// Sample reviews shown on every details page until the reviews table exists.
const sampleReviews = <Review>[
  Review(
    name: LText('فاطمة', 'Fatima'),
    avatar: 'assets/images/reviewer1.jpg',
    text: LText('مكان لا ينسى مع جمال طبيعي مذهل. يوصى به بشدة.',
        'An unforgettable place with stunning natural beauty. Highly recommended.'),
  ),
  Review(
    name: LText('محمد', 'Mohammed'),
    avatar: 'assets/images/reviewer2.jpg',
    text: LText('واحدة من أجمل الوجهات التي زرتها في اليمن.',
        "One of the most beautiful destinations I've visited in Yemen."),
  ),
];
