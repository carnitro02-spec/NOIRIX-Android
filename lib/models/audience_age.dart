enum AudienceAgeGroup {
  child,
  teen,
  adult,
  unknown,
}

AudienceAgeGroup ageGroupForDateOfBirth(
  DateTime dateOfBirth, {
  DateTime? today,
}) {
  final currentDate = today ?? DateTime.now();
  var age = currentDate.year - dateOfBirth.year;
  final birthdayHasNotOccurred = currentDate.month < dateOfBirth.month ||
      (currentDate.month == dateOfBirth.month &&
          currentDate.day < dateOfBirth.day);
  if (birthdayHasNotOccurred) {
    age -= 1;
  }

  if (age < 13) return AudienceAgeGroup.child;
  if (age < 18) return AudienceAgeGroup.teen;
  return AudienceAgeGroup.adult;
}
