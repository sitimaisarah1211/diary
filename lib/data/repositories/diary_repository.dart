import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image/image.dart' as img;

import '../../models/diary_entry.dart';

class DiaryRepository {
  DiaryRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth firebaseAuth,
  })  : _firestore = firestore,
        _firebaseAuth = firebaseAuth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;
  static const _maxInputPhotoSize = 10 * 1024 * 1024;
  static const _maxStoredPhotoSize = 700 * 1024;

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

  Future<DiaryEntry> createEntry(
    DiaryEntry entry, {
    Uint8List? imageBytes,
  }) async {
    final userId = _requireUserId();
    _ensureOwner(entry, userId);

    final document = _diaries.doc();
    var savedEntry = entry.copyWith(id: document.id);
    if (imageBytes != null) {
      savedEntry = savedEntry.copyWith(photoData: _compressPhoto(imageBytes));
    }

    final data = _toFirestore(savedEntry);
    data['createdAt'] = FieldValue.serverTimestamp();
    await document.set(data);
    return savedEntry;
  }

  String _compressPhoto(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > _maxInputPhotoSize) {
      throw ArgumentError.value(
        bytes.length,
        'imageBytes.length',
        'A photo must be between 1 byte and 10 MB.',
      );
    }

    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw ArgumentError('The selected photo format is not supported.');
    }

    final longestSide = math.max(decoded.width, decoded.height);
    for (var attempt = 0; attempt < 3; attempt++) {
      final targetSide = 1024 - attempt * 192;
      final scale = math.min(1.0, targetSide / longestSide);
      final width = math.max(1, (decoded.width * scale).round()).toInt();
      final height = math.max(1, (decoded.height * scale).round()).toInt();
      final resized = scale < 1
          ? img.copyResize(
              decoded,
              width: width,
              height: height,
              interpolation: img.Interpolation.average,
            )
          : decoded;
      final compressed = img.encodeJpg(resized, quality: 75 - attempt * 10);
      if (compressed.length <= _maxStoredPhotoSize) {
        return base64Encode(compressed);
      }
    }

    throw ArgumentError(
      'This photo is too large to save in Firestore. Choose a smaller image.',
    );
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
