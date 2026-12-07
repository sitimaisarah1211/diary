import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class DiaryEntry extends Equatable {
  const DiaryEntry({
    this.id,
    required this.userId,
    required this.feeling,
    required this.description,
    this.createdAt,
    this.location = '',
    this.weather = '',
    this.imagePath,
    this.photoData,
    this.deletedAt,
  });

  final String? id;
  final String userId;
  final String feeling;
  final String description;
  final DateTime? createdAt;
  final String location;
  final String weather;
  final String? imagePath;
  final String? photoData;
  final DateTime? deletedAt;

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    return DiaryEntry(
      id: json['id']?.toString(),
      userId: _requiredString(json, 'userId'),
      feeling: _requiredString(json, 'feeling'),
      description: _requiredString(json, 'description'),
      createdAt: _dateTimeFromJson(json['createdAt'], 'createdAt'),
      location: json['location']?.toString() ?? '',
      weather: json['weather']?.toString() ?? '',
      imagePath: json['imagePath']?.toString(),
      photoData: json['photoData']?.toString(),
      deletedAt: _dateTimeFromJson(json['deletedAt'], 'deletedAt'),
    );
  }

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'userId': userId,
        'feeling': feeling,
        'description': description,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        'location': location,
        'weather': weather,
        if (imagePath != null) 'imagePath': imagePath,
        if (photoData != null) 'photoData': photoData,
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  DiaryEntry copyWith({
    String? id,
    String? feeling,
    String? description,
    String? imagePath,
    String? photoData,
  }) {
    return DiaryEntry(
      id: id ?? this.id,
      userId: userId,
      feeling: feeling ?? this.feeling,
      description: description ?? this.description,
      createdAt: createdAt,
      location: location,
      weather: weather,
      imagePath: imagePath ?? this.imagePath,
      photoData: photoData ?? this.photoData,
      deletedAt: deletedAt,
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('DiaryEntry.$key must be a string.');
  }

  static DateTime? _dateTimeFromJson(Object? value, String key) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
    }
    throw FormatException('DiaryEntry.$key must be a valid date/time.');
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        feeling,
        description,
        createdAt,
        location,
        weather,
        imagePath,
        photoData,
        deletedAt,
      ];
}
