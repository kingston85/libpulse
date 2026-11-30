/// Where a post goes.
/// - page: published by the app through the Pages API, only after approval.
/// - profile: your personal timeline. Meta allows no app to post there, so the
///   app opens the share sheet and you press Post in Facebook yourself.
enum PostTargetKind { page, profile }

enum PostStatus {
  draft, // still being written
  awaitingApproval, // ready; nothing happens until you approve
  scheduled, // approved and handed to Facebook with a future time
  published, // live on Facebook
  handedToShare, // profile post: opened in the share sheet for you to finish
  rejected,
  failed,
}

class PostDraft {
  final String id;
  String message;
  String? link;
  String? imagePath; // local file chosen with the image picker
  PostTargetKind targetKind;
  String? pageId;
  String targetName;
  PostStatus status;
  DateTime createdAt;
  DateTime? scheduledFor; // null = post right away on approval
  DateTime? approvedAt;
  String? facebookPostId;
  String? error;
  String? fromStoryId;

  PostDraft({
    required this.id,
    required this.message,
    this.link,
    this.imagePath,
    required this.targetKind,
    this.pageId,
    required this.targetName,
    this.status = PostStatus.awaitingApproval,
    required this.createdAt,
    this.scheduledFor,
    this.approvedAt,
    this.facebookPostId,
    this.error,
    this.fromStoryId,
  });

  bool get isOpen => status == PostStatus.draft || status == PostStatus.awaitingApproval || status == PostStatus.failed;

  Map<String, dynamic> toJson() => {
        'id': id,
        'message': message,
        'link': link,
        'imagePath': imagePath,
        'targetKind': targetKind.name,
        'pageId': pageId,
        'targetName': targetName,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'scheduledFor': scheduledFor?.toIso8601String(),
        'approvedAt': approvedAt?.toIso8601String(),
        'facebookPostId': facebookPostId,
        'error': error,
        'fromStoryId': fromStoryId,
      };

  factory PostDraft.fromJson(Map<String, dynamic> j) => PostDraft(
        id: j['id'] as String,
        message: j['message'] as String? ?? '',
        link: j['link'] as String?,
        imagePath: j['imagePath'] as String?,
        targetKind: PostTargetKind.values.byName(j['targetKind'] as String? ?? 'page'),
        pageId: j['pageId'] as String?,
        targetName: j['targetName'] as String? ?? '',
        status: PostStatus.values.byName(j['status'] as String? ?? 'draft'),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        scheduledFor: DateTime.tryParse(j['scheduledFor'] as String? ?? ''),
        approvedAt: DateTime.tryParse(j['approvedAt'] as String? ?? ''),
        facebookPostId: j['facebookPostId'] as String?,
        error: j['error'] as String?,
        fromStoryId: j['fromStoryId'] as String?,
      );
}

/// A Facebook Page the signed-in user manages.
class ManagedPage {
  final String id;
  final String name;
  final String accessToken; // Page access token (kept in secure storage)
  final List<String> tasks;
  final String? pictureUrl;

  const ManagedPage({required this.id, required this.name, required this.accessToken, required this.tasks, this.pictureUrl});

  bool get canPost => tasks.contains('CREATE_CONTENT');

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'accessToken': accessToken, 'tasks': tasks, 'pictureUrl': pictureUrl};
  factory ManagedPage.fromJson(Map<String, dynamic> j) => ManagedPage(
        id: j['id'] as String,
        name: j['name'] as String,
        accessToken: j['accessToken'] as String,
        tasks: (j['tasks'] as List?)?.cast<String>() ?? const [],
        pictureUrl: j['pictureUrl'] as String?,
      );
}
