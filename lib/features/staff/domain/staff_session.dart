/// Who is using the Staff Module and for which café.
class StaffSession {
  const StaffSession({
    required this.uid,
    required this.displayName,
    required this.cafeId,
    required this.cafeName,
    this.email,
    this.isDemo = false,
  });

  final String uid;
  final String displayName;
  final String cafeId;
  final String cafeName;
  final String? email;

  /// True only for the development demo entry (no authentication).
  final bool isDemo;
}
