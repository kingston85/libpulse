import 'package:flutter_test/flutter_test.dart';
import 'package:libpulse/models/story.dart';
import 'package:libpulse/services/facebook_service.dart';
import 'package:libpulse/services/feed_service.dart';

Story _s(String id, String source, String title, {int hoursAgo = 1, int reactions = 0}) => Story(
      id: id,
      title: title,
      summary: '',
      link: 'https://example.com/$id',
      sourceName: source,
      sourceKind: 'rss',
      published: DateTime.now().subtract(Duration(hours: hoursAgo)),
      reactions: reactions,
    );

void main() {
  test('stories covered by several sources rank above lone stories', () {
    final feed = FeedService(FacebookService());
    final list = [
      _s('a', 'Site A', 'Teacher strike spreads across Bong schools'),
      _s('b', 'Site B', 'Flooding hits Paynesville communities after heavy rainfall'),
      _s('c', 'Site C', 'Heavy rainfall causes flooding in Paynesville communities'),
    ];
    feed.rank(list);
    expect(list.first.id, isNot('a'));
    expect(list.first.crossMentions, 1);
    expect(list.firstWhere((s) => s.id == 'a').topic, 'Education');
    expect(list.firstWhere((s) => s.id == 'a').counties, contains('Bong'));
  });

  test('older stories lose rank', () {
    final feed = FeedService(FacebookService());
    final list = [
      _s('old', 'Site A', 'Market prices rise again', hoursAgo: 48),
      _s('new', 'Site B', 'Lone Star squad named', hoursAgo: 1),
    ];
    feed.rank(list);
    expect(list.first.id, 'new');
  });
}
