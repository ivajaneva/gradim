/// What a user may do in the app.
enum UserRole {
  /// Sees every project of the company.
  director,

  /// Sees only the projects they are a member of.
  engineer,
}

/// The signed-in user: name, role and company (a row of the profile table).
class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.companyId,
    this.phone,
  });

  /// Builds a [Profile] from a row of the profile table.
  Profile.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        fullName = json['full_name'] as String,
        role = UserRole.values.byName(json['role'] as String),
        companyId = json['company_id'] as String,
        phone = json['phone'] as String?;

  final String id;
  final String fullName;
  final UserRole role;
  final String companyId;
  final String? phone;

  bool get isDirector => role == UserRole.director;
}
