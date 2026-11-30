import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/social.dart';

/// Firebase side of LibPulse: sign-in, groups, messages, typing, stories,
/// and the server-side Facebook token exchange.
class SocialService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;
  // Must match the region in functions/index.js
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');

  static const maxVideoBytes = 15 * 1024 * 1024; // keep stories cheap to watch
  static const storyLifetime = Duration(hours: 24);

  User? get user => _auth.currentUser;
  bool get signedIn => user != null;
  String get displayName => user?.displayName ?? user?.email?.split('@').first ?? 'Me';
  Stream<User?> get authChanges => _auth.authStateChanges();

  // ---------- sign-in ----------

  /// Signs in to Firebase with the Facebook token from Facebook Login,
  /// so one login covers both.
  Future<void> signInWithFacebookToken(String facebookToken) async {
    await _friendly(() => _auth.signInWithCredential(FacebookAuthProvider.credential(facebookToken)));
    await _saveProfile();
  }

  /// Turns Firebase's internal errors into steps the user can act on.
  Future<T> _friendly<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on FirebaseAuthException catch (e) {
      final m = '${e.code} ${e.message}';
      if (m.contains('CONFIGURATION_NOT_FOUND') || e.code == 'operation-not-allowed') {
        throw Exception('Sign-in is not switched on in Firebase yet. Open the Firebase console › Security › '
            'Authentication › Get started › Sign-in method, and enable Facebook and Email/Password.');
      }
      if (e.code == 'invalid-credential') {
        throw Exception('Firebase rejected the Facebook login. In Firebase › Authentication › Sign-in method › '
            'Facebook, check the App ID and App Secret match your Meta app.');
      }
      if (e.code == 'email-already-in-use') throw Exception('That email already has an account. Tap "I already have an account".');
      if (e.code == 'wrong-password' || e.code == 'user-not-found') throw Exception('Wrong email or password.');
      if (e.code == 'weak-password') throw Exception('Use a password of at least 6 characters.');
      throw Exception(e.message ?? e.code);
    }
  }

  Future<void> signInWithEmail(String email, String password, {String? name, bool create = false}) async {
    if (create) {
      final cred = await _friendly(() => _auth.createUserWithEmailAndPassword(email: email, password: password));
      if (name != null && name.trim().isNotEmpty) await cred.user!.updateDisplayName(name.trim());
    } else {
      await _friendly(() => _auth.signInWithEmailAndPassword(email: email, password: password));
    }
    await _saveProfile();
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> _saveProfile() async {
    final u = user;
    if (u == null) return;
    await _db.collection('users').doc(u.uid).set({
      'name': displayName,
      'photoUrl': u.photoURL,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------- Facebook long-lived tokens (Cloud Function) ----------

  /// Swaps a short-lived Facebook user token for a long-lived one and
  /// returns {userToken, pages:[{id,name,access_token,tasks,picture}]}.
  /// The App Secret lives only in Cloud Functions, never in the app.
  Future<Map<String, dynamic>> exchangeFacebookToken(String shortToken) async {
    final res = await _functions.httpsCallable('exchangeFacebookToken').call({'token': shortToken});
    return Map<String, dynamic>.from(res.data as Map);
  }

  // ---------- groups ----------

  Stream<List<ChatGroup>> myGroups() => _db
      .collection('groups')
      .where('members', arrayContains: user!.uid)
      .orderBy('lastAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(ChatGroup.fromDoc).toList());

  Stream<List<ChatGroup>> publicGroups() => _db
      .collection('groups')
      .where('isPublic', isEqualTo: true)
      .orderBy('lastAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(ChatGroup.fromDoc).toList());

  Future<String> createGroup({required String name, required String topic, String? county, bool isPublic = true}) async {
    final ref = await _db.collection('groups').add({
      'name': name.trim(),
      'topic': topic,
      'county': county,
      'isPublic': isPublic,
      'createdBy': user!.uid,
      'members': [user!.uid],
      'lastMessage': 'Group created',
      'lastAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> join(ChatGroup g) => _db.collection('groups').doc(g.id).update({
        'members': FieldValue.arrayUnion([user!.uid]),
      });

  Future<void> leave(ChatGroup g) => _db.collection('groups').doc(g.id).update({
        'members': FieldValue.arrayRemove([user!.uid]),
      });

  // ---------- messages ----------

  Stream<List<ChatMessage>> messages(String groupId) => _db
      .collection('groups/$groupId/messages')
      .orderBy('createdAt', descending: true)
      .limit(60)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map(ChatMessage.fromDoc).toList());

  /// Works offline: Firestore queues the write and sends it when back online.
  Future<void> send(String groupId, {String text = '', SharedStory? story, File? image}) async {
    String? imageUrl;
    if (image != null) {
      final path = 'chat/$groupId/${DateTime.now().millisecondsSinceEpoch}_${user!.uid}.jpg';
      final snap = await _storage.ref(path).putFile(image, SettableMetadata(contentType: 'image/jpeg'));
      imageUrl = await snap.ref.getDownloadURL();
    }
    final batch = _db.batch();
    final msg = _db.collection('groups/$groupId/messages').doc();
    batch.set(msg, {
      'uid': user!.uid,
      'name': displayName,
      'text': text.trim(),
      'imageUrl': imageUrl,
      'story': story?.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    final preview = story != null ? '📰 ${story.title}' : (image != null ? '📷 Photo' : text.trim());
    batch.update(_db.collection('groups').doc(groupId), {
      'lastMessage': '$displayName: ${preview.length > 80 ? '${preview.substring(0, 77)}…' : preview}',
      'lastAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    unawaited(setTyping(groupId, false));
  }

  // ---------- typing ----------

  Future<void> setTyping(String groupId, bool typing) {
    final ref = _db.doc('groups/$groupId/typing/${user!.uid}');
    return typing ? ref.set({'name': displayName, 'at': FieldValue.serverTimestamp()}) : ref.delete();
  }

  /// Names of people who typed in the last 8 seconds (excluding me).
  Stream<List<String>> typing(String groupId) => _db.collection('groups/$groupId/typing').snapshots().map((s) {
        final cutoff = DateTime.now().subtract(const Duration(seconds: 8));
        return s.docs
            .where((d) => d.id != user?.uid)
            .where((d) => (d.data()['at'] as Timestamp?)?.toDate().isAfter(cutoff) ?? true)
            .map((d) => d.data()['name'] as String? ?? 'Someone')
            .toList();
      });

  // ---------- 24-hour stories ----------

  Stream<List<MediaStory>> activeStories() => _db
      .collection('stories')
      .where('expiresAt', isGreaterThan: Timestamp.now())
      .orderBy('expiresAt', descending: true)
      .limit(40)
      .snapshots()
      .map((s) => s.docs.map(MediaStory.fromDoc).toList());

  Future<void> postStory({required File file, required bool isVideo, required String caption, required String topic}) async {
    final bytes = await file.length();
    if (isVideo && bytes > maxVideoBytes) {
      throw Exception('Video is ${(bytes / 1048576).toStringAsFixed(1)} MB. Keep stories under 15 MB (about 30 seconds).');
    }
    final ext = isVideo ? 'mp4' : 'jpg';
    final path = 'stories/${user!.uid}/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final snap = await _storage.ref(path).putFile(file, SettableMetadata(contentType: isVideo ? 'video/mp4' : 'image/jpeg'));
    final url = await snap.ref.getDownloadURL();
    final now = DateTime.now();
    await _db.collection('stories').add({
      'uid': user!.uid,
      'name': displayName,
      'type': isVideo ? 'video' : 'photo',
      'mediaUrl': url,
      'storagePath': path,
      'caption': caption.trim(),
      'topic': topic,
      'bytes': bytes,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(now.add(storyLifetime)),
    });
  }

  Future<void> deleteStory(MediaStory s) async {
    await _db.collection('stories').doc(s.id).delete();
    if (s.storagePath.isNotEmpty) {
      try {
        await _storage.ref(s.storagePath).delete();
      } catch (_) {/* already removed by the cleanup function */}
    }
  }
}
