import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env_config.dart';
import '../models/attendance_record.dart';
import '../models/day_salary.dart';
import '../models/day_salary_history.dart';
import '../models/leave_request.dart';
import '../models/monthly_salary.dart';
import '../models/salary_advance.dart';
import '../models/user_profile.dart';

class SupabaseService {
  static UserProfile? _currentUser;
  static UserProfile? get currentUser => _currentUser;

  static SupabaseClient get _client => Supabase.instance.client;

  /// Format DateTime to mobile app format: yyyy-MM-dd HH:mm:ss.SSSSSS+HH:mm (for attendance columns).
  static String formatLocalTimestamp(DateTime dt) {
    final offset = dt.timeZoneOffset;
    final offsetMin = offset.inMinutes;
    final sign = offsetMin >= 0 ? '+' : '-';
    final absMin = offsetMin.abs();
    final hours = (absMin ~/ 60).toString().padLeft(2, '0');
    final minutes = (absMin % 60).toString().padLeft(2, '0');
    final offsetStr = '$sign$hours:$minutes';
    final y = dt.year;
    final M = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    final frac = dt.microsecond.toString().padLeft(6, '0');
    return '$y-$M-$d $h:$min:$s.$frac$offsetStr';
  }

  /// Working hours from two timestamps (same rule as doc: >= 11.75 no lunch deduction, else -1h).
  static double workingHoursFromTimestamps(String? checkIn, String? checkOut) {
    if (checkIn == null || checkOut == null || checkIn.isEmpty || checkOut.isEmpty) return 0.0;
    try {
      final ci = DateTime.tryParse(checkIn);
      final co = DateTime.tryParse(checkOut);
      if (ci == null || co == null) return 0.0;
      final totalHours = co.difference(ci).inMinutes / 60.0;
      if (totalHours >= 11.75) return totalHours;
      if (totalHours > 0) return (totalHours - 1.0).clamp(0.0, double.infinity);
      return 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// Insert a new attendance row (for manual check-in/check-out when employee has no record that day).
  static Future<void> insertAttendance({
    required String userId,
    required String date,
    required String checkInTime,
    String? checkOutTime,
  }) async {
    final now = formatLocalTimestamp(DateTime.now());
    final body = <String, dynamic>{
      'user_id': userId,
      'date': date,
      'check_in_time': checkInTime,
      'check_in_time_local': checkInTime,
      'check_out_time': checkOutTime,
      'check_out_time_local': checkOutTime,
      'working_hours': checkOutTime != null && checkOutTime.isNotEmpty
          ? workingHoursFromTimestamps(checkInTime, checkOutTime)
          : 0.0,
      'status': 'present',
      'created_at': now,
      'updated_at': now,
    };
    await _client.from('attendance').insert(body);
  }

  /// Update attendance row: check-in and/or check-out and recalc working_hours, updated_at.
  static Future<void> updateAttendance(String id, String checkInTime, String? checkOutTime) async {
    final body = <String, dynamic>{
      'check_in_time': checkInTime,
      'check_in_time_local': checkInTime,
      'updated_at': formatLocalTimestamp(DateTime.now()),
    };
    if (checkOutTime != null && checkOutTime.isNotEmpty) {
      body['check_out_time'] = checkOutTime;
      body['check_out_time_local'] = checkOutTime;
      body['working_hours'] = workingHoursFromTimestamps(checkInTime, checkOutTime);
    } else {
      body['check_out_time'] = null;
      body['check_out_time_local'] = null;
      body['working_hours'] = 0.0;
    }
    await _client.from('attendance').update(body).eq('id', id);
  }

  static Future<void> init() async {
    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      anonKey: EnvConfig.supabaseAnonKey,
    );

    // No session management for custom auth, but we can try to retrieve 
    // a previously "simulated" session if needed. For now, we'll keep it simple.
  }

  /// Custom signIn: checks user_profiles for matching email and password.
  /// Also ensures the user is an admin if requested.
  static Future<UserProfile> signIn(String email, String password) async {
    final res = await _client
        .from('user_profiles')
        .select('*')
        .eq('user_email', email)
        .eq('password', password)
        .maybeSingle();

    if (res == null) {
      throw 'Invalid email or password.';
    }

    final profile = UserProfile.fromJson(Map<String, dynamic>.from(res as Map));
    
    if (profile.userRole?.toLowerCase() != 'admin') {
      throw 'Access denied. Administrator privileges required.';
    }

    if (profile.userActive == false) {
      throw 'User account is deactivated.';
    }

    _currentUser = profile;
    return profile;
  }

  static void signOut() {
    _currentUser = null;
  }

  /// Active users (employees)
  static Future<List<UserProfile>> getUsers({bool activeOnly = true}) async {
    final base = _client.from('user_profiles').select('id, user_name, user_email, mob_number, user_active, user_role');
    final query = activeOnly ? base.eq('user_active', true) : base;
    final res = await query.order('user_name');
    return (res as List).map((e) => UserProfile.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Attendance for a specific date
  static Future<List<AttendanceRecord>> getAttendanceForDate(String dateStr) async {
    final res = await _client
        .from('attendance')
        .select('id, user_id, date, check_in_time, check_out_time, check_in_time_local, check_out_time_local, working_hours, status, check_in_location')
        .eq('date', dateStr);
    return (res as List).map((e) => AttendanceRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Attendance for all users in a date range (for department attendance list)
  static Future<List<AttendanceRecord>> getAttendanceForDateRange(String startDate, String endDate) async {
    final res = await _client
        .from('attendance')
        .select('id, user_id, date, check_in_time, check_out_time, check_in_time_local, check_out_time_local, working_hours, status, check_in_location')
        .gte('date', startDate)
        .lte('date', endDate)
        .order('date');
    return (res as List).map((e) => AttendanceRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Attendance for one user in a date range (for calendar)
  static Future<List<AttendanceRecord>> getAttendanceForUserInRange(String userId, String startDate, String endDate) async {
    final res = await _client
        .from('attendance')
        .select('id, user_id, date, check_in_time, check_out_time, check_in_time_local, check_out_time_local, working_hours, status, check_in_location')
        .eq('user_id', userId)
        .gte('date', startDate)
        .lte('date', endDate)
        .order('date');
    return (res as List).map((e) => AttendanceRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Leave for one user overlapping a date range (returns list; approved leave used for calendar)
  static Future<List<LeaveRequest>> getLeaveForUserInRange(String userId, String startDate, String endDate) async {
    final res = await _client
        .from('leave')
        .select('id, user_id, leave_type, start_date, end_date, reason, status')
        .eq('user_id', userId)
        .lte('start_date', endDate)
        .gte('end_date', startDate)
        .eq('status', 'approved');
    return (res as List).map((e) => LeaveRequest.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Leave requests (e.g. overlapping a date). Use status: 'pending' to get all pending (no date filter).
  static Future<List<LeaveRequest>> getLeaveRequests({String? dateStr, String? userId, String? status}) async {
    var query = _client.from('leave').select('*, user_profiles!inner(user_name, user_email, mob_number)');
    if (dateStr != null) {
      query = query.lte('start_date', dateStr).gte('end_date', dateStr);
    }
    if (userId != null) {
      query = query.eq('user_id', userId);
    }
    if (status != null) {
      query = query.eq('status', status);
    }
    final res = await query.order('created_at', ascending: false);
    return (res as List).map((e) => LeaveRequest.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Create leave via RPC
  static Future<void> insertLeaveRequest({
    required String userId,
    required String leaveType,
    required String startDate,
    required String endDate,
    String? reason,
    String status = 'pending',
  }) async {
    await _client.rpc('insert_leave_request', params: {
      'p_user_id': userId,
      'p_leave_type': leaveType,
      'p_start_date': startDate,
      'p_end_date': endDate,
      'p_reason': reason ?? '',
      'p_status': status,
    });
  }

  /// Update leave status
  static Future<void> updateLeaveStatus(String leaveId, String status) async {
    await _client.from('leave').update({'status': status, 'updated_at': DateTime.now().toIso8601String()}).eq('id', leaveId);
  }

  /// Salary advances — fetches without join (no FK required); looks up names from user_profiles.
  static Future<List<SalaryAdvance>> getSalaryAdvances({String? employeeId, String? monthStart, String? monthEnd}) async {
    var query = _client.from('salary_advances').select('*');
    if (employeeId != null) query = query.eq('employee_id', employeeId);
    if (monthStart != null) query = query.gte('request_date', monthStart);
    if (monthEnd != null) query = query.lte('request_date', monthEnd);
    final res = await query.order('request_date', ascending: false);
    final list = (res as List).map((e) => SalaryAdvance.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    if (list.isEmpty) return list;
    final users = await getUsers(activeOnly: false);
    final nameById = { for (final u in users) u.id: u.userName ?? u.userEmail ?? u.id };
    return list.map((a) => SalaryAdvance(
      id: a.id,
      employeeId: a.employeeId,
      amount: a.amount,
      requestDate: a.requestDate,
      status: a.status,
      reason: a.reason,
      employeeName: nameById[a.employeeId],
    )).toList();
  }

  static Future<void> insertSalaryAdvance({
    required String employeeId,
    required double amount,
    required String requestDate,
    String status = 'approved',
    String? reason,
  }) async {
    await _client.from('salary_advances').insert({
      'employee_id': employeeId,
      'amount': amount,
      'request_date': requestDate,
      'status': status,
      'reason': reason,
    });
  }

  // --- New Salary Management Methods ---
  
  /// Get current day salary for an employee.
  static Future<DaySalary?> getEmployeeDaySalary(String userId) async {
    final res = await _client
        .from('employee_salary')
        .select('*')
        .eq('employee_id', userId)
        .maybeSingle();
    if (res == null) return null;
    return DaySalary.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Get day salary history for an employee.
  static Future<List<DaySalaryHistory>> getEmployeeDaySalaryHistory(String userId) async {
    final res = await _client
        .from('salary_history')
        .select('*')
        .eq('employee_id', userId)
        .order('changed_at', ascending: false);
    return (res as List).map((e) => DaySalaryHistory.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Update day salary: upserts current and logs to history.
  static Future<void> updateDaySalary({
    required String userId,
    required double newRate,
    double oldRate = 0.0,
    required String effectiveFrom,
  }) async {
    // 1. Update current salary
    await _client.from('employee_salary').upsert({
      'employee_id': userId,
      'daily_salary': newRate,
      'effective_from': effectiveFrom,
      'updated_at': DateTime.now().toIso8601String(),
    });

    // 2. Insert into history
    await _client.from('salary_history').insert({
      'employee_id': userId,
      'old_daily_salary': oldRate,
      'new_daily_salary': newRate,
      'effective_from': effectiveFrom,
    });
  }

  /// Get approved advances that are 'pending'.
  static Future<List<SalaryAdvance>> getSalaryAdvancesForDeduction(String employeeId) async {
    final res = await _client
        .from('salary_advances')
        .select('*')
        .eq('employee_id', employeeId)
        .eq('status', 'approved')
        .eq('deduction_status', 'pending')
        .order('request_date', ascending: false);
    
    return (res as List).map((e) => SalaryAdvance.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Submit a monthly salary and handle advance deductions.
  static Future<void> submitMonthlySalary(MonthlySalary salary, List<String> deductedAdvanceIds) async {
    // 1. Insert/Update monthly salary
    final res = await _client.from('monthly_salary').upsert(salary.toJson()).select('id').single();
    final salaryId = res['id'] as String;

    // 2. Update advance status if any
    if (deductedAdvanceIds.isNotEmpty) {
      await _client.from('salary_advances').update({
        'deduction_status': 'deducted',
        'deducted_in_salary_id': salaryId,
      }).filter('id', 'in', '(${deductedAdvanceIds.join(',')})');
    }
  }

  /// Get past monthly salaries for an employee.
  static Future<List<MonthlySalary>> getMonthlySalaries(String employeeId) async {
    final res = await _client
        .from('monthly_salary')
        .select('*')
        .eq('employee_id', employeeId)
        .order('salary_month', ascending: false);
    return (res as List).map((e) => MonthlySalary.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Check if a user with this email already exists.
  static Future<bool> checkEmailExists(String userEmail) async {
    final res = await _client
        .from('user_profiles')
        .select('user_email')
        .eq('user_email', userEmail);
    return (res as List).isNotEmpty;
  }

  /// Check if another user (excluding [excludeUserId]) has this email.
  static Future<bool> checkEmailExistsForOtherUser(String excludeUserId, String userEmail) async {
    final res = await _client
        .from('user_profiles')
        .select('id')
        .eq('user_email', userEmail)
        .neq('id', excludeUserId);
    return (res as List).isNotEmpty;
  }

  /// Create a new employee (user_profile). Returns the created row id.
  /// Optional [avatarUrl] can be set after uploading to Storage.
  static Future<String> createEmployee({
    required String id,
    required String userName,
    required String userEmail,
    required String password,
    String userRole = 'user',
    bool userActive = true,
    String? mobNumber,
    String? panNo,
    String? aadhaarNo,
    String? address,
    String? dob,
    String? dateOfJoin,
    String? avatarUrl,
  }) async {
    final now = DateTime.now().toIso8601String();
    final body = <String, dynamic>{
      'id': id,
      'user_name': userName,
      'user_email': userEmail,
      'password': password,
      'user_role': userRole,
      'user_active': userActive,
      'created_at': now,
      'updated_at': now,
    };
    if (mobNumber != null && mobNumber.isNotEmpty) body['mob_number'] = mobNumber;
    if (panNo != null && panNo.isNotEmpty) body['pan_no'] = panNo;
    if (aadhaarNo != null && aadhaarNo.isNotEmpty) body['aadhaar_no'] = aadhaarNo;
    if (address != null && address.isNotEmpty) body['address'] = address;
    if (dob != null && dob.isNotEmpty) body['dob'] = dob;
    if (dateOfJoin != null && dateOfJoin.isNotEmpty) body['date_of_join'] = dateOfJoin;
    if (avatarUrl != null && avatarUrl.isNotEmpty) body['avatar_url'] = avatarUrl;

    await _client.from('user_profiles').insert(body);
    return id;
  }

  /// Upload employee avatar to Storage bucket [avatars]. Path: [userId]/[fileName].
  /// Returns public URL or null on failure.
  static Future<String?> uploadEmployeeAvatar(String userId, List<int> fileBytes, String fileName) async {
    try {
      final path = '$userId/$fileName';
      await _client.storage.from('avatars').uploadBinary(
            path,
            Uint8List.fromList(fileBytes),
            fileOptions: const FileOptions(upsert: true),
          );
      final url = _client.storage.from('avatars').getPublicUrl(path);
      return url;
    } catch (_) {
      return null;
    }
  }

  /// List all employees (user_profiles), newest first. For admin list/edit/delete.
  static Future<List<UserProfile>> listAllEmployees({bool? activeOnly}) async {
    var query = _client.from('user_profiles').select('*');
    if (activeOnly != null) {
      query = query.eq('user_active', activeOnly);
    }
    final res = await query.order('created_at', ascending: false);
    return (res as List).map((e) => UserProfile.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Get a single employee by id (full profile for edit).
  static Future<UserProfile?> getEmployeeById(String id) async {
    final res = await _client.from('user_profiles').select('*').eq('id', id).maybeSingle();
    if (res == null) return null;
    return UserProfile.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Activate or deactivate an employee.
  static Future<void> setEmployeeActive(String userId, bool active) async {
    await _client.from('user_profiles').update({'user_active': active, 'updated_at': DateTime.now().toIso8601String()}).eq('id', userId);
  }

  /// Update employee profile. Pass [password] only when changing it.
  static Future<void> updateEmployee({
    required String userId,
    required String userName,
    required String userEmail,
    required String userRole,
    required bool userActive,
    String? mobNumber,
    String? panNo,
    String? aadhaarNo,
    String? address,
    String? dob,
    String? dateOfJoin,
    String? password,
  }) async {
    final body = <String, dynamic>{
      'user_name': userName,
      'user_email': userEmail,
      'user_role': userRole,
      'user_active': userActive,
      'updated_at': DateTime.now().toIso8601String(),
      'pan_no': panNo,
      'aadhaar_no': aadhaarNo,
      'address': address,
      'dob': dob,
      'date_of_join': dateOfJoin,
      'mob_number': mobNumber,
    };
    if (password != null && password.isNotEmpty) body['password'] = password;
    await _client.from('user_profiles').update(body).eq('id', userId);
  }

  /// Delete an employee by id.
  static Future<void> deleteEmployee(String userId) async {
    await _client.from('user_profiles').delete().match({'id': userId});
  }
}
