class AttendanceRecord {
  final String id;
  final String userId;
  final String date;
  final String? checkInTime;
  final String? checkOutTime;
  final String? checkInTimeLocal;
  final String? checkOutTimeLocal;
  final double? workingHours;
  final String? status;
  final String? checkInLocation;

  const AttendanceRecord({
    required this.id,
    required this.userId,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    this.checkInTimeLocal,
    this.checkOutTimeLocal,
    this.workingHours,
    this.status,
    this.checkInLocation,
  });

  /// Prefer local for display/calculation; fallback to UTC.
  String? get effectiveCheckIn => (checkInTimeLocal != null && checkInTimeLocal!.isNotEmpty) ? checkInTimeLocal : checkInTime;
  String? get effectiveCheckOut => (checkOutTimeLocal != null && checkOutTimeLocal!.isNotEmpty) ? checkOutTimeLocal : checkOutTime;

  static AttendanceRecord fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      date: json['date'] as String? ?? '',
      checkInTime: json['check_in_time'] as String?,
      checkOutTime: json['check_out_time'] as String?,
      checkInTimeLocal: json['check_in_time_local'] as String?,
      checkOutTimeLocal: json['check_out_time_local'] as String?,
      workingHours: (json['working_hours'] as num?)?.toDouble(),
      status: json['status'] as String?,
      checkInLocation: json['check_in_location'] as String?,
    );
  }
}
