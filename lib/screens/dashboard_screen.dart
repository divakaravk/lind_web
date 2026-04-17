import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/attendance_record.dart';
import '../models/leave_request.dart';
import '../models/user_profile.dart';
import '../services/supabase_service.dart';

// Professional palette (aligned with app theme)
const _kFontFamily = 'Inter';
const _kPrimary = Color(0xFF0F172A);
const _kAccent = Color(0xFF2563EB);
const _kAccentLight = Color(0xFFEFF6FF);
const _kSurface = Color(0xFFFFFFFF);
const _kCardBg = Color(0xFFFFFFFF);
const _kOnSurfaceVariant = Color(0xFF64748B);
const _kWarning = Color(0xFFD97706);
const _kBorder = Color(0xFFE2E8F0);

// Calendar status colors (top-notch contrast)
const _kLeaveBg = Color(0xFFFEF9C3); // Light yellow
const _kLeaveText = Color(0xFFA16207);
const _kAbsentBg = Color(0xFFFEE2E2); // Light red
const _kAbsentText = Color(0xFFB91C1C);
const _kPresentBg = Color(0xFFDCFCE7); // Light green
const _kPresentText = Color(0xFF166534);
const _kSkeleton = Color(0xFFF1F5F9);
const _kSurfaceSubtle = Color(0xFFF8FAFC);

/// Dashboard: left = Attendance chart, Backlog, Add profile; right = Departments + Today check-in by department.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<UserProfile> _users = [];

  /// Attendance for the start–end date range in the "Select Department" card.
  List<AttendanceRecord> _attendanceForDateRange = [];
  DateTime _selectedStartDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  DateTime _selectedEndDate = DateTime(
    DateTime.now().year,
    DateTime.now().month + 1,
    0,
  );

  List<AttendanceRecord> get _attendanceForDateRangeSafe {
    try {
      return List<AttendanceRecord>.from(_attendanceForDateRange);
    } catch (_) {
      return const [];
    }
  }

  bool _loadingRangeAttendance = false;
  bool _loading = true;
  String _error = '';

  // Attendance calendar
  String? _calendarUserId;
  late DateTime _calendarMonth;
  DateTime? _selectedCalendarDate;
  Map<String, AttendanceRecord> _calendarAttendance = {};

  /// Previous month attendance for the same selected employee (for backlog comparison).
  Map<String, AttendanceRecord> _prevMonthAttendance = {};
  Set<String> _calendarLeaveDates = {};
  bool _calendarLoading = false;
  int _totalCheckIn = 0;
  int _totalCheckOut = 0;
  int _totalLeaveDays = 0;
  double _totalWorkingHoursCalendar = 0;

  @override
  void initState() {
    _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
    _selectedCalendarDate = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final users = await SupabaseService.getUsers();
      setState(() {
        _users = users;
        _loading = false;
        _error = '';
        if (_calendarUserId == null && users.isNotEmpty)
          _calendarUserId = users.first.id;
      });
      if (_calendarUserId != null) _loadCalendarData();
      await _loadAttendanceForDateRange();
    } catch (e) {
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  /// Load attendance for the calendar-selected employee only, for the selected start–end range.
  Future<void> _loadAttendanceForDateRange() async {
    final userId = _calendarUserId;
    setState(() => _loadingRangeAttendance = true);
    try {
      if (userId == null) {
        if (!mounted) return;
        setState(() {
          _attendanceForDateRange = [];
          _loadingRangeAttendance = false;
        });
        return;
      }
      final startStr = DateFormat('yyyy-MM-dd').format(_selectedStartDate);
      final endStr = DateFormat('yyyy-MM-dd').format(_selectedEndDate);
      final list = await SupabaseService.getAttendanceForUserInRange(
        userId,
        startStr,
        endStr,
      );
      if (!mounted) return;
      setState(() {
        _attendanceForDateRange = list;
        _loadingRangeAttendance = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _attendanceForDateRange = [];
        _loadingRangeAttendance = false;
      });
    }
  }

  Future<void> _loadCalendarData() async {
    final userId = _calendarUserId;
    if (userId == null) return;
    setState(() => _calendarLoading = true);
    try {
      final start = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
      final end = DateTime(_calendarMonth.year, _calendarMonth.month + 1, 0);
      final startStr = DateFormat('yyyy-MM-dd').format(start);
      final endStr = DateFormat('yyyy-MM-dd').format(end);
      final prevStart = DateTime(
        _calendarMonth.year,
        _calendarMonth.month - 1,
        1,
      );
      final prevEnd = DateTime(_calendarMonth.year, _calendarMonth.month, 0);
      final prevStartStr = DateFormat('yyyy-MM-dd').format(prevStart);
      final prevEndStr = DateFormat('yyyy-MM-dd').format(prevEnd);
      final results = await Future.wait([
        SupabaseService.getAttendanceForUserInRange(userId, startStr, endStr),
        SupabaseService.getLeaveForUserInRange(userId, startStr, endStr),
        SupabaseService.getAttendanceForUserInRange(
          userId,
          prevStartStr,
          prevEndStr,
        ),
      ]);
      final attendance = results[0] as List<AttendanceRecord>;
      final leaveList = results[1] as List<LeaveRequest>;
      final prevAttendance = results[2] as List<AttendanceRecord>;
      final leaveDates = <String>{};
      for (final l in leaveList) {
        final s = DateTime.parse(l.startDate);
        final e = DateTime.parse(l.endDate);
        for (var d = s; !d.isAfter(e); d = d.add(const Duration(days: 1))) {
          if (d.year == start.year && d.month == start.month)
            leaveDates.add(DateFormat('yyyy-MM-dd').format(d));
        }
      }
      final byDate = <String, AttendanceRecord>{};
      var checkInCount = 0;
      var checkOutCount = 0;
      var totalHours = 0.0;
      for (final a in attendance) {
        final dateKey = _normalizeDateKey(a.date);
        byDate[dateKey] = a;
        checkInCount++;
        if (a.checkOutTimeLocal != null && a.checkOutTimeLocal!.isNotEmpty)
          checkOutCount++;
        totalHours += double.tryParse(_workingHoursForRecord(a)) ?? 0;
      }
      final prevByDate = <String, AttendanceRecord>{};
      for (final a in prevAttendance) {
        prevByDate[_normalizeDateKey(a.date)] = a;
      }
      if (!mounted) return;
      setState(() {
        _calendarAttendance = byDate;
        _prevMonthAttendance = prevByDate;
        _calendarLeaveDates = leaveDates;
        _totalCheckIn = checkInCount;
        _totalCheckOut = checkOutCount;
        _totalLeaveDays = leaveDates.length;
        _totalWorkingHoursCalendar = totalHours;
        _calendarLoading = false;
      });
    } catch (e) {
      setState(() {
        _calendarAttendance = {};
        _prevMonthAttendance = {};
        _calendarLeaveDates = {};
        _totalCheckIn = 0;
        _totalCheckOut = 0;
        _totalLeaveDays = 0;
        _totalWorkingHoursCalendar = 0;
        _calendarLoading = false;
      });
    }
  }

  UserProfile? _selectedCalendarUser() {
    if (_calendarUserId == null) return null;
    try {
      return _users.firstWhere((u) => u.id == _calendarUserId);
    } catch (_) {
      return null;
    }
  }

  /// Format time for display in Indian 12-hour format (e.g. "09:30 AM"). Converts UTC to local.
  /// Input: ISO timestamp (UTC or local) or time string. Returns "N/A" if null/empty or unparseable.
  String _formatTimeForDisplay(String? isoOrTime) {
    if (isoOrTime == null || isoOrTime.trim().isEmpty) return 'N/A';
    try {
      final dt = DateTime.tryParse(isoOrTime);
      if (dt != null) {
        final local = dt.isUtc ? dt.toLocal() : dt;
        return DateFormat('hh:mm a').format(local);
      }
      return isoOrTime;
    } catch (_) {
      return isoOrTime;
    }
  }

  /// Working hours: recalc from check-in/check-out (same as doc). Prefer local timestamps.
  /// Rules: duration = checkOut - checkIn; if >= 11.75h no lunch deduction; else subtract 1h; clamp >= 0. Display "X.XX".
  String _calculateWorkingHours(String? checkInTime, String? checkOutTime) {
    if (checkInTime == null ||
        checkOutTime == null ||
        checkInTime.isEmpty ||
        checkOutTime.isEmpty)
      return '0.00';
    try {
      final checkIn = DateTime.tryParse(checkInTime);
      final checkOut = DateTime.tryParse(checkOutTime);
      if (checkIn == null || checkOut == null) return '0.00';
      final duration = checkOut.difference(checkIn);
      final totalHours = duration.inMinutes / 60.0;

      double workingHours;
      if (totalHours >= 11.75) {
        workingHours = totalHours;
      } else if (totalHours > 0) {
        workingHours = totalHours - 1.0;
      } else {
        workingHours = 0.0;
      }
      workingHours = workingHours < 0 ? 0.0 : workingHours;
      return workingHours.toStringAsFixed(2);
    } catch (e) {
      return '0.00';
    }
  }

  /// Working hours for one record: use effective check-in/check-out (local preferred), recalculate per doc.
  String _workingHoursForRecord(AttendanceRecord att) {
    final ci = att.effectiveCheckIn;
    final co = att.effectiveCheckOut;
    if (ci == null || co == null || ci.isEmpty || co.isEmpty) return '0.00';
    return _calculateWorkingHours(ci, co);
  }

  /// Normalize date string to yyyy-MM-dd for consistent map keys (handles API returning date with time).
  String _normalizeDateKey(String dateStr) {
    if (dateStr.length >= 10) return dateStr.substring(0, 10);
    return dateStr;
  }

  /// Whether [dateStr] (yyyy-MM-dd) is a Sunday (weekday == 7).
  bool _isSunday(String dateStr) {
    final d = DateTime.tryParse(dateStr);
    return d != null && d.weekday == DateTime.sunday;
  }

  /// From [attendance] map: total hours, Sunday-only hours, and count of Sundays worked.
  /// Handles null/undefined (e.g. Flutter web before state init) by returning zeros.
  ({double totalHours, double sundayHours, int sundayWorked})
  _statsFromAttendance(Map<String, AttendanceRecord>? attendance) {
    final map = attendance ?? <String, AttendanceRecord>{};
    var totalHours = 0.0;
    var sundayHours = 0.0;
    var sundayWorked = 0;
    for (final e in map.entries) {
      final h = double.tryParse(_workingHoursForRecord(e.value)) ?? 0.0;
      totalHours += h;
      if (_isSunday(e.key)) {
        sundayHours += h;
        if (h > 0) sundayWorked++;
      }
    }
    return (
      totalHours: totalHours,
      sundayHours: sundayHours,
      sundayWorked: sundayWorked,
    );
  }

  @override
  Widget build(BuildContext context) {
    const maxW = 1720.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxW),
              child: _error.isNotEmpty
                  ? _errorWidget()
                  : _loading
                  ? _skeletonLayout(context)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _header(context),
                        const SizedBox(height: 32),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 5,
                                child: SingleChildScrollView(
                                  child: _leftColumn(context),
                                ),
                              ),
                              const SizedBox(width: 32),
                              Expanded(
                                flex: 5,
                                child: LayoutBuilder(
                                  builder: (context, c) =>
                                      _selectDepartmentCard(
                                        context,
                                        c.maxHeight,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _skeletonLayout(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(context),
          const SizedBox(height: 32),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _skeletonCard(height: 340),
                    const SizedBox(height: 24),
                    _skeletonCard(height: 280),
                    const SizedBox(height: 24),
                    _skeletonCard(height: 160),
                  ],
                ),
              ),
              const SizedBox(width: 32),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _skeletonCard(height: 220),
                    const SizedBox(height: 24),
                    _skeletonCard(height: 420),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _skeletonCard({required double height}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kBorder),
        boxShadow: kCardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 24,
              width: 180,
              margin: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              decoration: BoxDecoration(
                color: _kSkeleton,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: _kSkeleton,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _kSkeleton,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorWidget() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kBorder),
        boxShadow: kCardShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: Colors.red.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            _error,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: _kFontFamily,
              color: _kOnSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  static const List<BoxShadow> kCardShadow = [
    BoxShadow(color: Color(0x080F172A), blurRadius: 40, offset: Offset(0, 16)),
    BoxShadow(color: Color(0x040F172A), blurRadius: 12, offset: Offset(0, 4)),
  ];

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_kAccent, Color(0xFF3B82F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: _kAccent.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: _kAccent.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.dashboard_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: _kPrimary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Overview of your attendance and activities.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _kOnSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Date badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
              border: Border.all(color: _kBorder.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 18,
                  color: _kAccent,
                ),
                const SizedBox(width: 10),
                Text(
                  DateFormat('MMMM d, yyyy').format(DateTime.now()),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: _kPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          // Shift badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _kAccentLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kAccent.withValues(alpha: 0.15)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _kAccent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'First Shift',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: _kAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '9:00 AM – 5:00 PM',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _kAccent.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          // Profile
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
              border: Border.all(color: _kBorder.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 20,
                  backgroundColor: _kAccent,
                  child: Text(
                    'A',
                    style: TextStyle(
                      fontFamily: _kFontFamily,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Admin',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: _kPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: _kSurfaceSubtle,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: _kOnSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _leftColumn(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _attendanceStatusCard(context),
        const SizedBox(height: 24),
        _backlogCard(context),
        const SizedBox(height: 24),
        _addNewProfileCard(context),
      ],
    );
  }

  Widget _attendanceStatusCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _kBorder.withValues(alpha: 0.6)),
        boxShadow: kCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, color: _kAccent, size: 24),
              const SizedBox(width: 8),
              Text(
                'Attendance Calendar',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: _kPrimary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Employee filter + Date filter
          Row(
            children: [
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String>(
                  value: _users.isEmpty
                      ? null
                      : (_calendarUserId ?? _users.first.id),
                  decoration: InputDecoration(
                    labelText: 'Employee',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: _users.isEmpty
                      ? [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('No employees'),
                          ),
                        ]
                      : _users
                            .map(
                              (u) => DropdownMenuItem(
                                value: u.id,
                                child: Text(
                                  u.userName ?? u.userEmail ?? u.id,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                  onChanged: _users.isEmpty
                      ? null
                      : (v) {
                          setState(() {
                            _calendarUserId = v ?? _users.first.id;
                            _loadCalendarData();
                            _loadAttendanceForDateRange();
                          });
                        },
                ),
              ),
              const SizedBox(width: 20),
              Text(
                DateFormat('MMMM yyyy').format(_calendarMonth),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(color: _kPrimary),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () {
                  setState(() {
                    _calendarMonth = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month - 1,
                    );
                    _selectedStartDate = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month,
                      1,
                    );
                    _selectedEndDate = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month + 1,
                      0,
                    );
                    _loadCalendarData();
                    _loadAttendanceForDateRange();
                  });
                },
                style: IconButton.styleFrom(backgroundColor: _kSurface),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () {
                  setState(() {
                    _calendarMonth = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month + 1,
                    );
                    _selectedStartDate = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month,
                      1,
                    );
                    _selectedEndDate = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month + 1,
                      0,
                    );
                    _loadCalendarData();
                    _loadAttendanceForDateRange();
                  });
                },
                style: IconButton.styleFrom(backgroundColor: _kSurface),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Calendar grid (lazy: show skeleton grid while loading)
          if (_calendarLoading)
            _skeletonCalendarGrid(context)
          else
            _buildCalendarGrid(context),
          const SizedBox(height: 16),
          _buildCalendarLegend(context),
          const SizedBox(height: 20),
          _buildCalendarTotals(context),
        ],
      ),
    );
  }

  Widget _skeletonCalendarGrid(BuildContext context) {
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(1),
        1: FlexColumnWidth(1),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(1),
        4: FlexColumnWidth(1),
        5: FlexColumnWidth(1),
        6: FlexColumnWidth(1),
      },
      border: TableBorder.symmetric(inside: BorderSide(color: _kBorder)),
      children: [
        TableRow(
          decoration: BoxDecoration(color: _kSkeleton),
          children: List.generate(7, (_) => const SizedBox(height: 40)),
        ),
        ...List.generate(
          5,
          (_) => TableRow(
            children: List.generate(
              7,
              (_) => Container(
                margin: const EdgeInsets.all(4),
                height: 44,
                decoration: BoxDecoration(
                  color: _kSkeleton,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Whether the date is a weekday (Mon–Fri) for absence logic.
  bool _isWeekday(DateTime d) {
    return d.weekday >= DateTime.monday && d.weekday <= DateTime.friday;
  }

  Widget _buildCalendarGrid(BuildContext context) {
    final start = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final end = DateTime(_calendarMonth.year, _calendarMonth.month + 1, 0);
    final startWeekday = start.weekday; // 1=Mon .. 7=Sun
    final daysInMonth = end.day;
    final today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );

    // Leading empty cells (Mon = 1, so offset = startWeekday - 1)
    final leadingEmpty = startWeekday - 1;
    final prevMonth = DateTime(_calendarMonth.year, _calendarMonth.month - 1);
    final daysInPrev = DateTime(prevMonth.year, prevMonth.month + 1, 0).day;
    final totalCells = leadingEmpty + daysInMonth;
    final trailingEmpty = totalCells % 7 == 0 ? 0 : 7 - (totalCells % 7);
    final totalRows = (leadingEmpty + daysInMonth + trailingEmpty) ~/ 7;

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(1),
        1: FlexColumnWidth(1),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(1),
        4: FlexColumnWidth(1),
        5: FlexColumnWidth(1),
        6: FlexColumnWidth(1),
      },
      border: TableBorder.symmetric(inside: BorderSide(color: _kBorder)),
      children: [
        TableRow(
          decoration: BoxDecoration(color: _kSurface),
          children: _weekdays
              .map(
                (d) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: Text(
                      d,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: _kOnSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        ...List.generate(totalRows, (row) {
          return TableRow(
            children: List.generate(7, (col) {
              final cellIndex = row * 7 + col;
              if (cellIndex < leadingEmpty) {
                final dayNum = daysInPrev - leadingEmpty + cellIndex + 1;
                final dateStr = DateFormat(
                  'yyyy-MM-dd',
                ).format(DateTime(prevMonth.year, prevMonth.month, dayNum));
                return _dayCell(
                  context,
                  dateStr,
                  dayNum.toString(),
                  isCurrentMonth: false,
                  hours: null,
                  isLeave: false,
                  isAbsent: false,
                );
              }
              final dayInMonth = cellIndex - leadingEmpty + 1;
              if (dayInMonth > daysInMonth) {
                final dayNum = dayInMonth - daysInMonth;
                final dateStr = DateFormat('yyyy-MM-dd').format(
                  DateTime(
                    _calendarMonth.year,
                    _calendarMonth.month + 1,
                    dayNum,
                  ),
                );
                return _dayCell(
                  context,
                  dateStr,
                  dayNum.toString(),
                  isCurrentMonth: false,
                  hours: null,
                  isLeave: false,
                  isAbsent: false,
                );
              }
              final dateStr = DateFormat(
                'yyyy-MM-dd',
              ).format(DateTime(start.year, start.month, dayInMonth));
              final att = _calendarAttendance[dateStr];
              final hours = att != null
                  ? (double.tryParse(_workingHoursForRecord(att)) ?? 0.0)
                  : null;
              final isLeave = _calendarLeaveDates.contains(dateStr);
              final cellDate = DateTime(start.year, start.month, dayInMonth);
              final isPresent = att != null; // has any check-in
              final isAbsent = _isWeekday(cellDate) && !isLeave && !isPresent;
              final isSelected =
                  _selectedCalendarDate != null &&
                  _selectedCalendarDate!.year == cellDate.year &&
                  _selectedCalendarDate!.month == cellDate.month &&
                  _selectedCalendarDate!.day == cellDate.day;
              final isToday = cellDate == today;
              return _dayCell(
                context,
                dateStr,
                dayInMonth.toString(),
                isCurrentMonth: true,
                hours: hours,
                isLeave: isLeave,
                isAbsent: isAbsent,
                isPresent: isPresent,
                isSelected: isSelected,
                isToday: isToday,
              );
            }),
          );
        }),
      ],
    );
  }

  Widget _dayCell(
    BuildContext context,
    String dateStr,
    String label, {
    required bool isCurrentMonth,
    double? hours,
    required bool isLeave,
    bool isAbsent = false,
    bool isPresent = false,
    bool isSelected = false,
    bool isToday = false,
  }) {
    Color bg = isCurrentMonth ? _kCardBg : _kSurface;
    Color textColor = isCurrentMonth ? _kPrimary : _kOnSurfaceVariant;
    String subtitle = '';
    Color? statusBg;
    Color? statusTextColor;

    if (isSelected) {
      bg = _kAccent;
      textColor = Colors.white;
    } else if (isToday && !isSelected) {
      bg = _kAccentLight;
      textColor = _kAccent;
    }

    if (isCurrentMonth && !isSelected) {
      if (isLeave) {
        statusBg = _kLeaveBg;
        statusTextColor = _kLeaveText;
        subtitle = 'L';
      } else if (isAbsent) {
        statusBg = _kAbsentBg;
        statusTextColor = _kAbsentText;
        subtitle = 'Abs';
      } else if (isPresent) {
        statusBg = _kPresentBg;
        statusTextColor = _kPresentText;
        subtitle = hours != null ? '${hours.toStringAsFixed(2)} h' : '0.00 h';
      }
      if (statusBg != null) {
        bg = statusBg;
        textColor = statusTextColor ?? _kPrimary;
      }
    }

    return InkWell(
      onTap: () {
        if (!isCurrentMonth) return;
        setState(() => _selectedCalendarDate = DateTime.parse(dateStr));
        final att = _calendarAttendance[dateStr];
        if (att != null) {
          _showEditAttendanceDialog(context, att);
        } else if (!isLeave && _calendarUserId != null) {
          _showAddAttendanceDialog(context, dateStr);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: isSelected
              ? Border.all(color: _kAccent, width: 2.5)
              : (isToday && !isSelected
                    ? Border.all(
                        color: _kAccent.withValues(alpha: 0.6),
                        width: 1.5,
                      )
                    : null),
          boxShadow: isSelected || (statusBg != null && !isSelected)
              ? [
                  BoxShadow(
                    color: (statusBg ?? _kAccent).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: _kFontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : textColor,
              ),
            ),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: _kFontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.95)
                        : textColor,
                    letterSpacing: 0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarLegend(BuildContext context) {
    final theme = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: _kOnSurfaceVariant,
      fontWeight: FontWeight.w500,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: _kSurfaceSubtle.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder.withValues(alpha: 0.8)),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 12,
        alignment: WrapAlignment.center,
        children: [
          _legendChip(_kLeaveBg, _kLeaveText, 'L', 'Leave', theme),
          _legendChip(_kAbsentBg, _kAbsentText, 'Abs', 'Absent', theme),
          _legendChip(_kPresentBg, _kPresentText, '7.50 h', 'Present', theme),
          _legendSquare(_kAccent, 'Selected', border: true),
          _legendSquare(_kAccentLight, 'Today', border: true),
        ],
      ),
    );
  }

  Widget _legendChip(
    Color bg,
    Color textColor,
    String boldLabel,
    String label,
    TextStyle? theme,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: textColor.withValues(alpha: 0.3)),
          ),
          child: Text(
            boldLabel,
            style: TextStyle(
              fontFamily: _kFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: theme),
      ],
    );
  }

  Widget _legendSquare(Color color, String label, {bool border = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            border: border
                ? Border.all(color: _kAccent.withValues(alpha: 0.6))
                : null,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: _kOnSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildCalendarTotals(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kBorder.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x050F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _totalChip(
            context,
            'Total check-in',
            _totalCheckIn.toString(),
            Icons.login_rounded,
          ),
          Container(
            width: 1,
            height: 48,
            color: _kBorder.withValues(alpha: 0.5),
          ),
          _totalChip(
            context,
            'Total check-out',
            _totalCheckOut.toString(),
            Icons.logout_rounded,
          ),
          Container(
            width: 1,
            height: 48,
            color: _kBorder.withValues(alpha: 0.5),
          ),
          _totalChip(
            context,
            'Total hours',
            '${_totalWorkingHoursCalendar.toStringAsFixed(2)} h',
            Icons.schedule_rounded,
          ),
          Container(
            width: 1,
            height: 48,
            color: _kBorder.withValues(alpha: 0.5),
          ),
          _totalChip(
            context,
            'Leave',
            _totalLeaveDays.toString(),
            Icons.event_busy_rounded,
          ),
        ],
      ),
    );
  }

  Widget _totalChip(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _kAccentLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: _kAccent),
        ),
        const SizedBox(width: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 56),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _kOnSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: _kPrimary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _backlogCard(BuildContext context) {
    final user = _selectedCalendarUser();
    final currentStats = _statsFromAttendance(_calendarAttendance);
    final prevStats = _statsFromAttendance(_prevMonthAttendance);
    final currentMonthLabel = DateFormat('MMM yyyy').format(_calendarMonth);
    final prevMonthLabel = DateFormat(
      'MMM yyyy',
    ).format(DateTime(_calendarMonth.year, _calendarMonth.month - 1));
    final maxHours = [
      currentStats.totalHours,
      prevStats.totalHours,
      currentStats.sundayHours,
      prevStats.sundayHours,
    ].fold<double>(0, (m, v) => v > m ? v : m);
    final chartMax = maxHours > 0 ? maxHours * 1.2 : 1.0;

    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _kBorder.withValues(alpha: 0.6)),
        boxShadow: kCardShadow,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.analytics_outlined, color: _kAccent, size: 24),
                const SizedBox(width: 10),
                Text(
                  'Attendance summary',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _kPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              user != null
                  ? (user.userName ?? user.userEmail ?? 'Employee')
                  : 'Select an employee in the calendar',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: _kOnSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _backlogMonthBlock(
                    context,
                    label: currentMonthLabel,
                    totalHours: currentStats.totalHours,
                    sundayHours: currentStats.sundayHours,
                    sundayWorked: currentStats.sundayWorked,
                    isCurrent: true,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: _backlogMonthBlock(
                    context,
                    label: prevMonthLabel,
                    totalHours: prevStats.totalHours,
                    sundayHours: prevStats.sundayHours,
                    sundayWorked: prevStats.sundayWorked,
                    isCurrent: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Divider(height: 1, color: _kBorder),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Comparison',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: _kPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _backlogLegendDot(_kAccent, currentMonthLabel),
                    const SizedBox(width: 16),
                    _backlogLegendDot(_kOnSurfaceVariant, prevMonthLabel),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            _backlogComparisonRow(
              context,
              title: 'Total working hours',
              current: currentStats.totalHours,
              previous: prevStats.totalHours,
              chartMax: chartMax,
              currentColor: _kAccent,
            ),
            const SizedBox(height: 20),
            _backlogComparisonRow(
              context,
              title: 'Sunday working hours',
              current: currentStats.sundayHours,
              previous: prevStats.sundayHours,
              chartMax: chartMax,
              currentColor: _kWarning,
            ),
          ],
        ),
      ),
    );
  }

  Widget _backlogMonthBlock(
    BuildContext context, {
    required String label,
    required double totalHours,
    required double sundayHours,
    required int sundayWorked,
    required bool isCurrent,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isCurrent
            ? _kAccentLight.withValues(alpha: 0.5)
            : _kSurfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent ? _kAccent.withValues(alpha: 0.3) : _kBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: _kPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          _backlogStatRow(
            context,
            'Total working hours',
            _formatHours(totalHours),
          ),
          const SizedBox(height: 6),
          _backlogStatRow(
            context,
            'Sunday working hours',
            _formatHours(sundayHours),
          ),
          const SizedBox(height: 6),
          _backlogStatRow(context, 'Sundays worked', '$sundayWorked'),
        ],
      ),
    );
  }

  String _formatHours(double h) {
    final hours = h.floor();
    final mins = ((h - hours) * 60).round();
    if (hours > 0 && mins > 0) return '${hours}h ${mins}m';
    if (hours > 0) return '${hours}h';
    if (mins > 0) return '${mins}m';
    return '0h';
  }

  Widget _backlogStatRow(BuildContext context, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: _kOnSurfaceVariant),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: _kPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  /// One row: title + two horizontal bars (current vs previous) with values. No fixed height, no overflow.
  Widget _backlogComparisonRow(
    BuildContext context, {
    required String title,
    required double current,
    required double previous,
    required double chartMax,
    required Color currentColor,
  }) {
    const barHeight = 26.0;
    final maxVal = chartMax > 0 ? chartMax : 1.0;
    final currentFrac = maxVal > 0 ? (current / maxVal).clamp(0.0, 1.0) : 0.0;
    final previousFrac = maxVal > 0 ? (previous / maxVal).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: _kOnSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final barWidth = (c.maxWidth * 0.75).clamp(0.0, 200.0);
                  final w = barWidth * currentFrac;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: w >= 2 ? w : (current > 0 ? 2.0 : 0.0),
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: currentColor,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: [
                            BoxShadow(
                              color: currentColor.withValues(alpha: 0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 52,
                        child: Text(
                          _formatHours(current),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _kPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final barWidth = (c.maxWidth * 0.75).clamp(0.0, 200.0);
                  final w = barWidth * previousFrac;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: w >= 2 ? w : (previous > 0 ? 2.0 : 0.0),
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: _kOnSurfaceVariant.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: [
                            BoxShadow(
                              color: _kOnSurfaceVariant.withValues(alpha: 0.2),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 52,
                        child: Text(
                          _formatHours(previous),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: _kPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _backlogLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: _kOnSurfaceVariant),
        ),
      ],
    );
  }

  Widget _addNewProfileCard(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(28),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 40),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: _kPrimary.withValues(alpha: 0.3),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: Color(0xFFFBBF24),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'QUICK ACTION',
                          style: TextStyle(
                            fontFamily: _kFontFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white.withValues(alpha: 0.9),
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Onboard New Team Member',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create a fresh profile to get them started instantly.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: _kAccent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: _kAccent.withValues(alpha: 0.5),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.person_add_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _totalWorkingHoursForRecords(List<AttendanceRecord> records) {
    var sum = 0.0;
    for (final a in records) {
      sum += double.tryParse(_workingHoursForRecord(a)) ?? 0;
    }
    return sum;
  }

  Widget _selectDepartmentCard(BuildContext context, double availableHeight) {
    final theme = Theme.of(context);
    final user = _selectedCalendarUser();
    final records = List<AttendanceRecord>.from(_attendanceForDateRangeSafe)
      ..sort((a, b) => a.date.compareTo(b.date));
    final totalHoursStr = _totalWorkingHoursForRecords(
      records,
    ).toStringAsFixed(2);

    return Container(
      height: availableHeight,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _kBorder.withValues(alpha: 0.6)),
        boxShadow: kCardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAttendanceCardHeader(context, theme, user),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDateRangeRow(context, theme),
                  const SizedBox(height: 20),
                  if (_loadingRangeAttendance)
                    const Expanded(
                      child: Center(
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else if (user == null)
                    const Expanded(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              size: 48,
                              color: _kOnSurfaceVariant,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Select an employee in the\nattendance calendar',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: _kFontFamily,
                                color: _kOnSurfaceVariant,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTotalHoursBanner(context, totalHoursStr),
                          const SizedBox(height: 16),
                          Expanded(
                            child: _buildAttendanceDayList(context, records),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceCardHeader(
    BuildContext context,
    ThemeData theme,
    UserProfile? user,
  ) {
    final name = user?.userName ?? user?.userEmail ?? '—';
    final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_kAccentLight, _kAccentLight.withValues(alpha: 0.6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border(bottom: BorderSide(color: _kBorder)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: _kAccent.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                fontFamily: _kFontFamily,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: _kAccent,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Attendance',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: _kOnSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: _kPrimary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (user != null)
                  Text(
                    user.userEmail ?? '',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _kOnSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateRangeRow(BuildContext context, ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Start date',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: _kOnSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              _dateChip(context, _selectedStartDate, (d) {
                if (d != null) {
                  setState(() {
                    _selectedStartDate = d;
                    if (_selectedEndDate.isBefore(_selectedStartDate))
                      _selectedEndDate = _selectedStartDate;
                  });
                  _loadAttendanceForDateRange();
                }
              }),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'End date',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: _kOnSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              _dateChip(context, _selectedEndDate, (d) {
                if (d != null) {
                  setState(() {
                    _selectedEndDate = d;
                    if (_selectedStartDate.isAfter(_selectedEndDate))
                      _selectedStartDate = _selectedEndDate;
                  });
                  _loadAttendanceForDateRange();
                }
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTotalHoursBanner(BuildContext context, String totalHoursStr) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_kAccent, Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _kAccent.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.schedule_rounded,
              size: 28,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TOTAL WORKING HOURS',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$totalHoursStr h',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceDayList(
    BuildContext context,
    List<AttendanceRecord> records,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: records.length,
      itemBuilder: (_, i) {
        final att = records[i];
        final checkInDisplay = _formatTimeForDisplay(att.effectiveCheckIn);
        final checkOutDisplay = _formatTimeForDisplay(att.effectiveCheckOut);
        final hoursStr = _workingHoursForRecord(att);
        final isDone =
            att.effectiveCheckOut != null && att.effectiveCheckOut!.isNotEmpty;
        final date = DateTime.parse(att.date);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showEditAttendanceDialog(context, att),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _kSurfaceSubtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _kBorder.withValues(alpha: 0.8)),
                boxShadow: [
                  BoxShadow(
                    color: _kPrimary.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _kBorder),
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('MMM').format(date),
                          style: TextStyle(
                            fontFamily: _kFontFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _kOnSurfaceVariant,
                            letterSpacing: 0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontFamily: _kFontFamily,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _kPrimary,
                            height: 1.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.login_rounded,
                              size: 16,
                              color: _kOnSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              checkInDisplay,
                              style: const TextStyle(
                                fontFamily: _kFontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _kPrimary,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Icon(
                              Icons.logout_rounded,
                              size: 16,
                              color: _kOnSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              checkOutDisplay,
                              style: const TextStyle(
                                fontFamily: _kFontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _kPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _kAccentLight,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${hoursStr} h',
                                style: TextStyle(
                                  fontFamily: _kFontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _kAccent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDone ? _kPresentBg : _kLeaveBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDone
                                      ? _kPresentText.withValues(alpha: 0.3)
                                      : _kLeaveText.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                isDone ? 'Done' : 'Active',
                                style: TextStyle(
                                  fontFamily: _kFontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDone ? _kPresentText : _kLeaveText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: _kOnSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Parse timestamp to TimeOfDay in local time (e.g. Indian). Converts UTC to local before reading hour/minute.
  TimeOfDay _timeOfDayFromTimestamp(String? isoOrTime) {
    if (isoOrTime == null || isoOrTime.isEmpty)
      return const TimeOfDay(hour: 9, minute: 0);
    final dt = DateTime.tryParse(isoOrTime);
    if (dt == null) return const TimeOfDay(hour: 9, minute: 0);
    final local = dt.isUtc ? dt.toLocal() : dt;
    return TimeOfDay(hour: local.hour, minute: local.minute);
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    final am = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $am';
  }

  Future<void> _showEditAttendanceDialog(
    BuildContext context,
    AttendanceRecord att,
  ) async {
    final date = DateTime.parse(att.date);
    TimeOfDay checkIn = _timeOfDayFromTimestamp(att.effectiveCheckIn);
    TimeOfDay? checkOut =
        att.effectiveCheckOut != null && att.effectiveCheckOut!.isNotEmpty
        ? _timeOfDayFromTimestamp(att.effectiveCheckOut)
        : null;
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  const Icon(Icons.edit_calendar_rounded, color: _kAccent),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Edit attendance — ${DateFormat('MMM d, yyyy').format(date)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.login_rounded, color: _kAccent),
                    title: const Text('Check-in time'),
                    subtitle: Text(
                      _formatTimeOfDay(checkIn),
                      style: const TextStyle(
                        fontFamily: _kFontFamily,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: checkIn,
                      );
                      if (picked != null) {
                        checkIn = picked;
                        setDialogState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.logout_rounded,
                      color: _kOnSurfaceVariant,
                    ),
                    title: const Text('Check-out time'),
                    subtitle: Text(
                      checkOut != null
                          ? _formatTimeOfDay(checkOut!)
                          : 'Not set',
                      style: TextStyle(
                        fontFamily: _kFontFamily,
                        fontWeight: FontWeight.w600,
                        color: checkOut != null ? null : _kOnSurfaceVariant,
                      ),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime:
                            checkOut ?? const TimeOfDay(hour: 18, minute: 0),
                      );
                      if (picked != null) {
                        checkOut = picked;
                        setDialogState(() {});
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final checkInDt = DateTime(
                      date.year,
                      date.month,
                      date.day,
                      checkIn.hour,
                      checkIn.minute,
                      0,
                      0,
                    );
                    final checkOutDt = checkOut != null
                        ? DateTime(
                            date.year,
                            date.month,
                            date.day,
                            checkOut!.hour,
                            checkOut!.minute,
                            0,
                            0,
                          )
                        : null;
                    final checkInStr = SupabaseService.formatLocalTimestamp(
                      checkInDt,
                    );
                    final checkOutStr = checkOutDt != null
                        ? SupabaseService.formatLocalTimestamp(checkOutDt)
                        : null;
                    try {
                      await SupabaseService.updateAttendance(
                        att.id,
                        checkInStr,
                        checkOutStr,
                      );
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Attendance updated'),
                          backgroundColor: _kPresentText,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      await _loadAttendanceForDateRange();
                      await _loadCalendarData();
                      if (mounted) setState(() {});
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(e.toString()),
                          backgroundColor: _kAbsentText,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Add check-in/check-out for a day when the employee has no record (e.g. device issue). Only for the tapped date.
  Future<void> _showAddAttendanceDialog(
    BuildContext context,
    String dateStr,
  ) async {
    final userId = _calendarUserId;
    if (userId == null) return;
    final date = DateTime.parse(dateStr);
    TimeOfDay checkIn = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay? checkOut = const TimeOfDay(hour: 18, minute: 0);
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  const Icon(Icons.add_circle_outline_rounded, color: _kAccent),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Add check-in/out — ${DateFormat('MMM d, yyyy').format(date)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'No attendance for this day. Enter check-in and check-out (e.g. device issue).',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: _kOnSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.login_rounded, color: _kAccent),
                    title: const Text('Check-in time'),
                    subtitle: Text(
                      _formatTimeOfDay(checkIn),
                      style: const TextStyle(
                        fontFamily: _kFontFamily,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: checkIn,
                      );
                      if (picked != null) {
                        checkIn = picked;
                        setDialogState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.logout_rounded,
                      color: _kOnSurfaceVariant,
                    ),
                    title: const Text('Check-out time'),
                    subtitle: Text(
                      _formatTimeOfDay(checkOut!),
                      style: const TextStyle(
                        fontFamily: _kFontFamily,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime:
                            checkOut ?? const TimeOfDay(hour: 18, minute: 0),
                      );
                      if (picked != null) {
                        checkOut = picked;
                        setDialogState(() {});
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final checkInDt = DateTime(
                      date.year,
                      date.month,
                      date.day,
                      checkIn.hour,
                      checkIn.minute,
                      0,
                      0,
                    );
                    final checkOutDt = checkOut != null
                        ? DateTime(
                            date.year,
                            date.month,
                            date.day,
                            checkOut!.hour,
                            checkOut!.minute,
                            0,
                            0,
                          )
                        : null;
                    final checkInStr = SupabaseService.formatLocalTimestamp(
                      checkInDt,
                    );
                    final checkOutStr = checkOutDt != null
                        ? SupabaseService.formatLocalTimestamp(checkOutDt)
                        : null;
                    try {
                      await SupabaseService.insertAttendance(
                        userId: userId,
                        date: dateStr,
                        checkInTime: checkInStr,
                        checkOutTime: checkOutStr,
                      );
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Attendance added for this day'),
                          backgroundColor: _kPresentText,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      await _loadAttendanceForDateRange();
                      await _loadCalendarData();
                      if (mounted) setState(() {});
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(e.toString()),
                          backgroundColor: _kAbsentText,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  child: const Text('Add entry'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _dateChip(
    BuildContext context,
    DateTime date,
    void Function(DateTime?) onDateSelected,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: _kSurfaceSubtle,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: date,
            firstDate: DateTime(2020),
            lastDate: DateTime.now().add(const Duration(days: 365)),
          );
          onDateSelected(d);
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: _kBorder),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 18,
                color: _kOnSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                DateFormat('MMM d, yyyy').format(date),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _kPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _kOnSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
