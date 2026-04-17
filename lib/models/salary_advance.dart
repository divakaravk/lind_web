class SalaryAdvance {
  final String id;
  final String employeeId;
  final double amount;
  final String requestDate;
  final String status;
  final String? reason;
  final String deductionStatus; // 'pending', 'deducted'
  final String? deductedInSalaryId;
  final String? employeeName;

  const SalaryAdvance({
    required this.id,
    required this.employeeId,
    required this.amount,
    required this.requestDate,
    required this.status,
    this.reason,
    this.deductionStatus = 'pending',
    this.deductedInSalaryId,
    this.employeeName,
  });

  static SalaryAdvance fromJson(Map<String, dynamic> json) {
    final profiles = json['user_profiles'];
    String? name;
    if (profiles is Map) {
      name = profiles['user_name'] as String?;
    } else if (profiles is List &&
        profiles.isNotEmpty &&
        profiles.first is Map) {
      name = (profiles.first as Map)['user_name'] as String?;
    }
    return SalaryAdvance(
      id: json['id'] as String? ?? '',
      employeeId: json['employee_id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      requestDate: json['request_date'] as String? ?? '',
      status: json['status'] as String? ?? 'approved',
      reason: json['reason'] as String?,
      deductionStatus: json['deduction_status'] as String? ?? 'pending',
      deductedInSalaryId: json['deducted_in_salary_id'] as String?,
      employeeName: name,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_id': employeeId,
      'amount': amount,
      'request_date': requestDate,
      'status': status,
      'reason': reason,
      'deduction_status': deductionStatus,
      'deducted_in_salary_id': deductedInSalaryId,
    };
  }
}
