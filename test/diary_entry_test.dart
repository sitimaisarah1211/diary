import 'package:diary_app/models/diary_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('round-trips compressed photo data', () {
    const entry = DiaryEntry(
      userId: 'user-1',
      feeling: 'Happy',
      description: 'A good day',
      photoData: 'base64-image-data',
    );

    expect(DiaryEntry.fromJson(entry.toJson()), entry);
  });

  test('loads older entries without photo data', () {
    final entry = DiaryEntry.fromJson({
      'userId': 'user-1',
      'feeling': 'Happy',
      'description': 'A good day',
    });

    expect(entry.photoData, isNull);
  });
}
