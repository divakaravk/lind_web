class DaySalaryHistory {
  final String id;
  final String employeeId;
  final double? oldDailySalary;
  final double newDailySalary;
  final String effectiveFrom;
  final String? changedAt;

  const DaySalaryHistory({
    required this.id,
    required this.employeeId,
    this.oldDailySalary,
    required this.newDailySalary,
    required this.effectiveFrom,
    this.changedAt,
  });

  factory DaySalaryHistory.fromJson(Map<String, dynamic> json) {
    return DaySalaryHistory(
      id: json['id'] as String? ?? '',
      employeeId: json['employee_id'] as String? ?? '',
      oldDailySalary: (json['old_daily_salary'] as num?)?.toDouble(),
      newDailySalary: (json['new_daily_salary'] as num? ?? 0.0).toDouble(),
      effectiveFrom: json['effective_from'] as String? ?? '',
      changedAt: json['changed_at'] as String?,
    );
  }
}
