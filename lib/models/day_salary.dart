class DaySalary {
  final String id;
  final String employeeId;
  final double dailySalary;
  final String effectiveFrom;
  final String? createdAt;
  final String? updatedAt;

  const DaySalary({
    required this.id,
    required this.employeeId,
    required this.dailySalary,
    required this.effectiveFrom,
    this.createdAt,
    this.updatedAt,
  });

  factory DaySalary.fromJson(Map<String, dynamic> json) {
    return DaySalary(
      id: json['id'] as String? ?? '',
      employeeId: json['employee_id'] as String? ?? '',
      dailySalary: (json['daily_salary'] as num? ?? 0.0).toDouble(),
      effectiveFrom: json['effective_from'] as String? ?? '',
      createdAt: json['created_at'] as String?,
      updatedAt: json['updated_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_id': employeeId,
      'daily_salary': dailySalary,
      'effective_from': effectiveFrom,
    };
  }
}
