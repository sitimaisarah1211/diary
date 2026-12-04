import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/event_model.dart';

class EventRepository {
  EventRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth firebaseAuth,
  })  : _firestore = firestore,
        _firebaseAuth = firebaseAuth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;

  CollectionReference<Map<String, dynamic>> get _events =>
      _firestore.collection('events');

  CollectionReference<Map<String, dynamic>> get _deletedEvents =>
      _firestore.collection('deleted_events');

  Stream<List<EventModel>> watchDeletedEvents() {
    final userId = _requireUserId();
    return _deletedEvents
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final documents = snapshot.docs.toList()
        ..sort((a, b) => _deletedAt(b).compareTo(_deletedAt(a)));
      return documents
          .map((document) => EventModel.fromJson({
                ...document.data(),
                'id': document.id,
              }))
          .toList(growable: false);
    });
  }

  Future<List<EventModel>> getEventsForMonth(DateTime month) {
    return getEventsBetween(
      start: DateTime(month.year, month.month),
      end: DateTime(month.year, month.month + 1),
    );
  }

  Future<List<EventModel>> getEventsBetween({
    required DateTime start,
    required DateTime end,
  }) async {
    if (!start.isBefore(end)) {
      throw ArgumentError('The event query start must be before its end.');
    }
    final userId = _requireUserId();
    final snapshot = await _events
        .where('userId', isEqualTo: userId)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('date', isLessThan: Timestamp.fromDate(end))
        .orderBy('date')
        .get();

    return snapshot.docs
        .map((document) => EventModel.fromJson({
              ...document.data(),
              'id': document.id,
            }))
        .toList(growable: false);
  }

  Future<String> addEvent(EventModel event) async {
    final userId = _requireUserId();
    _ensureOwner(event, userId);
    final data = _eventData(event);
    final document = await _events.add(data);
    return document.id;
  }

  Future<void> updateEvent(EventModel event) async {
    final userId = _requireUserId();
    _ensureOwner(event, userId);
    final id = event.id;
    if (id == null || id.isEmpty) {
      throw ArgumentError.value(id, 'event.id', 'An event ID is required.');
    }
    final reference = _events.doc(id);
    final data = _eventData(event);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final current = snapshot.data();
      if (!snapshot.exists || current == null) {
        throw StateError('Calendar event $id does not exist.');
      }
      if (current['userId'] != userId) {
        throw StateError("Cannot update another user's calendar event.");
      }
      transaction.update(reference, data);
    });
  }

  Future<void> moveEventToTrash(String eventId) async {
    final userId = _requireUserId();
    final eventReference = _events.doc(eventId);
    final trashReference = _deletedEvents.doc(eventId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(eventReference);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Calendar event $eventId does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot delete another user's calendar event.");
      }

      transaction.set(trashReference, {
        ...data,
        'deletedAt': FieldValue.serverTimestamp(),
      });
      transaction.delete(eventReference);
    });
  }

  Future<void> restoreEventFromTrash(String eventId) async {
    final userId = _requireUserId();
    final trashReference = _deletedEvents.doc(eventId);
    final eventReference = _events.doc(eventId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(trashReference);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Deleted calendar event $eventId does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot restore another user's calendar event.");
      }

      data.remove('deletedAt');
      transaction.set(eventReference, data);
      transaction.delete(trashReference);
    });
  }

  Future<void> permanentlyDeleteEvent(String eventId) async {
    final userId = _requireUserId();
    final reference = _deletedEvents.doc(eventId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Deleted calendar event $eventId does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot permanently delete another user's event.");
      }
      transaction.delete(reference);
    });
  }

  Future<void> toggleEventStatus(String eventId, bool isCompleted) async {
    final userId = _requireUserId();
    final reference = _events.doc(eventId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Calendar event $eventId does not exist.');
      }
      if (data['userId'] != userId) {
        throw StateError("Cannot update another user's calendar event.");
      }
      transaction.update(reference, {'isCompleted': isCompleted});
    });
  }

  String _requireUserId() {
    final userId = _firebaseAuth.currentUser?.uid;
    if (userId == null) {
      throw StateError('A signed-in user is required for calendar access.');
    }
    return userId;
  }

  void _ensureOwner(EventModel event, String userId) {
    if (event.userId != userId) {
      throw StateError("Cannot access another user's calendar event.");
    }
    if (event.title.trim().isEmpty) {
      throw ArgumentError.value(
          event.title, 'event.title', 'Title is required.');
    }
  }

  Map<String, dynamic> _eventData(EventModel event) {
    final data = event.toJson()..remove('id');
    data['title'] = event.title.trim();
    data['date'] = Timestamp.fromDate(
      DateTime(event.date.year, event.date.month, event.date.day),
    );
    return data;
  }

  DateTime _deletedAt(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final deletedAt = document.data()['deletedAt'];
    return switch (deletedAt) {
      Timestamp value => value.toDate(),
      DateTime value => value,
      _ => DateTime.fromMillisecondsSinceEpoch(0),
    };
  }
}
