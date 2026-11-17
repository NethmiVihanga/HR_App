class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.employeeCode,
    required this.role,
    required this.status,
    this.emailVerified = true,
    this.employmentType = 'permanent',
    this.internshipEnd,
    this.joinDateConfirmed = true,
    this.avatarVersion,
    this.phone,
    this.department,
    this.designation,
    this.joinDate,
    this.basicSalary = 0,
    this.allowance = 0,
    this.createdAt,
    this.lastLoginAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String employeeCode;
  final String role; // 'employee' | 'admin'
  final String status; // 'pending' | 'active' | 'inactive'
  final bool emailVerified;

  /// 'permanent' (paid monthly) or 'intern' (unpaid, 6 months).
  final String employmentType;

  /// Last day of an internship ('YYYY-MM-DD'), null for permanent staff.
  final String? internshipEnd;

  /// False for employees who signed up before the app asked for their real
  /// join date; the app asks them once after they sign in.
  final bool joinDateConfirmed;

  /// Changes whenever the profile photo changes; null = no photo.
  final int? avatarVersion;
  final String? phone;
  final String? department;
  final String? designation;
  final String? joinDate;
  final double basicSalary;
  final double allowance;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  bool get isAdmin => role == 'admin';
  bool get isPending => status == 'pending';
  bool get isActive => status == 'active';
  bool get isIntern => employmentType == 'intern';

  /// Days left in the internship (negative once it has ended).
  int? get internshipDaysLeft {
    if (internshipEnd == null) return null;
    final end = DateTime.parse(internshipEnd!);
    final now = DateTime.now();
    return end.difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  String get employmentLabel => isIntern ? 'Intern' : 'Permanent';

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  String get initials => initialsOf(fullName);

  String get headline =>
      [designation, department].whereType<String>().join(' · ');

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    email: json['email'] as String,
    employeeCode: json['employeeCode'] as String? ?? '',
    role: json['role'] as String? ?? 'employee',
    status: json['status'] as String? ?? 'active',
    emailVerified: json['emailVerified'] as bool? ?? true,
    employmentType: json['employmentType'] as String? ?? 'permanent',
    internshipEnd: json['internshipEnd'] as String?,
    joinDateConfirmed: json['joinDateConfirmed'] as bool? ?? true,
    avatarVersion: (json['avatarVersion'] as num?)?.toInt(),
    phone: json['phone'] as String?,
    department: json['department'] as String?,
    designation: json['designation'] as String?,
    joinDate: json['joinDate'] as String?,
    basicSalary: (json['basicSalary'] as num?)?.toDouble() ?? 0,
    allowance: (json['allowance'] as num?)?.toDouble() ?? 0,
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    lastLoginAt: DateTime.tryParse(json['lastLoginAt'] as String? ?? ''),
  );
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}
