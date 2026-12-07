import 'package:flutter_test/flutter_test.dart';
import 'package:noirix/models/audience_age.dart';

void main() {
  group('ageGroupForDateOfBirth', () {
    final today = DateTime(2026, 12, 7);

    test('classifies a child under 13', () {
      expect(
        ageGroupForDateOfBirth(DateTime(2015, 12, 8), today: today),
        AudienceAgeGroup.child,
      );
    });

    test('classifies a teen from 13 through 17', () {
      expect(
        ageGroupForDateOfBirth(DateTime(2013, 12, 7), today: today),
        AudienceAgeGroup.teen,
      );
      expect(
        ageGroupForDateOfBirth(DateTime(2008, 12, 8), today: today),
        AudienceAgeGroup.teen,
      );
    });

    test('classifies an adult from age 18', () {
      expect(
        ageGroupForDateOfBirth(DateTime(2008, 12, 7), today: today),
        AudienceAgeGroup.adult,
      );
    });
  });
}
