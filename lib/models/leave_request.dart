class LeaveRequest {
  final String id;
  final String userId;
  final String leaveType;
  final String startDate;
  final String endDate;
  final String? reason;
  final String status;
  final String? userName;
  final String? userEmail;

  const LeaveRequest({
    required this.id,
    required this.userId,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    this.reason,
    required this.status,
    this.userName,
    this.userEmail,
  });

  static LeaveRequest fromJson(Map<String, dynamic> json) {
    final profiles = json['user_profiles'];
    Map<String, dynamic>? p;
    if (profiles is Map) {
      p = Map<String, dynamic>.from(profiles);
    } else if (profiles is List && profiles.isNotEmpty && profiles.first is Map) {
      p = Map<String, dynamic>.from(profiles.first as Map);
    }
    return LeaveRequest(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      leaveType: json['leave_type'] as String? ?? '',
      startDate: json['start_date'] as String? ?? '',
      endDate: json['end_date'] as String? ?? '',
      reason: json['reason'] as String?,
      status: json['status'] as String? ?? 'pending',
      userName: p?['user_name'] as String?,
      userEmail: p?['user_email'] as String?,
    );
  }
}
