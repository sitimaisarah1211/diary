import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum EventType { task, birthday, period }

class EventModel extends Equatable {
  const EventModel({
    this.id,
    required this.userId,
    required this.title,
    required this.date,
    required this.type,
    this.isCompleted = false,
  });

  final String? id;
  final String userId;
  final String title;
  final DateTime date;
  final EventType type;
  final bool isCompleted;

  factory EventModel.fromJson(Map<String, dynamic> json) {
    final dateValue = json['date'];
    final date = switch (dateValue) {
      Timestamp value => value.toDate(),
      DateTime value => value,
      String value => DateTime.tryParse(value),
      _ => null,
    };
    if (date == null) {
      throw const FormatException('EventModel.date must be a valid date.');
    }

    final typeName = json['type'];
    final EventType? type = switch (typeName) {
      'task' => EventType.task,
      'birthday' => EventType.birthday,
      'period' => EventType.period,
      _ => null,
    };
    if (type == null) {
      throw FormatException('EventModel.type is invalid: $typeName');
    }

    return EventModel(
      id: json['id']?.toString(),
      userId: _requiredString(json, 'userId'),
      title: _requiredString(json, 'title'),
      date: date,
      type: type,
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'userId': userId,
        'title': title,
        'date': date,
        'type': type.name,
        'isCompleted': isCompleted,
      };

  EventModel copyWith({
    String? title,
    DateTime? date,
    EventType? type,
    bool? isCompleted,
  }) {
    return EventModel(
      id: id,
      userId: userId,
      title: title ?? this.title,
      date: date ?? this.date,
      type: type ?? this.type,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('EventModel.$key must be a string.');
  }

  @override
  List<Object?> get props => [id, userId, title, date, type, isCompleted];
}
