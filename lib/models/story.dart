/// One news item, from an RSS feed or a public Facebook Page post.
class Story {
  final String id;
  final String title;
  final String summary;
  /// Full article text (paragraphs separated by blank lines). Empty until known.
  String content;
  final String link;
  final String sourceName;
  final String sourceKind; // 'rss' or 'facebook'
  final DateTime published;
  final String? imageUrl;
  final int reactions;
  final int comments;
  final int shares;

  // Filled in by FeedService after fetching.
  double score;
  int crossMentions;
  String topic;
  List<String> counties;

  Story({
    required this.id,
    required this.title,
    required this.summary,
    this.content = '',
    required this.link,
    required this.sourceName,
    required this.sourceKind,
    required this.published,
    this.imageUrl,
    this.reactions = 0,
    this.comments = 0,
    this.shares = 0,
    this.score = 0,
    this.crossMentions = 0,
    this.topic = 'General',
    this.counties = const [],
  });

  int get engagement => reactions + comments + shares;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'content': content,
        'link': link,
        'sourceName': sourceName,
        'sourceKind': sourceKind,
        'published': published.toIso8601String(),
        'imageUrl': imageUrl,
        'reactions': reactions,
        'comments': comments,
        'shares': shares,
        'score': score,
        'crossMentions': crossMentions,
        'topic': topic,
        'counties': counties,
      };

  factory Story.fromJson(Map<String, dynamic> j) => Story(
        id: j['id'] as String,
        title: j['title'] as String,
        summary: j['summary'] as String? ?? '',
        content: j['content'] as String? ?? '',
        link: j['link'] as String? ?? '',
        sourceName: j['sourceName'] as String? ?? '',
        sourceKind: j['sourceKind'] as String? ?? 'rss',
        published: DateTime.tryParse(j['published'] as String? ?? '') ?? DateTime.now(),
        imageUrl: j['imageUrl'] as String?,
        reactions: j['reactions'] as int? ?? 0,
        comments: j['comments'] as int? ?? 0,
        shares: j['shares'] as int? ?? 0,
        score: (j['score'] as num?)?.toDouble() ?? 0,
        crossMentions: j['crossMentions'] as int? ?? 0,
        topic: j['topic'] as String? ?? 'General',
        counties: (j['counties'] as List?)?.cast<String>() ?? const [],
      );
}

/// A place stories come from. The user adds these in Account > Sources.
class FeedSource {
  final String id;
  final String name;
  final String kind; // 'rss' or 'facebook'
  final String address; // RSS URL, or Facebook Page ID / username

  const FeedSource({required this.id, required this.name, required this.kind, required this.address});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'kind': kind, 'address': address};
  factory FeedSource.fromJson(Map<String, dynamic> j) => FeedSource(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: j['kind'] as String,
        address: j['address'] as String,
      );
}
