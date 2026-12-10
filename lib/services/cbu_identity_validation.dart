bool isValidCbuStudentSin(String value) {
  return RegExp(r'^(19|2[0-7])[0-9]{6}$').hasMatch(value.trim());
}

int? cbuStudentAcademicYear(String value, {int? currentYear}) {
  final normalized = value.trim();
  if (!isValidCbuStudentSin(normalized)) return null;
  final intakeYear = 2000 + int.parse(normalized.substring(0, 2));
  final year = currentYear ?? DateTime.now().year;
  if (intakeYear > year + 1) return null;
  return (year - intakeYear + 1).clamp(1, 10);
}