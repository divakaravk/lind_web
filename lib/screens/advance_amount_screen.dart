import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/salary_advance.dart';
import '../models/user_profile.dart';
import '../services/supabase_service.dart';

class AdvanceAmountScreen extends StatefulWidget {
  const AdvanceAmountScreen({super.key});

  @override
  State<AdvanceAmountScreen> createState() => _AdvanceAmountScreenState();
}

class _AdvanceAmountScreenState extends State<AdvanceAmountScreen> {
  List<SalaryAdvance> _advances = [];
  List<UserProfile> _users = [];
  bool _loading = true;
  String _error = '';
  bool _showForm = false;
  String? _selectedEmployeeId;
  String? _filterEmployeeId; // null = All Employees
  DateTime? _filterFrom;
  DateTime? _filterTo;
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  DateTime _requestDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final advances = await SupabaseService.getSalaryAdvances(
        employeeId: _filterEmployeeId,
        monthStart: _filterFrom != null ? DateFormat('yyyy-MM-dd').format(_filterFrom!) : null,
        monthEnd: _filterTo != null ? DateFormat('yyyy-MM-dd').format(_filterTo!) : null,
      );
      final users = await SupabaseService.getUsers();
      if (mounted) {
        setState(() {
          _advances = advances;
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

  Future<void> _submitAdvance() async {
    if (_selectedEmployeeId == null) return;
    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) return;
    try {
      await SupabaseService.insertSalaryAdvance(
        employeeId: _selectedEmployeeId!,
        amount: amount,
        requestDate: DateFormat('yyyy-MM-dd').format(_requestDate),
        reason: _reasonController.text.isEmpty ? null : _reasonController.text,
      );
      if (mounted) {
        setState(() {
          _showForm = false;
          _amountController.clear();
          _reasonController.clear();
          _selectedEmployeeId = null;
        });
        _load();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  /// Total amount for the current filtered list.
  double get _totalAmount => _advances.fold(0, (sum, a) => sum + a.amount);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header — solid in dark, consistent with Employee List / Leave Request
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 28),
                    decoration: BoxDecoration(
                      color: isDark ? cs.surface : null,
                      gradient: isDark ? null : const LinearGradient(
                        colors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD), Color(0xFF7DD3FC)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: isDark ? Border.all(color: cs.outline.withValues(alpha: 0.5)) : null,
                      boxShadow: isDark ? null : [
                        BoxShadow(color: cs.primary.withValues(alpha: 0.12), blurRadius: 20, offset: const Offset(0, 6)),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.request_quote_rounded, color: cs.primary, size: 28),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Salary Advance',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: cs.onSurface,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Raise advances and view them employee-wise. Filter by date range or employee.',
                                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (!_showForm)
                          FilledButton.icon(
                            onPressed: () => setState(() => _showForm = true),
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: const Text('New advance'),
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
                            label: Text('Cancel', style: TextStyle(color: cs.onSurfaceVariant)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (_error.isNotEmpty) ...[
                    _buildErrorBanner(theme, cs),
                    const SizedBox(height: 20),
                  ],

                  if (_showForm) ...[
                    _buildForm(theme, cs, isWide),
                    const SizedBox(height: 28),
                  ],

                  // Filters + summary
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cs.outline),
                      boxShadow: [BoxShadow(color: cs.shadow.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: isWide
                        ? Row(
                            children: [
                              _buildDateFilters(theme, cs),
                              const SizedBox(width: 24),
                              _buildEmployeeFilter(theme, cs),
                              const Spacer(),
                              _buildSummaryChip(theme, cs),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildDateFilters(theme, cs),
                              const SizedBox(height: 16),
                              _buildEmployeeFilter(theme, cs),
                              const SizedBox(height: 16),
                              _buildSummaryChip(theme, cs),
                            ],
                          ),
                  ),
                  const SizedBox(height: 24),

                  if (_loading)
                    _buildSkeleton(theme, cs)
                  else if (_advances.isEmpty)
                    _buildEmptyState(theme, cs)
                  else
                    _buildList(theme, cs),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildErrorBanner(ThemeData theme, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFDC2626).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(_error, style: theme.textTheme.bodyMedium?.copyWith(color: const Color(0xFFDC2626)))),
        ],
      ),
    );
  }

  Widget _buildForm(ThemeData theme, ColorScheme cs, bool isWide) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline),
        boxShadow: [BoxShadow(color: cs.shadow.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.add_circle_outline_rounded, color: cs.primary, size: 22),
              const SizedBox(width: 10),
              Text('New advance', style: theme.textTheme.titleLarge?.copyWith(color: cs.onSurface)),
            ],
          ),
          const SizedBox(height: 24),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedEmployeeId,
                    decoration: InputDecoration(
                      labelText: 'Employee',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: cs.surface,
                    ),
                    items: _users.map((u) => DropdownMenuItem(value: u.id, child: Text(u.userName ?? u.userEmail ?? u.id))).toList(),
                    onChanged: (v) => setState(() => _selectedEmployeeId = v),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    decoration: InputDecoration(
                      labelText: 'Amount',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: cs.surface,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Request date',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: cs.surface,
                    ),
                    child: InkWell(
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _requestDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) setState(() => _requestDate = d);
                      },
                      child: Text(DateFormat('MMM d, yyyy').format(_requestDate), style: theme.textTheme.bodyLarge?.copyWith(color: cs.onSurface)),
                    ),
                  ),
                ),
              ],
            )
          else
            Column(
              children: [
                DropdownButtonFormField<String>(
                  value: _selectedEmployeeId,
                  decoration: InputDecoration(labelText: 'Employee', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: cs.surface),
                  items: _users.map((u) => DropdownMenuItem(value: u.id, child: Text(u.userName ?? u.userEmail ?? u.id))).toList(),
                  onChanged: (v) => setState(() => _selectedEmployeeId = v),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _amountController,
                  decoration: InputDecoration(labelText: 'Amount', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: cs.surface),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 16),
                InputDecorator(
                  decoration: InputDecoration(labelText: 'Request date', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: cs.surface),
                  child: InkWell(
                    onTap: () async {
                      final d = await showDatePicker(context: context, initialDate: _requestDate, firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 365)));
                      if (d != null) setState(() => _requestDate = d);
                    },
                    child: Text(DateFormat('MMM d, yyyy').format(_requestDate), style: theme.textTheme.bodyLarge?.copyWith(color: cs.onSurface)),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          TextField(
            controller: _reasonController,
            decoration: InputDecoration(
              labelText: 'Reason (optional)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: cs.surface,
            ),
            maxLines: 2,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _submitAdvance,
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text('Create advance'),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), backgroundColor: cs.primary, foregroundColor: cs.onPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilters(ThemeData theme, ColorScheme cs) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Date range:', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
        const SizedBox(width: 12),
        SizedBox(
          width: 140,
          child: InputDecorator(
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true,
              fillColor: cs.surfaceContainerHighest,
            ),
            child: InkWell(
              onTap: () async {
                final d = await showDatePicker(context: context, initialDate: _filterFrom ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
                if (d != null) setState(() { _filterFrom = d; _load(); });
              },
              child: Text(_filterFrom != null ? DateFormat('MMM d').format(_filterFrom!) : 'From', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 140,
          child: InputDecorator(
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true,
              fillColor: cs.surfaceContainerHighest,
            ),
            child: InkWell(
              onTap: () async {
                final d = await showDatePicker(context: context, initialDate: _filterTo ?? DateTime.now(), firstDate: _filterFrom ?? DateTime(2020), lastDate: DateTime.now());
                if (d != null) setState(() { _filterTo = d; _load(); });
              },
              child: Text(_filterTo != null ? DateFormat('MMM d').format(_filterTo!) : 'To', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        TextButton(
          onPressed: () => setState(() { _filterFrom = null; _filterTo = null; _load(); }),
          child: const Text('Clear'),
        ),
      ],
    );
  }

  Widget _buildEmployeeFilter(ThemeData theme, ColorScheme cs) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Employee:', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: cs.surfaceContainerHighest, border: Border.all(color: cs.outline), borderRadius: BorderRadius.circular(10)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: _filterEmployeeId,
              hint: Text('All Employees', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              isExpanded: false,
              items: [
                DropdownMenuItem<String?>(value: null, child: Text('All Employees', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface))),
                ..._users.map((u) => DropdownMenuItem(value: u.id, child: Text(u.userName ?? u.userEmail ?? u.id, style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)))),
              ],
              onChanged: (v) => setState(() { _filterEmployeeId = v; _load(); }),
            ),
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: Icon(Icons.refresh_rounded, color: cs.onSurfaceVariant),
          onPressed: _loading ? null : _load,
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  Widget _buildSummaryChip(ThemeData theme, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.summarize_rounded, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          Text('Total: ', style: theme.textTheme.labelLarge?.copyWith(color: cs.onSurface)),
          Text(NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(_totalAmount), style: theme.textTheme.titleMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildSkeleton(ThemeData theme, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: cs.outline)),
      child: Column(
        children: List.generate(6, (i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Container(height: 12, width: 120, decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 16),
              Container(height: 12, width: 80, decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 16),
              Container(height: 12, width: 100, decoration: BoxDecoration(color: cs.outline.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(4))),
            ],
          ),
        )),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: cs.outline)),
      child: Column(
        children: [
          Icon(Icons.request_quote_rounded, size: 56, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
          const SizedBox(height: 16),
          Text('No advances in this range', style: theme.textTheme.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text('Adjust filters or create a new advance.', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildList(ThemeData theme, ColorScheme cs) {
    final headerStyle = theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 1, color: cs.onSurfaceVariant);
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline),
        boxShadow: [BoxShadow(color: cs.shadow.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Table header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            color: cs.surfaceContainerHighest,
            child: Row(
              children: [
                Expanded(flex: 2, child: Text('EMPLOYEE', style: headerStyle)),
                Expanded(child: Text('AMOUNT', style: headerStyle)),
                Expanded(child: Text('REQUEST DATE', style: headerStyle)),
                SizedBox(width: 90, child: Text('STATUS', style: headerStyle)),
                Expanded(child: Text('REASON', style: headerStyle)),
              ],
            ),
          ),
          ...List.generate(_advances.length, (i) {
            final a = _advances[i];
            final isLast = i == _advances.length - 1;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              decoration: BoxDecoration(border: isLast ? null : Border(bottom: BorderSide(color: cs.outline.withValues(alpha: 0.5)))),
              child: Row(
                children: [
                  Expanded(flex: 2, child: Text(a.employeeName ?? a.employeeId, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: cs.onSurface))),
                  Expanded(child: Text(NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(a.amount), style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface))),
                  Expanded(child: Text(a.requestDate, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                  SizedBox(
                    width: 90,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: a.status == 'approved' ? const Color(0xFF059669).withValues(alpha: 0.15) : const Color(0xFFD97706).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(a.status, style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurface, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  Expanded(child: Text(a.reason ?? '—', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
