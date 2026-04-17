class UserProfile {
  final String id;
  final String? userName;
  final String? userEmail;
  final String? mobNumber;
  final bool? userActive;
  final String? userRole;
  final String? department; // optional; if not in DB, can be derived from role
  final String? panNo;
  final String? aadhaarNo;
  final String? address;
  final String? dob;
  final String? dateOfJoin;
  final String? createdAt;
  final String? updatedAt;

  const UserProfile({
    required this.id,
    this.userName,
    this.userEmail,
    this.mobNumber,
    this.userActive,
    this.userRole,
    this.department,
    this.panNo,
    this.aadhaarNo,
    this.address,
    this.dob,
    this.dateOfJoin,
    this.createdAt,
    this.updatedAt,
  });

  static UserProfile fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String? ?? '',
      userName: json['user_name'] as String?,
      userEmail: json['user_email'] as String?,
      mobNumber: json['mob_number'] as String?,
      userActive: json['user_active'] as bool?,
      userRole: json['user_role'] as String?,
      department: json['department'] as String? ?? json['user_role'] as String?,
      panNo: json['pan_no'] as String?,
      aadhaarNo: json['aadhaar_no'] as String?,
      address: json['address'] as String?,
      dob: json['dob'] as String?,
      dateOfJoin: json['date_of_join'] as String?,
      createdAt: json['created_at'] as String?,
      updatedAt: json['updated_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_name': userName,
      'user_email': userEmail,
      'mob_number': mobNumber,
      'user_active': userActive,
      'user_role': userRole,
      'pan_no': panNo,
      'aadhaar_no': aadhaarNo,
      'address': address,
      'dob': dob,
      'date_of_join': dateOfJoin,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
