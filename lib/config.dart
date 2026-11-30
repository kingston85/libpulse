/// App-wide settings. Fill in the Facebook values in
/// android/app/src/main/res/values/strings.xml (see README), not here.
class AppConfig {
  /// Graph API version used for every call.
  static const graphVersion = 'v27.0';
  static const graphBase = 'https://graph.facebook.com/$graphVersion';

  /// Permissions requested at Facebook Login.
  /// - pages_show_list: list the Pages you manage
  /// - pages_manage_posts: publish to those Pages (only after you approve)
  /// - pages_read_engagement: read reactions/comments on your Pages' posts
  ///
  /// Reading OTHER pages' public posts also needs the "Page Public Content
  /// Access" feature, which Meta grants only through App Review.
  static const facebookPermissions = <String>[
    'public_profile',
    'pages_show_list',
    'pages_manage_posts',
    'pages_read_engagement',
  ];

  /// Facebook only accepts scheduled posts between 10 minutes and 30 days ahead.
  static const minScheduleAhead = Duration(minutes: 10);
  static const maxScheduleAhead = Duration(days: 30);
}

/// Liberia's 15 counties, used for the county filter in Discover.
const liberiaCounties = <String>[
  'Bomi', 'Bong', 'Gbarpolu', 'Grand Bassa', 'Grand Cape Mount',
  'Grand Gedeh', 'Grand Kru', 'Lofa', 'Margibi', 'Maryland',
  'Montserrado', 'Nimba', 'River Cess', 'River Gee', 'Sinoe',
];

/// Simple keyword lists used to tag stories with a topic.
const topicKeywords = <String, List<String>>{
  'Politics': ['senate', 'senator', 'legislature', 'lawmaker', 'president', 'minister', 'election', 'party', 'government', 'house of representatives', 'budget'],
  'Sports': ['football', 'lone star', 'match', 'league', 'fifa', 'coach', 'goal', 'athlete', 'sports', 'tournament'],
  'Business': ['price', 'market', 'trade', 'business', 'economy', 'investment', 'bank', 'tax', 'rice', 'company'],
  'Weather': ['rain', 'flood', 'storm', 'weather', 'climate', 'erosion'],
  'Health': ['health', 'hospital', 'disease', 'outbreak', 'vaccine', 'malaria', 'clinic', 'doctor'],
  'Education': ['school', 'student', 'university', 'teacher', 'exam', 'waec', 'education'],
  'Environment': ['epa', 'environment', 'pollution', 'mining', 'forest', 'waste', 'beach'],
};
