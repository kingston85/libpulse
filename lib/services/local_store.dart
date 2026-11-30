import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/post_draft.dart';
import '../models/story.dart';

/// On-device storage: cached feed (for offline use), saved stories,
/// post drafts, sources and settings.
class LocalStore {
  late SharedPreferences _p;

  Future<void> init() async => _p = await SharedPreferences.getInstance();

  List<T> _list<T>(String key, T Function(Map<String, dynamic>) f) {
    final raw = _p.getString(key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => f(e as Map<String, dynamic>)).toList();
  }

  Future<void> _put(String key, List<Map<String, dynamic>> v) => _p.setString(key, jsonEncode(v));

  List<Story> get cachedFeed => _list('feed_cache', Story.fromJson);
  Future<void> saveFeed(List<Story> s) => _put('feed_cache', s.take(150).map((e) => e.toJson()).toList());

  DateTime? get feedUpdatedAt => DateTime.tryParse(_p.getString('feed_updated') ?? '');
  Future<void> setFeedUpdatedAt(DateTime t) => _p.setString('feed_updated', t.toIso8601String());

  List<Story> get savedStories => _list('saved_stories', Story.fromJson);
  Future<void> saveSavedStories(List<Story> s) => _put('saved_stories', s.map((e) => e.toJson()).toList());

  List<PostDraft> get drafts => _list('drafts', PostDraft.fromJson);
  Future<void> saveDrafts(List<PostDraft> d) => _put('drafts', d.map((e) => e.toJson()).toList());

  List<FeedSource> get sources => _list('sources', FeedSource.fromJson);
  Future<void> saveSources(List<FeedSource> s) => _put('sources', s.map((e) => e.toJson()).toList());

  bool get dataSaver => _p.getBool('data_saver') ?? false;
  Future<void> setDataSaver(bool v) => _p.setBool('data_saver', v);
}
