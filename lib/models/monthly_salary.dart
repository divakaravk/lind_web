class MonthlySalary {
  final String? id;
  final String employeeId;
  final String salaryMonth; // Stores as YYYY-MM-01
  final int totalWorkingDays;
  final int presentDays;
  final double calculatedSalary;
  final double advanceDeduction;
  final double finalSalary;
  final String status;
  final String? createdAt;
  final String? updatedAt;

  const MonthlySalary({
    this.id,
    required this.employeeId,
    required this.salaryMonth,
    required this.totalWorkingDays,
    required this.presentDays,
    required this.calculatedSalary,
    this.advanceDeduction = 0.0,
    required this.finalSalary,
    this.status = 'pending',
    this.createdAt,
    this.updatedAt,
  });

  factory MonthlySalary.fromJson(Map<String, dynamic> json) {
    return MonthlySalary(
      id: json['id'] as String?,
      employeeId: json['employee_id'] as String? ?? '',
      salaryMonth: json['salary_month'] as String? ?? '',
      totalWorkingDays: json['total_working_days'] as int? ?? 0,
      presentDays: json['present_days'] as int? ?? 0,
      calculatedSalary: (json['calculated_salary'] as num? ?? 0.0).toDouble(),
      advanceDeduction: (json['advance_deduction'] as num? ?? 0.0).toDouble(),
      finalSalary: (json['final_salary'] as num? ?? 0.0).toDouble(),
      status: json['status'] as String? ?? 'pending',
      createdAt: json['created_at'] as String?,
      updatedAt: json['updated_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'employee_id': employeeId,
      'salary_month': salaryMonth,
      'total_working_days': totalWorkingDays,
      'present_days': presentDays,
      'calculated_salary': calculatedSalary,
      'advance_deduction': advanceDeduction,
      'final_salary': finalSalary,
      'status': status,
    };
  }
}
