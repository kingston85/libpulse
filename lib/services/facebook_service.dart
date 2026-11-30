import 'dart:convert';
import 'dart:io';

import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/post_draft.dart';
import '../models/story.dart';

class FacebookException implements Exception {
  final String message;
  final int? code;
  FacebookException(this.message, {this.code});

  /// Error 190 = the token expired or was revoked: the user must sign in again.
  bool get needsLogin => code == 190;

  @override
  String toString() => message;
}

/// Everything that talks to Facebook.
///
/// Publishing happens ONLY through [publish], which the approval screen calls
/// after you confirm. There is no background or automatic posting.
class FacebookService {
  static const _kUserToken = 'fb_user_token';
  static const _kPages = 'fb_pages';
  static const _kUserName = 'fb_user_name';

  final _secure = const FlutterSecureStorage();

  String? _userToken;
  String? userName;
  List<ManagedPage> pages = [];

  bool get isConnected => _userToken != null;
  String? get userToken => _userToken;

  /// true once the Cloud Function has swapped the short-lived login token for
  /// a long-lived one (Page tokens derived from it don't expire).
  bool longLived = false;

  /// Stores the result of SocialService.exchangeFacebookToken.
  Future<void> applyLongLived(Map<String, dynamic> r) async {
    _userToken = r['userToken'] as String;
    await _secure.write(key: _kUserToken, value: _userToken);
    pages = ((r['pages'] as List?) ?? []).map((p) {
      final m = Map<String, dynamic>.from(p as Map);
      return ManagedPage(
        id: m['id'] as String,
        name: m['name'] as String,
        accessToken: m['access_token'] as String,
        tasks: (m['tasks'] as List?)?.cast<String>() ?? const [],
        pictureUrl: m['picture'] as String?,
      );
    }).toList();
    await _secure.write(key: _kPages, value: jsonEncode(pages.map((p) => p.toJson()).toList()));
    longLived = true;
    await _secure.write(key: 'fb_long_lived', value: '1');
  }

  Future<void> restore() async {
    _userToken = await _secure.read(key: _kUserToken);
    userName = await _secure.read(key: _kUserName);
    longLived = (await _secure.read(key: 'fb_long_lived')) == '1';
    final raw = await _secure.read(key: _kPages);
    if (raw != null) {
      pages = (jsonDecode(raw) as List).map((e) => ManagedPage.fromJson(e as Map<String, dynamic>)).toList();
    }
  }

  /// Opens Facebook Login and loads the Pages you manage.
  Future<void> connect() async {
    final result = await FacebookAuth.instance.login(permissions: AppConfig.facebookPermissions);
    if (result.status != LoginStatus.success || result.accessToken == null) {
      throw FacebookException(result.message ?? 'Facebook login was cancelled.');
    }
    _userToken = result.accessToken!.tokenString;
    longLived = false;
    await _secure.write(key: _kUserToken, value: _userToken);
    await _secure.delete(key: 'fb_long_lived');

    final me = await _get('/me', {'fields': 'id,name'}, _userToken!);
    userName = me['name'] as String?;
    await _secure.write(key: _kUserName, value: userName);
    await refreshPages();
  }

  Future<void> disconnect() async {
    await FacebookAuth.instance.logOut();
    _userToken = null;
    userName = null;
    pages = [];
    await _secure.delete(key: _kUserToken);
    await _secure.delete(key: _kPages);
    await _secure.delete(key: _kUserName);
    await _secure.delete(key: 'fb_long_lived');
    longLived = false;
  }

  /// GET /me/accounts returns each managed Page with its own Page access token.
  Future<void> refreshPages() async {
    _requireLogin();
    final data = await _get('/me/accounts', {'fields': 'id,name,access_token,tasks,picture{url}', 'limit': '50'}, _userToken!);
    pages = ((data['data'] as List?) ?? []).map((p) {
      final m = p as Map<String, dynamic>;
      return ManagedPage(
        id: m['id'] as String,
        name: m['name'] as String,
        accessToken: m['access_token'] as String,
        tasks: (m['tasks'] as List?)?.cast<String>() ?? const [],
        pictureUrl: ((m['picture'] as Map?)?['data'] as Map?)?['url'] as String?,
      );
    }).toList();
    await _secure.write(key: _kPages, value: jsonEncode(pages.map((p) => p.toJson()).toList()));
  }

  ManagedPage? pageById(String? id) {
    for (final p in pages) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Publishes an APPROVED draft to a Page. Returns the new Facebook post ID.
  /// With [PostDraft.scheduledFor] set, Facebook holds the post and publishes
  /// it at that time (allowed range: 10 minutes to 30 days ahead).
  Future<String> publish(PostDraft d) async {
    if (d.targetKind != PostTargetKind.page) {
      throw FacebookException('Profile posts are finished in the Facebook app, not by the API.');
    }
    if (d.approvedAt == null) {
      throw FacebookException('This post has not been approved.');
    }
    final page = pageById(d.pageId);
    if (page == null) throw FacebookException('That Page is no longer connected. Refresh your Pages.');
    if (!page.canPost) throw FacebookException('Your role on ${page.name} does not allow posting.');

    final fields = <String, String>{'access_token': page.accessToken};
    if (d.scheduledFor != null) {
      fields['published'] = 'false';
      fields['scheduled_publish_time'] = (d.scheduledFor!.millisecondsSinceEpoch ~/ 1000).toString();
    }

    if (d.imagePath != null && d.imagePath!.isNotEmpty) {
      // Photo post: POST /{page-id}/photos with the image as "source".
      final req = http.MultipartRequest('POST', Uri.parse('${AppConfig.graphBase}/${page.id}/photos'));
      fields['caption'] = _withLink(d);
      req.fields.addAll(fields);
      req.files.add(await http.MultipartFile.fromPath('source', d.imagePath!));
      final res = await http.Response.fromStream(await req.send());
      final body = _decode(res);
      return (body['post_id'] ?? body['id']) as String;
    }

    // Text / link post: POST /{page-id}/feed
    fields['message'] = d.message;
    if (d.link != null && d.link!.isNotEmpty) fields['link'] = d.link!;
    final res = await http.post(Uri.parse('${AppConfig.graphBase}/${page.id}/feed'), body: fields);
    return _decode(res)['id'] as String;
  }

  /// Reads recent public posts from a Page for the trending feed.
  /// Works for Pages you manage; for other Pages Meta requires the
  /// "Page Public Content Access" feature (App Review).
  Future<List<Story>> fetchPagePosts(FeedSource src) async {
    _requireLogin();
    final managed = pages.where((p) => p.id == src.address || p.name == src.address);
    final token = managed.isNotEmpty ? managed.first.accessToken : _userToken!;
    final data = await _get('/${src.address}/posts', {
      'fields': 'id,message,created_time,permalink_url,full_picture,shares,reactions.summary(total_count).limit(0),comments.summary(total_count).limit(0)',
      'limit': '15',
    }, token);
    final out = <Story>[];
    for (final raw in (data['data'] as List? ?? [])) {
      final p = raw as Map<String, dynamic>;
      final msg = (p['message'] as String?)?.trim() ?? '';
      if (msg.isEmpty) continue;
      final firstLine = msg.split('\n').first;
      out.add(Story(
        id: 'fb_${p['id']}',
        title: firstLine.length > 140 ? '${firstLine.substring(0, 137)}…' : firstLine,
        summary: msg,
        link: p['permalink_url'] as String? ?? 'https://www.facebook.com/${p['id']}',
        sourceName: src.name,
        sourceKind: 'facebook',
        published: DateTime.tryParse(p['created_time'] as String? ?? '') ?? DateTime.now(),
        imageUrl: p['full_picture'] as String?,
        reactions: ((p['reactions'] as Map?)?['summary'] as Map?)?['total_count'] as int? ?? 0,
        comments: ((p['comments'] as Map?)?['summary'] as Map?)?['total_count'] as int? ?? 0,
        shares: (p['shares'] as Map?)?['count'] as int? ?? 0,
      ));
    }
    return out;
  }

  // ---- helpers ----

  String _withLink(PostDraft d) =>
      (d.link != null && d.link!.isNotEmpty && !d.message.contains(d.link!)) ? '${d.message}\n\n${d.link}' : d.message;

  void _requireLogin() {
    if (_userToken == null) throw FacebookException('Connect your Facebook account first.', code: 190);
  }

  Future<Map<String, dynamic>> _get(String path, Map<String, String> q, String token) async {
    final uri = Uri.parse('${AppConfig.graphBase}$path').replace(queryParameters: {...q, 'access_token': token});
    try {
      return _decode(await http.get(uri).timeout(const Duration(seconds: 20)));
    } on SocketException {
      throw FacebookException('No internet connection.');
    }
  }

  Map<String, dynamic> _decode(http.Response res) {
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    final err = body['error'];
    if (res.statusCode >= 400 || err != null) {
      final e = (err as Map?) ?? {};
      throw FacebookException(e['message'] as String? ?? 'Facebook error (${res.statusCode})', code: e['code'] as int?);
    }
    return body;
  }
}
