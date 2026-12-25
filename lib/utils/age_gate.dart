/// The youngest age that can use the app. The backend has the same number
/// (User::MINIMUM_AGE in app/Models/User.php) and refuses a younger birth
/// date at sign-up: change both together.
///
/// 16 is the highest age of digital consent in the EU, so nobody needs a
/// parent's permission for their health data or for ads.
const int minimumAge = 16;

/// The latest birth date that is old enough today.
DateTime latestAllowedBirthDate([DateTime? now]) {
  final today = now ?? DateTime.now();
  return DateTime(today.year - minimumAge, today.month, today.day);
}

/// Whether someone born on [birthDate] is at least [minimumAge].
bool isOldEnough(DateTime birthDate, [DateTime? now]) {
  final day = DateTime(birthDate.year, birthDate.month, birthDate.day);
  return !day.isAfter(latestAllowedBirthDate(now));
}
