import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/attendance_record.dart';
import '../models/user_profile.dart';
import '../services/supabase_service.dart';
import 'employee_list_screen.dart' show employeeIdToEdit;

const _kPrimary = Color(0xFF0F172A);
const _kAccent = Color(0xFF2563EB);
const _kAccentLight = Color(0xFFEFF6FF);
const _kOnSurfaceVariant = Color(0xFF64748B);
const _kBorder = Color(0xFFE2E8F0);
const _kSurfaceSubtle = Color(0xFFF8FAFC);
const _kSuccess = Color(0xFF059669);
const _kError = Color(0xFFDC2626);
const _kLate = Color(0xFFD97706);
const _kHalfDay = Color(0xFF2563EB);

const _kPageSize = 10;

// Typography — Inter, clean readable hierarchy
const _kFontFamily = 'Inter';
const _kTitleStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 20,
  fontWeight: FontWeight.w600,
  letterSpacing: -0.3,
  color: _kPrimary,
  height: 1.3,
);
const _kSubtitleStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 13,
  fontWeight: FontWeight.w400,
  letterSpacing: 0.1,
  color: _kOnSurfaceVariant,
  height: 1.35,
);
const _kTableHeaderStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 10,
  fontWeight: FontWeight.w600,
  letterSpacing: 0.8,
  color: _kOnSurfaceVariant,
);
const _kNameStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 13,
  fontWeight: FontWeight.w600,
  letterSpacing: 0.15,
  color: _kPrimary,
);
const _kBodyStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 12,
  fontWeight: FontWeight.w400,
  letterSpacing: 0.08,
  color: _kPrimary,
);
const _kMutedStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 11,
  fontWeight: FontWeight.w400,
  letterSpacing: 0.08,
  color: _kOnSurfaceVariant,
);
const _kEmptyTitleStyle = TextStyle(
  fontFamily: _kFontFamily,
  fontSize: 14,
  fontWeight: FontWeight.w500,
  letterSpacing: 0.1,
  color: _kOnSurfaceVariant,
);

class AttendanceListScreen extends StatefulWidget {
  const AttendanceListScreen({super.key, this.onNavigate});

  /// Called when user taps View details (navigate to employee profile/edit screen).
  final void Function(String route)? onNavigate;

  @override
  State<AttendanceListScreen> createState() => _AttendanceListScreenState();
}

class _AttendanceListScreenState extends State<AttendanceListScreen> {
  List<UserProfile> _users = [];
  List<AttendanceRecord> _records = [];
  DateTime _selectedDate = DateTime.now();
  String? _selectedUserId;
  String? _selectedDepartment;
  String _searchQuery = '';
  /// 'present' = show only checked-in, 'absent' = show only absent, 'leave' = show only on leave.
  String _attendanceViewFilter = 'present';
  bool _loading = true;
  String _error = '';
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final users = await SupabaseService.getUsers();
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final records = await SupabaseService.getAttendanceForDate(dateStr);
      if (!mounted) return;
      setState(() {
        _users = users;
        _records = records;
        _loading = false;
        _error = '';
        _page = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
      });
    }
  }

  void _onDateChanged(DateTime d) {
    setState(() => _selectedDate = d);
    _load();
  }

  void _clearFilters() {
    setState(() {
      _selectedUserId = null;
      _selectedDepartment = null;
      _searchQuery = '';
      _page = 0;
    });
  }

  List<String> get _departments {
    final set = <String>{};
    for (final u in _users) {
      final d = u.department ?? u.userRole;
      if (d != null && d.isNotEmpty) set.add(d);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<UserProfile> get _filteredUsers {
    var list = _users;
    if (_selectedDepartment != null) {
      list = list.where((u) {
        final d = u.department ?? u.userRole;
        return d == _selectedDepartment;
      }).toList();
    }
    if (_selectedUserId != null) {
      list = list.where((u) => u.id == _selectedUserId).toList();
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((u) {
        final name = (u.userName ?? '').toLowerCase();
        final email = (u.userEmail ?? '').toLowerCase();
        final id = u.id.toLowerCase();
        return name.contains(q) || email.contains(q) || id.contains(q);
      }).toList();
    }
    return list;
  }

  /// List shown in table: only present, only leave, or only absent, based on _attendanceViewFilter.
  List<UserProfile> get _filteredUsersByStatus {
    final list = _filteredUsers;
    return list.where((u) {
      final r = _recordsByUser[u.id];
      final s = (r?.status ?? 'Absent').toLowerCase();
      final isPresent = s.contains('present') || s.contains('late') || s.contains('half');
      final isLeave = s.contains('leave');
      switch (_attendanceViewFilter) {
        case 'leave':
          return isLeave;
        case 'absent':
          return !isPresent && !isLeave;
        default: // 'present'
          return isPresent;
      }
    }).toList();
  }

  Map<String, AttendanceRecord> get _recordsByUser {
    final map = <String, AttendanceRecord>{};
    for (final r in _records) {
      map[r.userId] = r;
    }
    return map;
  }

  int get _totalFiltered => _filteredUsersByStatus.length;
  int get _totalPages => (_totalFiltered / _kPageSize).ceil().clamp(1, 999999);
  List<UserProfile> get _pagedUsers {
    final start = _page * _kPageSize;
    final end = (start + _kPageSize).clamp(0, _filteredUsersByStatus.length);
    return _filteredUsersByStatus.sublist(start, end);
  }

  void _export() {
    // Placeholder: could export CSV
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Export not implemented yet'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static String _formatWorkingHours(double? hours) {
    if (hours == null) return '0h 0m';
    final h = hours.floor();
    final m = ((hours - h) * 60).round();
    return '${h}h ${m}m';
  }

  /// Same as dashboard: show time as "08:55 AM" / "06:05 PM".
  static String _formatTimeForDisplay(String? isoOrTime) {
    if (isoOrTime == null || isoOrTime.trim().isEmpty) return '—';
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

  static String _uidDisplay(String id) {
    if (id.length <= 8) return id;
    return 'UID-${id.substring(id.length - 4)}';
  }

  (int present, int late, int absent, int halfDay, int leave) get _statusCounts {
    int present = 0, late = 0, absent = 0, halfDay = 0, leave = 0;
    for (final u in _filteredUsers) {
      final r = _recordsByUser[u.id];
      final s = (r?.status ?? 'Absent').toLowerCase();
      if (s.contains('leave')) leave++;
      else if (s.contains('present') && !s.contains('late')) present++;
      else if (s.contains('late')) late++;
      else if (s.contains('half')) halfDay++;
      else absent++;
    }
    return (present, late, absent, halfDay, leave);
  }

  Widget _skeletonTable() {
    return Container(
      height: 320,
      decoration: BoxDecoration(
        color: _kSurfaceSubtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kBorder),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 16,
            width: 100,
            decoration: BoxDecoration(
              color: _kBorder,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 20),
          ...List.generate(
            5,
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: List.generate(
                  6,
                  (_) => Expanded(
                    child: Container(
                      height: 12,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: _kBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final counts = _statusCounts;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 24),
                  _buildTopBar(context),
                  const SizedBox(height: 20),
                  _buildFilterBar(context),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildErrorBanner(),
                  ],
                  const SizedBox(height: 20),
                  if (!_loading) ...[
                    _buildSummaryAboveTable(counts),
                    const SizedBox(height: 16),
                  ],
                  if (_loading)
                    _skeletonTable()
                  else
                    _buildTable(context),
                  if (!_loading && _filteredUsersByStatus.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildPagination(context),
                    const SizedBox(height: 24),
                    _buildSummaryFooter(counts),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _kAccentLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kAccent.withValues(alpha: 0.2)),
          ),
          child: const Icon(Icons.calendar_today_rounded, color: _kAccent, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Attendance List', style: _kTitleStyle),
              const SizedBox(height: 4),
              Text(
                'View and manage employee daily presence',
                style: _kSubtitleStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            width: 320,
            child: TextField(
              onChanged: (v) => setState(() {
                _searchQuery = v;
                _page = 0;
              }),
              decoration: InputDecoration(
                hintText: 'Search employee...',
                hintStyle: _kMutedStyle,
                prefixIcon: const Icon(Icons.search_rounded, size: 22, color: _kOnSurfaceVariant),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _kBorder),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                isDense: true,
              ),
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : _export,
          style: FilledButton.styleFrom(
            backgroundColor: _kAccent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Export', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ),
      ],
    );
  }

  Widget _buildFilterBar(BuildContext context) {
    final hasFilters = _selectedUserId != null || _selectedDepartment != null || _searchQuery.isNotEmpty;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _selectedDate,
              firstDate: DateTime(2020),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (d != null) _onDateChanged(d);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _kSurfaceSubtle,
              border: Border.all(color: _kBorder),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_rounded, size: 18, color: _kAccent),
                const SizedBox(width: 8),
                Text(
                  DateFormat('MM/dd/yyyy').format(_selectedDate),
                  style: _kBodyStyle.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
        _FilterDropdown<String?>(
          value: _selectedDepartment,
          hint: 'All Departments',
          icon: Icons.filter_list_rounded,
          items: [
            const DropdownMenuItem(value: null, child: Text('All Departments')),
            ..._departments.map((d) => DropdownMenuItem(value: d, child: Text(d))),
          ],
          onChanged: (v) => setState(() {
            _selectedDepartment = v;
            _page = 0;
          }),
        ),
        _FilterDropdown<String?>(
          value: _selectedUserId,
          hint: 'All Employees',
          icon: Icons.person_outline_rounded,
          items: [
            const DropdownMenuItem(value: null, child: Text('All Employees')),
            ..._users.map((u) => DropdownMenuItem(value: u.id, child: Text(u.userName ?? u.id))),
          ],
          onChanged: (v) => setState(() {
            _selectedUserId = v;
            _page = 0;
          }),
        ),
        if (hasFilters)
          TextButton(
            onPressed: _clearFilters,
            child: Text('Clear Filters', style: TextStyle(color: _kAccent, fontWeight: FontWeight.w500)),
          ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: _kError, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(_error, style: const TextStyle(color: Color(0xFF991B1B), fontSize: 13, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _buildSummaryAboveTable((int present, int late, int absent, int halfDay, int leave) counts) {
    final totalCheckedIn = counts.$1 + counts.$2 + counts.$4; // present + late + halfDay
    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            icon: Icons.login_rounded,
            iconColor: _kSuccess,
            backgroundColor: const Color(0xFFDCFCE7),
            label: 'Total Check-in',
            value: '$totalCheckedIn',
            valueColor: _kSuccess,
            selected: _attendanceViewFilter == 'present',
            onTap: () => setState(() {
              _attendanceViewFilter = 'present';
              _page = 0;
            }),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryCard(
            icon: Icons.event_busy_rounded,
            iconColor: _kLate,
            backgroundColor: const Color(0xFFFEF3C7),
            label: 'Leave',
            value: '${counts.$5}',
            valueColor: _kLate,
            selected: _attendanceViewFilter == 'leave',
            onTap: () => setState(() {
              _attendanceViewFilter = 'leave';
              _page = 0;
            }),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryCard(
            icon: Icons.person_off_rounded,
            iconColor: _kError,
            backgroundColor: const Color(0xFFFEE2E2),
            label: 'Absent',
            value: '${counts.$3}',
            valueColor: _kError,
            selected: _attendanceViewFilter == 'absent',
            onTap: () => setState(() {
              _attendanceViewFilter = 'absent';
              _page = 0;
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildTable(BuildContext context) {
    if (_filteredUsersByStatus.isEmpty) {
      String message;
      if (_searchQuery.isNotEmpty || _selectedUserId != null || _selectedDepartment != null) {
        message = 'No matching employees';
      } else {
        switch (_attendanceViewFilter) {
          case 'absent':
            message = 'No absent employees for this date';
            break;
          case 'leave':
            message = 'No employees on leave for this date';
            break;
          default:
            message = 'No present employees for this date';
        }
      }
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: _kBorder)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: Column(
            children: [
              Icon(Icons.event_busy_rounded, size: 48, color: _kOnSurfaceVariant.withValues(alpha: 0.6)),
              const SizedBox(height: 12),
              Text(
                message,
                style: _kEmptyTitleStyle,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: _kBorder)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            _buildTableHeader(),
            ..._pagedUsers.map((u) => _buildTableRow(u)),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: _kSurfaceSubtle,
        border: Border(bottom: BorderSide(color: _kBorder)),
      ),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text('EMPLOYEE', style: _kTableHeaderStyle)),
          SizedBox(width: 100, child: Center(child: Text('DATE', style: _kTableHeaderStyle))),
          SizedBox(width: 100, child: Center(child: Text('CHECK-IN', style: _kTableHeaderStyle))),
          const SizedBox(width: 12),
          SizedBox(width: 100, child: Center(child: Text('CHECK-OUT', style: _kTableHeaderStyle))),
          SizedBox(width: 110, child: Center(child: Text('WORKING HOURS', style: _kTableHeaderStyle))),
          SizedBox(width: 100, child: Center(child: Text('STATUS', style: _kTableHeaderStyle))),
          SizedBox(width: 120, child: Center(child: Text('ACTION', style: _kTableHeaderStyle))),
        ],
      ),
    );
  }

  void _openEmployeeProfile(UserProfile u) {
    employeeIdToEdit = u.id;
    widget.onNavigate?.call('/edit-employee');
  }

  Widget _buildTableRow(UserProfile u) {
    final att = _recordsByUser[u.id];
    final status = att?.status ?? 'Absent';
    final isLate = status.toLowerCase().contains('late');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openEmployeeProfile(u),
        hoverColor: _kAccentLight.withValues(alpha: 0.4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _kBorder.withValues(alpha: 0.6))),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: _kAccentLight,
                      child: Text(
                        (u.userName ?? '?').isNotEmpty ? (u.userName!.substring(0, 1).toUpperCase()) : '?',
                        style: const TextStyle(color: _kAccent, fontWeight: FontWeight.w600, fontSize: 13, letterSpacing: 0.3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(u.userName ?? '—', style: _kNameStyle),
                        const SizedBox(height: 2),
                        Text(_uidDisplay(u.id), style: _kMutedStyle),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 100,
                child: Center(
                  child: Text(
                    DateFormat('MMM d, yyyy').format(_selectedDate),
                    style: _kBodyStyle,
                  ),
                ),
              ),
              SizedBox(
                width: 100,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _kAccentLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _kAccent.withValues(alpha: 0.2)),
                    ),
                    child: Text(
                      _formatTimeForDisplay(att?.effectiveCheckIn),
                      style: _kBodyStyle.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isLate ? _kLate : _kAccent,
                        letterSpacing: 0.15,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 100,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _kSuccess.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      _formatTimeForDisplay(att?.effectiveCheckOut),
                      style: _kBodyStyle.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _kSuccess,
                        letterSpacing: 0.15,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 110,
                child: Center(
                  child: Text(
                    _formatWorkingHours(att?.workingHours),
                    style: _kBodyStyle,
                  ),
                ),
              ),
              SizedBox(
                width: 100,
                child: Center(child: _AttendanceStatusChip(status: status)),
              ),
              SizedBox(
                width: 120,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _openEmployeeProfile(u),
                      icon: const Icon(Icons.person_outline_rounded, size: 18, color: _kAccent),
                      label: const Text('View details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _kAccent)),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
  }

  List<Widget> _buildPageNumbers() {
    final list = <Widget>[];
    final total = _totalPages;
    if (total <= 5) {
      for (var i = 0; i < total; i++) list.add(_pageButton(i));
    } else {
      list.add(_pageButton(0));
      list.add(_pageButton(1));
      list.add(_pageButton(2));
      list.add(Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('...', style: TextStyle(color: _kOnSurfaceVariant, fontSize: 12))));
      list.add(_pageButton(total - 1));
    }
    return list;
  }

  Widget _pageButton(int pageIndex) {
    final isActive = _page == pageIndex;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: isActive ? _kAccent : _kSurfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () => setState(() => _page = pageIndex),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            child: Text(
              '${pageIndex + 1}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : _kPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPagination(BuildContext context) {
    final start = _page * _kPageSize + 1;
    final end = (start + _kPageSize - 1).clamp(1, _totalFiltered);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Showing $start to $end of $_totalFiltered employees',
          style: _kMutedStyle,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: _page > 0 ? () => setState(() => _page--) : null,
            ),
            ..._buildPageNumbers(),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: _page < _totalPages - 1 ? () => setState(() => _page++) : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryFooter((int present, int late, int absent, int halfDay, int leave) counts) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(
        color: _kSurfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        children: [
          _SummaryItem(label: 'Total', value: '$_totalFiltered Employees', color: _kPrimary),
          const SizedBox(width: 24),
          _SummaryDot(color: _kSuccess),
          const SizedBox(width: 6),
          _SummaryItem(label: 'Present', value: '${counts.$1}', color: _kSuccess),
          const SizedBox(width: 20),
          _SummaryDot(color: _kLate),
          const SizedBox(width: 6),
          _SummaryItem(label: 'Late', value: '${counts.$2}', color: _kLate),
          const SizedBox(width: 20),
          _SummaryDot(color: _kError),
          const SizedBox(width: 6),
          _SummaryItem(label: 'Absent', value: '${counts.$3}', color: _kError),
          const SizedBox(width: 20),
          _SummaryDot(color: _kHalfDay),
          const SizedBox(width: 6),
          _SummaryItem(label: 'Half Day', value: '${counts.$4}', color: _kHalfDay),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.label,
    required this.value,
    required this.valueColor,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final String label;
  final String value;
  final Color valueColor;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? valueColor : valueColor.withValues(alpha: 0.2),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: _kMutedStyle.copyWith(fontSize: 10, color: valueColor.withValues(alpha: 0.85)),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: valueColor,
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
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.value,
    required this.hint,
    required this.icon,
    required this.items,
    required this.onChanged,
  });

  final T? value;
  final String hint;
  final IconData icon;
  final List<DropdownMenuItem<T>> items;
  final void Function(T?) onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _kSurfaceSubtle,
        border: Border.all(color: _kBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: _kOnSurfaceVariant),
              const SizedBox(width: 8),
              Text(hint, style: _kMutedStyle.copyWith(fontSize: 13)),
            ],
          ),
          items: items,
          onChanged: onChanged,
          isExpanded: false,
        ),
      ),
    );
  }
}

class _AttendanceStatusChip extends StatelessWidget {
  const _AttendanceStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    Color bg;
    Color fg;
    String label;
    if (s.contains('late')) {
      bg = const Color(0xFFFEF3C7);
      fg = _kLate;
      label = 'Late';
    } else if (s.contains('half')) {
      bg = _kAccentLight;
      fg = _kHalfDay;
      label = 'Half Day';
    } else if (s.contains('present') || s == 'present') {
      bg = const Color(0xFFDCFCE7);
      fg = _kSuccess;
      label = 'Present';
    } else {
      bg = const Color(0xFFFEE2E2);
      fg = _kError;
      label = 'Absent';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.15, color: fg),
      ),
    );
  }
}

class _SummaryDot extends StatelessWidget {
  const _SummaryDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: '$label: ',
        style: _kMutedStyle.copyWith(fontSize: 12),
        children: [
          TextSpan(text: value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}
