import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _ts(dynamic v) => v is Timestamp ? v.toDate() : DateTime.now();

/// A chat group. Firestore: groups/{id}
class ChatGroup {
  final String id;
  final String name;
  final String topic;
  final String? county;
  final bool isPublic;
  final String createdBy;
  final List<String> members;
  final String lastMessage;
  final DateTime lastAt;

  ChatGroup({
    required this.id,
    required this.name,
    required this.topic,
    this.county,
    required this.isPublic,
    required this.createdBy,
    required this.members,
    required this.lastMessage,
    required this.lastAt,
  });

  factory ChatGroup.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    return ChatGroup(
      id: d.id,
      name: j['name'] as String? ?? 'Group',
      topic: j['topic'] as String? ?? 'General',
      county: j['county'] as String?,
      isPublic: j['isPublic'] as bool? ?? true,
      createdBy: j['createdBy'] as String? ?? '',
      members: (j['members'] as List?)?.cast<String>() ?? const [],
      lastMessage: j['lastMessage'] as String? ?? '',
      lastAt: _ts(j['lastAt']),
    );
  }
}

/// A shared trending story attached to a message.
class SharedStory {
  final String title;
  final String link;
  final String source;
  const SharedStory({required this.title, required this.link, required this.source});

  Map<String, dynamic> toJson() => {'title': title, 'link': link, 'source': source};
  static SharedStory? fromJson(dynamic j) => j is Map
      ? SharedStory(title: j['title'] as String? ?? '', link: j['link'] as String? ?? '', source: j['source'] as String? ?? '')
      : null;
}

/// Firestore: groups/{groupId}/messages/{id}
class ChatMessage {
  final String id;
  final String uid;
  final String name;
  final String text;
  final String? imageUrl;
  final SharedStory? story;
  final DateTime createdAt;
  final bool pending; // not yet confirmed by the server (sent while offline)

  ChatMessage({
    required this.id,
    required this.uid,
    required this.name,
    required this.text,
    this.imageUrl,
    this.story,
    required this.createdAt,
    this.pending = false,
  });

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    return ChatMessage(
      id: d.id,
      uid: j['uid'] as String? ?? '',
      name: j['name'] as String? ?? '',
      text: j['text'] as String? ?? '',
      imageUrl: j['imageUrl'] as String?,
      story: SharedStory.fromJson(j['story']),
      createdAt: _ts(j['createdAt']),
      pending: d.metadata.hasPendingWrites,
    );
  }
}

/// A 24-hour photo or video story. Firestore: stories/{id}
class MediaStory {
  final String id;
  final String uid;
  final String name;
  final String type; // 'photo' | 'video'
  final String mediaUrl;
  final String storagePath;
  final String caption;
  final String topic;
  final int bytes;
  final DateTime createdAt;
  final DateTime expiresAt;

  MediaStory({
    required this.id,
    required this.uid,
    required this.name,
    required this.type,
    required this.mediaUrl,
    required this.storagePath,
    required this.caption,
    required this.topic,
    required this.bytes,
    required this.createdAt,
    required this.expiresAt,
  });

  bool get isVideo => type == 'video';

  factory MediaStory.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    return MediaStory(
      id: d.id,
      uid: j['uid'] as String? ?? '',
      name: j['name'] as String? ?? '',
      type: j['type'] as String? ?? 'photo',
      mediaUrl: j['mediaUrl'] as String? ?? '',
      storagePath: j['storagePath'] as String? ?? '',
      caption: j['caption'] as String? ?? '',
      topic: j['topic'] as String? ?? 'General',
      bytes: j['bytes'] as int? ?? 0,
      createdAt: _ts(j['createdAt']),
      expiresAt: _ts(j['expiresAt']),
    );
  }
}
