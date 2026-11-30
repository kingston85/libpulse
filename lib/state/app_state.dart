import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../models/post_draft.dart';
import '../models/story.dart';
import '../services/ai_service.dart';
import '../services/facebook_service.dart';
import '../services/feed_service.dart';
import '../services/local_store.dart';
import '../services/social_service.dart';

class AppState extends ChangeNotifier {
  final store = LocalStore();
  final facebook = FacebookService();
  final social = SocialService();
  final ai = AiService();
  late final FeedService feed = FeedService(facebook);
  final _uuid = const Uuid();

  List<Story> stories = [];
  List<Story> saved = [];
  List<PostDraft> drafts = [];
  List<FeedSource> sources = [];
  Map<String, String> sourceErrors = {};
  bool loading = false;
  bool offline = false;
  bool dataSaver = false;
  DateTime? updatedAt;

  Future<void> init() async {
    await store.init();
    await facebook.restore();
    social.authChanges.listen((_) => notifyListeners());
    stories = store.cachedFeed;
    saved = store.savedStories;
    drafts = store.drafts;
    sources = store.sources;
    dataSaver = store.dataSaver;
    updatedAt = store.feedUpdatedAt;
    notifyListeners();
    if (sources.isNotEmpty) refreshFeed();
  }

  // ---------- feed ----------

  Future<void> refreshFeed() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    final res = await feed.fetchAll(sources);
    sourceErrors = res.sourceErrors;
    if (res.stories.isEmpty && stories.isNotEmpty) {
      offline = true; // keep showing the cached feed
    } else {
      offline = false;
      stories = res.stories;
      updatedAt = DateTime.now();
      await store.saveFeed(stories);
      await store.setFeedUpdatedAt(updatedAt!);
    }
    loading = false;
    notifyListeners();
  }

  bool isSaved(Story s) => saved.any((x) => x.id == s.id);

  Future<void> toggleSaved(Story s) async {
    isSaved(s) ? saved.removeWhere((x) => x.id == s.id) : saved.insert(0, s);
    await store.saveSavedStories(saved);
    notifyListeners();
  }

  Future<void> setDataSaver(bool v) async {
    dataSaver = v;
    await store.setDataSaver(v);
    notifyListeners();
  }

  // ---------- sources ----------

  Future<void> addSource(String name, String kind, String address) async {
    sources.add(FeedSource(id: _uuid.v4(), name: name.trim(), kind: kind, address: address.trim()));
    await store.saveSources(sources);
    notifyListeners();
    refreshFeed();
  }

  Future<void> removeSource(FeedSource s) async {
    sources.removeWhere((x) => x.id == s.id);
    await store.saveSources(sources);
    notifyListeners();
  }

  // ---------- Facebook account ----------

  /// Facebook Login, then (1) sign in to Firebase with the same token for
  /// chats/stories and (2) ask the Cloud Function for long-lived tokens.
  /// If Firebase isn't set up yet, Facebook still works with short-lived tokens.
  Future<void> connectFacebook() async {
    await facebook.connect();
    notifyListeners();
    final token = facebook.userToken!;
    try {
      if (!social.signedIn) await social.signInWithFacebookToken(token);
      await facebook.applyLongLived(await social.exchangeFacebookToken(token));
    } catch (e) {
      final m = e.toString().replaceFirst('Exception: ', '');
      firebaseNote = social.signedIn
          ? 'Facebook connected. Staying signed in for weeks needs the Cloud Function (Blaze plan) — until then, reconnect when asked.'
          : 'Facebook connected for posting. Chats need Firebase sign-in: $m';
    }
    notifyListeners();
  }

  String? firebaseNote;

  Future<void> disconnectFacebook() async {
    await facebook.disconnect();
    notifyListeners();
  }

  Future<void> refreshPages() async {
    await facebook.refreshPages();
    notifyListeners();
  }

  // ---------- posts & approval ----------

  List<PostDraft> get awaiting => drafts.where((d) => d.status == PostStatus.awaitingApproval || d.status == PostStatus.failed).toList();
  List<PostDraft> get history => drafts.where((d) => !d.isOpen).toList();

  /// Creates a post that waits for your approval. Nothing is sent to Facebook.
  Future<PostDraft> queuePost({
    required String message,
    String? link,
    String? imagePath,
    required PostTargetKind targetKind,
    String? pageId,
    DateTime? scheduledFor,
    String? fromStoryId,
  }) async {
    final page = facebook.pageById(pageId);
    final d = PostDraft(
      id: _uuid.v4(),
      message: message.trim(),
      link: (link == null || link.trim().isEmpty) ? null : link.trim(),
      imagePath: imagePath,
      targetKind: targetKind,
      pageId: pageId,
      targetName: targetKind == PostTargetKind.profile ? 'My profile' : (page?.name ?? 'Page'),
      createdAt: DateTime.now(),
      scheduledFor: scheduledFor,
      fromStoryId: fromStoryId,
    );
    drafts.insert(0, d);
    await _saveDrafts();
    return d;
  }

  /// A suggested post built from a trending story, placed in the approval queue.
  Future<PostDraft> suggestFromStory(Story s, {required PostTargetKind targetKind, String? pageId}) {
    final text = '${s.title}\n\nVia ${s.sourceName}. What do you think?';
    return queuePost(message: text, link: s.link, targetKind: targetKind, pageId: pageId, fromStoryId: s.id);
  }

  Future<void> updateDraft(PostDraft d) => _saveDrafts();

  Future<void> reject(PostDraft d) async {
    d.status = PostStatus.rejected;
    await _saveDrafts();
  }

  Future<void> deleteDraft(PostDraft d) async {
    drafts.removeWhere((x) => x.id == d.id);
    await _saveDrafts();
  }

  /// Called only from the confirm dialog on the Approvals screen.
  /// Page posts go through the Pages API; profile posts open the share sheet,
  /// where you press Post in Facebook yourself.
  Future<void> approveAndSend(PostDraft d) async {
    if (d.scheduledFor != null) {
      final ahead = d.scheduledFor!.difference(DateTime.now());
      if (ahead < AppConfig.minScheduleAhead || ahead > AppConfig.maxScheduleAhead) {
        throw FacebookException('Pick a time between 10 minutes and 30 days from now.');
      }
    }
    d.approvedAt = DateTime.now();
    d.error = null;
    try {
      if (d.targetKind == PostTargetKind.page) {
        d.facebookPostId = await facebook.publish(d);
        d.status = d.scheduledFor != null ? PostStatus.scheduled : PostStatus.published;
      } else {
        final text = d.link == null ? d.message : '${d.message}\n\n${d.link}';
        await Clipboard.setData(ClipboardData(text: text)); // Facebook may drop pre-filled text; paste it back.
        if (d.imagePath != null) {
          await Share.shareXFiles([XFile(d.imagePath!)], text: text);
        } else {
          await Share.share(text);
        }
        d.status = PostStatus.handedToShare;
      }
    } catch (e) {
      d.status = PostStatus.failed;
      d.error = e.toString();
      d.approvedAt = null;
      await _saveDrafts();
      rethrow;
    }
    await _saveDrafts();
  }

  Future<void> _saveDrafts() async {
    await store.saveDrafts(drafts);
    notifyListeners();
  }
}
