import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/diary_entry.dart';

class DiaryRepository {
  DiaryRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth firebaseAuth,
  })  : _firestore = firestore,
        _firebaseAuth = firebaseAuth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;

  CollectionReference<Map<String, dynamic>> get _diaries =>
      _firestore.collection('diaries');

  CollectionReference<Map<String, dynamic>> get _deletedDiaries =>
      _firestore.collection('deleted_diaries');

  Stream<List<DiaryEntry>> watchEntries() {
    final userId = _requireUserId();
    return _diaries
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((document) => DiaryEntry.fromJson({
                  ...document.data(),
                  'id': document.id,
                }))
            .toList(growable: false));
  }

  Stream<List<DiaryEntry>> watchDeletedEntries() {
    final userId = _requireUserId();
    return _deletedDiaries
        .where('userId', isEqualTo: userId)
        .orderBy('deletedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((document) => DiaryEntry.fromJson({
                  ...document.data(),
                  'id': document.id,
                }))
            .toList(growable: false));
  }

  Future<String> createEntry(DiaryEntry entry) async {
    final userId = _requireUserId();
    _ensureOwner(entry, userId);

    final data = _toFirestore(entry);
    data['createdAt'] = FieldValue.serverTimestamp();
    final document = await _diaries.add(data);
    return document.id;
  }

  Future<void> updateEntry(DiaryEntry entry) async {
    final userId = _requireUserId();
    _ensureOwner(entry, userId);
    final id = entry.id;
    if (id == null || id.isEmpty) {
      throw ArgumentError.value(id, 'entry.id', 'An entry ID is required.');
    }

    await _diaries.doc(id).update(_toFirestore(entry));
  }

  Future<void> moveToTrash(String id) async {
    final userId = _requireUserId();
    final diaryRef = _diaries.doc(id);
    final trashRef = _deletedDiaries.doc(id);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(diaryRef);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Diary entry $id does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot delete another user's diary entry.");
      }

      transaction.set(trashRef, {
        ...data,
        'deletedAt': FieldValue.serverTimestamp(),
      });
      transaction.delete(diaryRef);
    });
  }

  Future<void> restoreFromTrash(String id) async {
    final userId = _requireUserId();
    final trashRef = _deletedDiaries.doc(id);
    final diaryRef = _diaries.doc(id);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(trashRef);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Deleted diary entry $id does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot restore another user's diary entry.");
      }

      data.remove('deletedAt');
      transaction.set(diaryRef, data);
      transaction.delete(trashRef);
    });
  }

  Future<void> permanentlyDelete(String id) async {
    final userId = _requireUserId();
    final reference = _deletedDiaries.doc(id);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Deleted diary entry $id does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot permanently delete another user's diary.");
      }
      transaction.delete(reference);
    });
  }

  String _requireUserId() {
    final userId = _firebaseAuth.currentUser?.uid;
    if (userId == null) {
      throw StateError('A signed-in user is required for diary access.');
    }
    return userId;
  }

  void _ensureOwner(DiaryEntry entry, String userId) {
    if (entry.userId != userId) {
      throw StateError("Cannot access another user's diary entry.");
    }
  }

  Map<String, dynamic> _toFirestore(DiaryEntry entry) {
    final data = entry.toJson()..remove('id');
    if (entry.createdAt != null) {
      data['createdAt'] = Timestamp.fromDate(entry.createdAt!);
    } else {
      data.remove('createdAt');
    }
    if (entry.deletedAt != null) {
      data['deletedAt'] = Timestamp.fromDate(entry.deletedAt!);
    } else {
      data.remove('deletedAt');
    }
    return data;
  }
}
