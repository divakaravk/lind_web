import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/user_profile.dart';
import '../models/day_salary.dart';
import '../models/day_salary_history.dart';
import '../models/salary_advance.dart';
import '../models/attendance_record.dart';
import '../models/monthly_salary.dart';
import '../services/supabase_service.dart';
import '../widgets/premium_salary_card.dart';

class SalaryManagementScreen extends StatefulWidget {
  const SalaryManagementScreen({super.key});

  @override
  State<SalaryManagementScreen> createState() => _SalaryManagementScreenState();
}

class _SalaryManagementScreenState extends State<SalaryManagementScreen> {
  UserProfile? _selectedEmployee;
  List<UserProfile> _employees = [];
  bool _isInitLoading = true;
  bool _isEmployeeLoading = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  List<UserProfile> get _filteredEmployees {
    if (_searchQuery.isEmpty) return _employees;
    return _employees.where((e) {
      final name = (e.userName ?? "").toLowerCase();
      final email = (e.userEmail ?? "").toLowerCase();
      final query = _searchQuery.toLowerCase();
      return name.contains(query) || email.contains(query);
    }).toList();
  }

  // Selected Employee Data
  DaySalary? _currentDaySalary;
  List<DaySalaryHistory> _history = [];
  List<AttendanceRecord> _attendance = [];
  List<SalaryAdvance> _pendingAdvances = [];
  List<MonthlySalary> _pastSalaries = [];

  Set<String> _selectedAdvanceIds = {};
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    try {
      _employees = await SupabaseService.getUsers();
      if (_employees.isNotEmpty) {
        _selectedEmployee = _employees.first;
        await _loadEmployeeDetails();
      }
    } finally {
      if (mounted) setState(() => _isInitLoading = false);
    }
  }

  Future<void> _loadEmployeeDetails() async {
    if (_selectedEmployee == null) return;
    setState(() => _isEmployeeLoading = true);

    try {
      final start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
      final end = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);

      final results = await Future.wait([
        SupabaseService.getEmployeeDaySalary(_selectedEmployee!.id),
        SupabaseService.getEmployeeDaySalaryHistory(_selectedEmployee!.id),
        SupabaseService.getAttendanceForUserInRange(
          _selectedEmployee!.id,
          DateFormat('yyyy-MM-dd').format(start),
          DateFormat('yyyy-MM-dd').format(end),
        ),
        SupabaseService.getSalaryAdvancesForDeduction(_selectedEmployee!.id),
        SupabaseService.getMonthlySalaries(_selectedEmployee!.id),
      ]);

      if (mounted) {
        setState(() {
          _currentDaySalary = results[0] as DaySalary?;
          _history = results[1] as List<DaySalaryHistory>;
          _attendance = results[2] as List<AttendanceRecord>;
          _pendingAdvances = results[3] as List<SalaryAdvance>;
          _pastSalaries = results[4] as List<MonthlySalary>;
          _selectedAdvanceIds.clear();
          _isEmployeeLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isEmployeeLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading data: $e')));
      }
    }
  }

  double get _calculatedGross {
    if (_currentDaySalary == null) return 0.0;
    final presentDays = _attendance.where((a) => a.status == 'present').length;
    return presentDays * _currentDaySalary!.dailySalary;
  }

  double get _totalDeductions {
    return _pendingAdvances
        .where((a) => _selectedAdvanceIds.contains(a.id))
        .fold(0.0, (sum, a) => sum + a.amount);
  }

  double get _finalNet => _calculatedGross - _totalDeductions;

  @override
  Widget build(BuildContext context) {
    if (_isInitLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF030712)
          : const Color(0xFFF8FAFC),
      body: Row(
        children: [
          // Left Sidebar: Employee List
          _buildEmployeeSidebar(isDark),

          // Main Content
          Expanded(
            child: _selectedEmployee == null
                ? const Center(child: Text('Please select an employee'))
                : _buildMainContent(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeeSidebar(bool isDark) {
    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        border: Border(
          right: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSidebarHeader(isDark),
          _buildSidebarSearch(isDark),
          Expanded(
            child: _filteredEmployees.isEmpty
                ? _buildEmptyState(isDark)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _filteredEmployees.length,
                    itemBuilder: (context, index) {
                      final e = _filteredEmployees[index];
                      return _buildEmployeeItem(e, isDark);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Employees',
            style: GoogleFonts.outfit(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${_employees.length} Total',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarSearch(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: TextField(
        controller: _searchController,
        onChanged: (val) => setState(() => _searchQuery = val),
        style: GoogleFonts.inter(
          fontSize: 14,
          color: isDark ? Colors.white : Colors.black87,
        ),
        decoration: InputDecoration(
          hintText: 'Search staff...',
          hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.black26),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20,
            color: isDark ? Colors.white24 : Colors.black26,
          ),
          filled: true,
          fillColor: isDark
              ? Colors.white.withValues(alpha: 0.03)
              : Colors.black.withValues(alpha: 0.03),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 16,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.transparent,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.blue, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildEmployeeItem(UserProfile e, bool isDark) {
    final isSelected = e.id == _selectedEmployee?.id;
    final roleColor = e.userRole?.toLowerCase() == 'admin'
        ? Colors.purple
        : Colors.blue;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: InkWell(
        onTap: () {
          setState(() => _selectedEmployee = e);
          _loadEmployeeDetails();
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                      ? Colors.blue.withValues(alpha: 0.1)
                      : Colors.blue.withValues(alpha: 0.05))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              // Selection Indicator
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 4,
                height: isSelected ? 32 : 0,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              // Avatar
              Hero(
                tag: 'avatar-${e.id}',
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: isSelected
                      ? Colors.blue
                      : (isDark
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.05)),
                  child: Text(
                    (e.userName ?? "?")[0].toUpperCase(),
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : (isDark ? Colors.white60 : Colors.black54),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Name & Role
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.userName ?? 'Unknown',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSelected
                            ? Colors.blue
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.8)
                                  : Colors.black87),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: roleColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            (e.userRole ?? 'Staff').toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: roleColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.blue,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: isDark ? Colors.white10 : Colors.black12,
          ),
          const SizedBox(height: 16),
          Text(
            'No matches found',
            style: GoogleFonts.inter(
              color: isDark ? Colors.white24 : Colors.black26,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopHeader(isDark),
          const SizedBox(height: 32),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: Configuration & Generation
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    _buildSalaryConfigCard(isDark),
                    const SizedBox(height: 24),
                    _buildPayrollGenerationCard(isDark),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              // Right: Stats & History
              Expanded(
                child: Column(
                  children: [
                    _buildQuickStatsCard(isDark),
                    const SizedBox(height: 24),
                    _buildHistoryCard(isDark),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildPastPayrollSection(isDark),
        ],
      ),
    );
  }

  Widget _buildTopHeader(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Salary Management',
              style: GoogleFonts.outfit(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Configure daily rates and generate monthly payroll for ${_selectedEmployee?.userName}',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
            ),
          ],
        ),
        Row(
          children: [
            _headerAction(
              Icons.calendar_month_rounded,
              'Month: ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
              () => _selectMonth(context),
              isDark,
            ),
            const SizedBox(width: 12),
            _headerAction(
              Icons.refresh_rounded,
              'Refresh',
              _loadEmployeeDetails,
              isDark,
            ),
          ],
        ),
      ],
    );
  }

  Widget _headerAction(
    IconData icon,
    String label,
    VoidCallback onTap,
    bool isDark,
  ) {
    return Material(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectMonth(BuildContext context) async {
    // Basic implementation of month picker or just a year/month selector
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null && picked != _selectedMonth) {
      setState(() {
        _selectedMonth = DateTime(picked.year, picked.month);
      });
      _loadEmployeeDetails();
    }
  }

  Widget _buildSalaryConfigCard(bool isDark) {
    return PremiumSalaryCard(
      title: 'DAILY SALARY CONFIGURATION',
      subtitle: 'Source of truth for daily rate',
      value: '₹${_currentDaySalary?.dailySalary.toStringAsFixed(0) ?? "0"}/day',
      icon: Icons.payments_rounded,
      accentColor: Colors.blue,
      child: Row(
        children: [
          if (_currentDaySalary != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Effective From',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white38 : Colors.black38,
                  ),
                ),
                Text(
                  DateFormat(
                    'MMM dd, yyyy',
                  ).format(DateTime.parse(_currentDaySalary!.effectiveFrom)),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          const Spacer(),
          ElevatedButton.icon(
            onPressed: () => _showEditSalaryDialog(),
            icon: const Icon(Icons.edit_rounded, size: 16),
            label: const Text('New Revision'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPayrollGenerationCard(bool isDark) {
    final presentDays = _attendance.where((a) => a.status == 'present').length;
    final gross = _calculatedGross;
    final deduction = _totalDeductions;
    final net = _finalNet;

    return PremiumSalaryCard(
      title: 'MONTHLY PAYROLL GENERATION',
      subtitle:
          'Calculated for ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
      value: '₹${net.toStringAsFixed(2)}',
      icon: Icons.calculate_rounded,
      accentColor: const Color(0xFF10B981),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.02)
                  : Colors.black.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black12,
              ),
            ),
            child: Column(
              children: [
                _calcRow(
                  'Present Days',
                  '$presentDays Days',
                  'x ₹${_currentDaySalary?.dailySalary.toStringAsFixed(0) ?? "0"}',
                  isDark,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                _calcRow(
                  'Gross Salary',
                  '₹${gross.toStringAsFixed(2)}',
                  '',
                  isDark,
                  isBold: true,
                ),
                const SizedBox(height: 16),
                _buildAdvancesSelector(isDark),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                _calcRow(
                  'Deductions',
                  '-₹${deduction.toStringAsFixed(2)}',
                  '',
                  isDark,
                  isRed: true,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'NET PAYABLE',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '₹${net.toStringAsFixed(2)}',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                        color: const Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton.icon(
              onPressed: _isEmployeeLoading || _currentDaySalary == null
                  ? null
                  : _generatePayroll,
              icon: const Icon(Icons.verified_rounded),
              label: const Text('GENERATE & CLOSE PAYROLL'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdvancesSelector(bool isDark) {
    if (_pendingAdvances.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Salary Advances (Pending Deduction)',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white60 : Colors.black54,
          ),
        ),
        const SizedBox(height: 8),
        ..._pendingAdvances.map((a) {
          final isSelected = _selectedAdvanceIds.contains(a.id);
          return Card(
            color: isDark
                ? Colors.white.withValues(alpha: 0.03)
                : Colors.black.withValues(alpha: 0.03),
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: CheckboxListTile(
              value: isSelected,
              onChanged: (val) {
                setState(() {
                  if (val == true)
                    _selectedAdvanceIds.add(a.id);
                  else
                    _selectedAdvanceIds.remove(a.id);
                });
              },
              title: Text(
                '₹${a.amount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                DateFormat(
                  'MMM dd, yyyy',
                ).format(DateTime.parse(a.requestDate)),
                style: const TextStyle(fontSize: 11),
              ),
              activeColor: const Color(0xFF10B981),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              dense: true,
            ),
          );
        }),
      ],
    );
  }

  Widget _calcRow(
    String label,
    String value,
    String sub,
    bool isDark, {
    bool isBold = false,
    bool isRed = false,
  }) {
    return Row(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            color: isDark ? Colors.white60 : Colors.black54,
          ),
        ),
        const Spacer(),
        if (sub.isNotEmpty)
          Text(
            sub,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: isDark ? Colors.white24 : Colors.black26,
            ),
          ),
        const SizedBox(width: 8),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: isBold ? 18 : 14,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: isRed
                ? Colors.red
                : (isDark ? Colors.white : Colors.black87),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickStatsCard(bool isDark) {
    return PremiumSalaryCard(
      title: 'ATTENDANCE STATS',
      subtitle: 'For the selected month',
      value: '',
      icon: Icons.bar_chart_rounded,
      accentColor: const Color(0xFFF59E0B),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem(
            'Present',
            _attendance.where((a) => a.status == 'present').length.toString(),
            Colors.green,
          ),
          _statItem(
            'Absent',
            _attendance.where((a) => a.status == 'absent').length.toString(),
            Colors.red,
          ),
          _statItem(
            'Leave',
            _attendance.where((a) => a.status == 'leave').length.toString(),
            Colors.orange,
          ),
        ],
      ),
    );
  }

  Widget _statItem(String label, String val, Color color) {
    return Column(
      children: [
        Text(
          val,
          style: GoogleFonts.outfit(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 11, color: Colors.white24),
        ),
      ],
    );
  }

  Widget _buildHistoryCard(bool isDark) {
    return PremiumSalaryCard(
      title: 'REVISION HISTORY',
      subtitle: 'Audit trail of salary changes',
      value: '',
      icon: Icons.history_rounded,
      accentColor: const Color(0xFF8B5CF6),
      child: _history.isEmpty
          ? const Center(
              child: Text(
                'No history found',
                style: TextStyle(color: Colors.white24, fontSize: 12),
              ),
            )
          : Column(
              children: _history
                  .take(5)
                  .map((h) => _buildHistoryItem(h, isDark))
                  .toList(),
            ),
    );
  }

  Widget _buildHistoryItem(DaySalaryHistory h, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.trending_up_rounded,
              color: Colors.blue,
              size: 14,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '₹${h.newDailySalary.toStringAsFixed(0)}/day',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'From ${DateFormat('MMM dd, yyyy').format(DateTime.parse(h.effectiveFrom))}',
                  style: const TextStyle(fontSize: 10, color: Colors.white24),
                ),
              ],
            ),
          ),
          if (h.oldDailySalary != null)
            Text(
              '${(h.newDailySalary - h.oldDailySalary! >= 0 ? "+" : "")}${(h.newDailySalary - h.oldDailySalary!).toStringAsFixed(0)}',
              style: TextStyle(
                color: h.newDailySalary >= h.oldDailySalary!
                    ? Colors.green
                    : Colors.red,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPastPayrollSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PAST PAYROLLS',
          style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        if (_pastSalaries.isEmpty)
          const Text(
            'No past payrolls found',
            style: TextStyle(color: Colors.white24),
          ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 2.5,
          ),
          itemCount: _pastSalaries.length,
          itemBuilder: (context, index) {
            final s = _pastSalaries[index];
            return PremiumSalaryCard(
              title: DateFormat(
                'MMMM yyyy',
              ).format(DateTime.parse(s.salaryMonth)),
              value: '₹${s.finalSalary.toStringAsFixed(0)}',
              icon: Icons.assignment_turned_in_rounded,
              accentColor: Colors.white24,
              isGlass: false,
              child: Text(
                s.status.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  color: s.status == 'paid' ? Colors.green : Colors.orange,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _showEditSalaryDialog() async {
    final controller = TextEditingController(
      text: _currentDaySalary?.dailySalary.toStringAsFixed(0) ?? "",
    );
    DateTime selectedEffFrom = DateTime.now();

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0F172A),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(
              color: Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          title: Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.edit_calendar_rounded,
                    color: Colors.blue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Revise Daily Salary',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 22,
                  ),
                ),
              ],
            ),
          ),
          content: SizedBox(
            width: 450,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set the new daily rate for this employee. This will the source of truth for future payrolls.',
                  style: GoogleFonts.inter(fontSize: 13, color: Colors.white38),
                ),
                const SizedBox(height: 28),
                Text(
                  'New Daily Rate',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueAccent,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  style: GoogleFonts.outfit(
                    color: Colors.blue,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      Icons.currency_rupee_rounded,
                      color: Colors.blueAccent,
                    ),
                    hintText: 'e.g. 500',
                    hintStyle: TextStyle(color: Colors.white10),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.03),
                    contentPadding: const EdgeInsets.all(20),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Colors.blueAccent,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.02),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    title: Text(
                      'Effective From',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      DateFormat('MMMM dd, yyyy').format(selectedEffFrom),
                      style: GoogleFonts.inter(
                        color: Colors.blue.withValues(alpha: 0.7),
                        fontSize: 13,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.calendar_month_rounded,
                      color: Colors.white24,
                      size: 20,
                    ),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedEffFrom,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null)
                        setDialogState(() => selectedEffFrom = picked);
                    },
                  ),
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(color: Colors.white38),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  final rate = double.tryParse(controller.text);
                  if (rate == null) return;
                  await SupabaseService.updateDaySalary(
                    userId: _selectedEmployee!.id,
                    newRate: rate,
                    oldRate: _currentDaySalary?.dailySalary ?? 0.0,
                    effectiveFrom: DateFormat(
                      'yyyy-MM-dd',
                    ).format(selectedEffFrom),
                  );
                  if (context.mounted) Navigator.pop(context);
                  _loadEmployeeDetails();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                ),
                child: const Text(
                  'Update Rate',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generatePayroll() async {
    try {
      final monthly = MonthlySalary(
        employeeId: _selectedEmployee!.id,
        salaryMonth: DateFormat('yyyy-MM-01').format(_selectedMonth),
        totalWorkingDays: 22, // Should ideally be calculated or configured
        presentDays: _attendance.where((a) => a.status == 'present').length,
        calculatedSalary: _calculatedGross,
        advanceDeduction: _totalDeductions,
        finalSalary: _finalNet,
        status: 'pending',
      );

      await SupabaseService.submitMonthlySalary(
        monthly,
        _selectedAdvanceIds.toList(),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payroll generated successfully!')),
      );
      _loadEmployeeDetails();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to generate payroll: $e')));
    }
  }
}
