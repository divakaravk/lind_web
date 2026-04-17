import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/leave_request.dart';
import '../models/user_profile.dart';
import '../services/supabase_service.dart';

// Semantic colors (status chips)
const _kSuccess = Color(0xFF059669);
const _kError = Color(0xFFDC2626);
const _kWarning = Color(0xFFD97706);

const _kFontFamily = 'Inter';

class LeaveRequestScreen extends StatefulWidget {
  const LeaveRequestScreen({super.key});

  @override
  State<LeaveRequestScreen> createState() => _LeaveRequestScreenState();
}

class _LeaveRequestScreenState extends State<LeaveRequestScreen> {
  /// All pending requests (no date filter) — shown immediately.
  List<LeaveRequest> _pendingRequests = [];
  /// All approved/rejected — filtered by selected date when displaying.
  List<LeaveRequest> _allApprovedRequests = [];
  List<LeaveRequest> _allRejectedRequests = [];
  List<UserProfile> _users = [];
  bool _loading = true;
  String _error = '';
  bool _showForm = false;
  /// Admin: selected date; approved/rejected lists are filtered by this date when [_filterApprovedRejectedByDate] is true.
  DateTime _selectedListDate = DateTime.now();
  /// When true, approved/rejected sections show only requests overlapping [_selectedListDate]. When false, show all.
  bool _filterApprovedRejectedByDate = true;
  /// ID of leave request currently being approved/rejected (for loading state).
  String? _actionLeaveId;
  String? _selectedUserId;
  String _leaveType = 'Sick Leave';
  DateTime? _startDate;
  DateTime? _endDate;
  final _reasonController = TextEditingController();

  static const _leaveTypes = ['Sick Leave', 'Casual Leave', 'Emergency Leave', 'Medical Leave', 'Personal Leave', 'Family Emergency'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  /// True if the leave request's date range includes [date] (yyyy-MM-dd).
  static bool _requestOverlapsDate(LeaveRequest r, String dateStr) {
    return dateStr.compareTo(r.startDate) >= 0 && dateStr.compareTo(r.endDate) <= 0;
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    setState(() => _error = '');
    try {
      // Load all pending, all approved, all rejected; filter approved/rejected by selected date when displaying.
      final results = await Future.wait([
        SupabaseService.getLeaveRequests(status: 'pending'),
        SupabaseService.getLeaveRequests(status: 'approved'),
        SupabaseService.getLeaveRequests(status: 'rejected'),
        SupabaseService.getUsers(),
      ]);
      final allPending = results[0] as List<LeaveRequest>;
      final allApproved = results[1] as List<LeaveRequest>;
      final allRejected = results[2] as List<LeaveRequest>;
      final users = results[3] as List<UserProfile>;
      if (mounted) {
        setState(() {
          _pendingRequests = allPending;
          _allApprovedRequests = allApproved;
          _allRejectedRequests = allRejected;
          _users = users;
          _loading = false;
          _error = '';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _submitRequest() async {
    if (_selectedUserId == null || _startDate == null || _endDate == null) return;
    try {
      await SupabaseService.insertLeaveRequest(
        userId: _selectedUserId!,
        leaveType: _leaveType,
        startDate: DateFormat('yyyy-MM-dd').format(_startDate!),
        endDate: DateFormat('yyyy-MM-dd').format(_endDate!),
        reason: _reasonController.text.isEmpty ? null : _reasonController.text,
      );
      setState(() {
        _showForm = false;
        _reasonController.clear();
        _selectedUserId = null;
        _startDate = null;
        _endDate = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _updateStatus(String id, String status) async {
    setState(() => _actionLeaveId = id);
    setState(() => _error = '');
    try {
      await SupabaseService.updateLeaveStatus(id, status);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(status == 'approved' ? 'Leave approved.' : 'Leave rejected.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _actionLeaveId = null);
    }
  }

  int get _pendingCount => _pendingRequests.length;
  List<LeaveRequest> get _approvedRequests {
    if (!_filterApprovedRejectedByDate) return _allApprovedRequests;
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedListDate);
    return _allApprovedRequests.where((r) => _requestOverlapsDate(r, dateStr)).toList();
  }
  List<LeaveRequest> get _rejectedRequests {
    if (!_filterApprovedRejectedByDate) return _allRejectedRequests;
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedListDate);
    return _allRejectedRequests.where((r) => _requestOverlapsDate(r, dateStr)).toList();
  }
  int get _approvedCount => _approvedRequests.length;
  int get _rejectedCount => _rejectedRequests.length;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 800;
        final isDark = theme.brightness == Brightness.dark;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero header — solid in dark mode (like reference), gradient in light
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 28),
                    decoration: BoxDecoration(
                      color: isDark ? cs.surface : null,
                      gradient: isDark ? null : const LinearGradient(
                        colors: [
                          Color(0xFFE0F2FE),
                          Color(0xFFBAE6FD),
                          Color(0xFF7DD3FC),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: isDark ? Border.all(color: cs.outline.withValues(alpha: 0.5)) : null,
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: cs.primary.withValues(alpha: 0.15),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (isDark) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(Icons.calendar_month_rounded, color: cs.primary, size: 28),
                          ),
                          const SizedBox(width: 20),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Leave Requests',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: cs.onSurface,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'View and manage leave requests. Pending, approved, and rejected requests are listed below.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: cs.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_showForm)
                          FilledButton.icon(
                            onPressed: () => setState(() => _showForm = true),
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: const Text('New request'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                              backgroundColor: cs.primary,
                              foregroundColor: cs.onPrimary,
                            ),
                          )
                        else
                          TextButton.icon(
                            onPressed: () => setState(() => _showForm = false),
                            icon: Icon(Icons.close_rounded, size: 18, color: cs.onSurfaceVariant),
                            label: Text('Cancel', style: TextStyle(fontFamily: _kFontFamily, color: cs.onSurfaceVariant)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Filters + stats bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cs.outline),
                      boxShadow: [
                        BoxShadow(
                          color: cs.shadow.withValues(alpha: 0.06),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: isWide
                        ? Row(
                            children: [
                              _buildDateSelector(),
                              const SizedBox(width: 24),
                              _buildApprovedRejectedFilter(),
                              const SizedBox(width: 40),
                              Expanded(
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 16,
                                  runSpacing: 10,
                                  children: [
                                    _buildStatChip('Pending', _pendingCount, _kWarning),
                                    _buildStatChip('Approved', _approvedCount, _kSuccess),
                                    _buildStatChip('Rejected', _rejectedCount, _kError),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildDateSelector(),
                              const SizedBox(height: 16),
                              _buildApprovedRejectedFilter(),
                              const SizedBox(height: 20),
                              Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                children: [
                                  _buildStatChip('Pending', _pendingCount, _kWarning),
                                  _buildStatChip('Approved', _approvedCount, _kSuccess),
                                  _buildStatChip('Rejected', _rejectedCount, _kError),
                                ],
                              ),
                            ],
                          ),
                  ),

                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildErrorBanner(),
                  ],
                  if (_showForm) ...[
                    const SizedBox(height: 24),
                    _buildForm(isWide),
                  ],
                  const SizedBox(height: 28),
                  if (_loading)
                    _skeletonList()
                  else if (_pendingRequests.isEmpty && _approvedRequests.isEmpty && _rejectedRequests.isEmpty)
                    _buildEmptyState()
                  else
                    _buildRequestCards(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDateSelector() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final today = DateTime.now();
    final isToday = _selectedListDate.year == today.year &&
        _selectedListDate.month == today.month &&
        _selectedListDate.day == today.day;
    final yesterday = today.subtract(const Duration(days: 1));
    final isYesterday = _selectedListDate.year == yesterday.year &&
        _selectedListDate.month == yesterday.month &&
        _selectedListDate.day == yesterday.day;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('View date:', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
        const SizedBox(width: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'today', label: Text('Today'), icon: Icon(Icons.today_rounded, size: 18)),
            ButtonSegment(value: 'yesterday', label: Text('Yesterday'), icon: Icon(Icons.history_rounded, size: 18)),
            ButtonSegment(value: 'pick', label: Text('Pick date'), icon: Icon(Icons.calendar_month_rounded, size: 18)),
          ],
          selected: { isToday ? 'today' : isYesterday ? 'yesterday' : 'pick' },
          onSelectionChanged: (Set<String> selected) async {
            if (selected.contains('today')) {
              setState(() => _selectedListDate = today);
            } else if (selected.contains('yesterday')) {
              setState(() => _selectedListDate = yesterday);
            } else {
              final d = await showDatePicker(
                context: context,
                initialDate: _selectedListDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (d != null) setState(() => _selectedListDate = d);
            }
          },
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cs.outline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_today_rounded, size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Text(
                DateFormat('EEE, MMM d, yyyy').format(_selectedListDate),
                style: theme.textTheme.titleSmall?.copyWith(color: cs.primary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildApprovedRejectedFilter() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Approved/Rejected:', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
        const SizedBox(width: 10),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('By date'), icon: Icon(Icons.calendar_today_rounded, size: 16)),
            ButtonSegment(value: false, label: Text('All'), icon: Icon(Icons.list_rounded, size: 16)),
          ],
          selected: {_filterApprovedRejectedByDate},
          onSelectionChanged: (Set<bool> selected) {
            setState(() => _filterApprovedRejectedByDate = selected.first);
          },
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
          ),
        ),
      ],
    );
  }

  Widget _buildStatChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 4,
                  offset: Offset.zero,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kError.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kError.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: _kError, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(_error, style: theme.textTheme.bodyMedium?.copyWith(color: _kError))),
        ],
      ),
    );
  }

  Widget _skeletonList() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: List.generate(4, (i) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          height: 100,
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outline),
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.5), shape: BoxShape.circle),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(height: 14, width: 140, decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(4))),
                    const SizedBox(height: 8),
                    Container(height: 10, width: 200, decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(4))),
                  ],
                ),
              ),
              Container(height: 24, width: 80, decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(6))),
            ],
          ),
        ),
      )),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy_rounded, size: 56, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
          const SizedBox(height: 16),
          Text(
            'No leave requests',
            style: theme.textTheme.titleSmall?.copyWith(fontSize: 16, color: cs.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            'No leave requests for ${DateFormat('EEE, MMM d').format(_selectedListDate)}. Create one or pick another date.',
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => setState(() => _showForm = true),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New request'),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCards() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatusSection('Pending', _pendingRequests, _kWarning, true),
        const SizedBox(height: 28),
        _buildStatusSection('Approved', _approvedRequests, _kSuccess, false),
        const SizedBox(height: 28),
        _buildStatusSection('Rejected', _rejectedRequests, _kError, false),
      ],
    );
  }

  Widget _buildStatusSection(
    String title,
    List<LeaveRequest> items,
    Color accentColor,
    bool showActions,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline),
        boxShadow: [
          BoxShadow(
            color: cs.shadow.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 24,
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 14),
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: cs.onSurface),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${items.length}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: accentColor,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.outline.withValues(alpha: 0.8)),
              ),
              child: Text(
                'No $title requests',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 14, color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            )
          else
            ...items.map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _LeaveRequestCard(
                    request: r,
                    actionLeaveId: _actionLeaveId,
                    accentColor: accentColor,
                    showActions: showActions,
                    onApprove: () => _updateStatus(r.id, 'approved'),
                    onReject: () => _updateStatus(r.id, 'rejected'),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildForm(bool isWide) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline),
        boxShadow: [
          BoxShadow(color: cs.shadow.withValues(alpha: 0.1), blurRadius: 20, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.add_circle_outline_rounded, color: cs.primary, size: 22),
              const SizedBox(width: 10),
              Text('New leave request', style: theme.textTheme.titleLarge?.copyWith(fontSize: 18, color: cs.onSurface)),
            ],
          ),
          const SizedBox(height: 24),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: 'Employee',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                    value: _selectedUserId,
                    items: _users.map((u) => DropdownMenuItem(value: u.id, child: Text(u.userName ?? u.userEmail ?? u.id))).toList(),
                    onChanged: (v) => setState(() => _selectedUserId = v),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: 'Leave type',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                    value: _leaveType,
                    items: _leaveTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (v) => setState(() => _leaveType = v ?? _leaveType),
                  ),
                ),
              ],
            )
          else
            Column(
              children: [
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'Employee',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                  value: _selectedUserId,
                  items: _users.map((u) => DropdownMenuItem(value: u.id, child: Text(u.userName ?? u.userEmail ?? u.id))).toList(),
                  onChanged: (v) => setState(() => _selectedUserId = v),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'Leave type',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                  value: _leaveType,
                  items: _leaveTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) => setState(() => _leaveType = v ?? _leaveType),
                ),
              ],
            ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _startDate ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (d != null) setState(() => _startDate = d);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Start date',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      suffixIcon: const Icon(Icons.calendar_today_rounded, size: 20),
                    ),
                    child: Text(_startDate == null ? 'Select' : DateFormat('MMM d, yyyy').format(_startDate!), style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _endDate ?? _startDate ?? DateTime.now(),
                      firstDate: _startDate ?? DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (d != null) setState(() => _endDate = d);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'End date',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      suffixIcon: const Icon(Icons.calendar_today_rounded, size: 20),
                    ),
                    child: Text(_endDate == null ? 'Select' : DateFormat('MMM d, yyyy').format(_endDate!), style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _reasonController,
            decoration: InputDecoration(
              labelText: 'Reason (optional)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              alignLabelWithHint: true,
            ),
            maxLines: 2,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _submitRequest,
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text('Submit request'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              backgroundColor: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

}

class _LeaveRequestCard extends StatelessWidget {
  const _LeaveRequestCard({
    required this.request,
    required this.actionLeaveId,
    required this.accentColor,
    required this.showActions,
    required this.onApprove,
    required this.onReject,
  });

  final LeaveRequest request;
  final String? actionLeaveId;
  final Color accentColor;
  final bool showActions;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isActioning = actionLeaveId == request.id;
    var initials = (request.userName ?? request.userEmail ?? '?')
        .split(' ')
        .map((s) => s.isNotEmpty ? s[0] : '')
        .take(2)
        .join()
        .toUpperCase();
    if (initials.isEmpty) initials = '?';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outline),
          boxShadow: [
            BoxShadow(
              color: cs.shadow.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              shape: BoxShape.circle,
              border: Border.all(color: cs.outline),
            ),
            alignment: Alignment.center,
            child: Text(
              initials.isNotEmpty ? initials : '?',
              style: theme.textTheme.titleSmall?.copyWith(color: cs.primary, fontSize: 16),
            ),
          ),
          const SizedBox(width: 16),
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(request.userName ?? request.userId, style: theme.textTheme.titleSmall?.copyWith(color: cs.onSurface)),
                    if (request.userEmail != null && request.userEmail!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text('•', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(width: 8),
                      Text(request.userEmail!, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _chip(context, Icons.category_outlined, request.leaveType, cs.onSurfaceVariant),
                    _chip(context, Icons.date_range_rounded, '${request.startDate} – ${request.endDate}', cs.onSurfaceVariant),
                  ],
                ),
                if (request.reason != null && request.reason!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(request.reason!, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          // Status + actions
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  request.status.toUpperCase(),
                  style: theme.textTheme.titleSmall?.copyWith(fontSize: 11, color: accentColor, letterSpacing: 0.5),
                ),
              ),
              if (showActions) ...[
                const SizedBox(height: 12),
                if (isActioning)
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.tonal(
                        onPressed: onApprove,
                        style: FilledButton.styleFrom(
                          backgroundColor: _kSuccess.withValues(alpha: 0.15),
                          foregroundColor: _kSuccess,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        ),
                        child: const Text('Approve'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: onReject,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _kError,
                          side: BorderSide(color: _kError.withValues(alpha: 0.5)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        ),
                        child: const Text('Reject'),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ],
      ),
    ),
    );
  }

  Widget _chip(BuildContext context, IconData icon, String label, Color color) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}
