import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/supabase_service.dart';

/// Set before navigating to /edit-employee so edit screen knows which employee to load.
String? employeeIdToEdit;

const _kSuccess = Color(0xFF059669);
const _kError = Color(0xFFDC2626);
const _kPageSize = 12;

// Colorful avatar palette (coral, light blue, purple, orange, teal)
const _kAvatarColors = [
  Color(0xFFE07A7A),
  Color(0xFF7AAEE0),
  Color(0xFF9B7AE0),
  Color(0xFFE0A87A),
  Color(0xFF7AE0C4),
];
// Role badge colors: Employee=blue, Manager=purple, Admin=orange
const _kRoleEmployeeBg = Color(0xFF93C5FD);
const _kRoleManagerBg = Color(0xFFC4B5FD);
const _kRoleAdminBg = Color(0xFFFCD34D);

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key, this.onNavigate});

  /// Called when user taps Edit (navigate to /edit-employee). Parent should pass AppShell's navigate.
  final void Function(String route)? onNavigate;

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  List<UserProfile> _all = [];
  List<UserProfile> _filtered = [];
  bool _loading = true;
  String _error = '';
  String _searchQuery = '';
  bool? _activeFilter; // null = all, true = active, false = inactive
  String? _roleFilter; // null = All Roles
  String? _departmentFilter; // null = All Departments
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final list = await SupabaseService.listAllEmployees(activeOnly: _activeFilter);
      if (!mounted) return;
      setState(() {
        _all = list;
        _applyFilter();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
        _loading = false;
      });
    }
  }

  void _applyFilter() {
    var list = _all;
    if (_roleFilter != null) {
      list = list.where((e) => (e.userRole ?? e.department) == _roleFilter).toList();
    }
    if (_departmentFilter != null) {
      list = list.where((e) => (e.department ?? e.userRole) == _departmentFilter).toList();
    }
    final q = _searchQuery.trim().toLowerCase();
    _filtered = list.where((e) {
      final name = (e.userName ?? '').toLowerCase();
      final role = (e.userRole ?? '').toLowerCase();
      final email = (e.userEmail ?? '').toLowerCase();
      final dept = (e.department ?? '').toLowerCase();
      if (q.isEmpty) return true;
      return name.contains(q) || role.contains(q) || email.contains(q) || dept.contains(q);
    }).toList();
    _page = 0;
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
      _applyFilter();
    });
  }

  void _onActiveFilterChanged(bool? value) {
    setState(() => _activeFilter = value);
    _load();
  }

  List<String> get _roles {
    final set = <String>{};
    for (final e in _all) {
      final r = e.userRole ?? e.department;
      if (r != null && r.isNotEmpty) set.add(r);
    }
    return set.toList()..sort();
  }

  List<String> get _departments {
    final set = <String>{};
    for (final e in _all) {
      final d = e.department ?? e.userRole;
      if (d != null && d.isNotEmpty) set.add(d);
    }
    return set.toList()..sort();
  }

  int get _totalPages => (_filtered.length / _kPageSize).ceil().clamp(1, 999999);
  List<UserProfile> get _pagedList {
    final start = _page * _kPageSize;
    if (start >= _filtered.length) return [];
    final end = (start + _kPageSize).clamp(0, _filtered.length);
    return _filtered.sublist(start, end);
  }

  static String _lastActiveText(String? updatedAt) {
    if (updatedAt == null || updatedAt.isEmpty) return '—';
    try {
      final dt = DateTime.tryParse(updatedAt);
      if (dt == null) return '—';
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
      if (diff.inHours < 24) return '${diff.inHours} hour${diff.inHours == 1 ? '' : 's'} ago';
      if (diff.inDays < 7) return '${diff.inDays} days ago';
      return '${diff.inDays} days ago';
    } catch (_) {
      return '—';
    }
  }

  static Color _avatarColorForIndex(int index) {
    return _kAvatarColors[index % _kAvatarColors.length];
  }

  void _navigateToEdit(UserProfile employee) {
    employeeIdToEdit = employee.id;
    // Callback is set by parent (AppShell) via a way to navigate with edit id.
    // We use a static so the parent can read it when building /edit-employee body.
  }

  Future<void> _deleteEmployee(UserProfile employee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete employee'),
        content: Text(
          'Are you sure you want to remove ${employee.userName ?? 'this employee'}? This action cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kError),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await SupabaseService.deleteEmployee(employee.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Employee removed.'),
          backgroundColor: _kSuccess,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: _kError,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 24),
              if (_error.isNotEmpty) _buildErrorBanner(),
              _buildToolbar(context),
              const SizedBox(height: 20),
              if (_loading)
                const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
              else if (_filtered.isEmpty)
                _buildEmpty(context)
              else
                _buildList(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.people_rounded, color: cs.primary, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Employee list', style: theme.textTheme.headlineSmall?.copyWith(color: cs.onSurface, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'View, edit, activate or deactivate, and remove employees.',
                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _kError.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kError.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: _kError, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _error,
              style: theme.textTheme.bodyMedium?.copyWith(color: _kError, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 280,
          child: TextField(
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search by name, email, role…',
              prefixIcon: const Icon(Icons.search_rounded, size: 22),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              isDense: true,
            ),
          ),
        ),
        _FilterTab(
          label: 'All',
          selected: _activeFilter == null,
          onTap: () => _onActiveFilterChanged(null),
        ),
        _FilterTab(
          label: 'Active',
          selected: _activeFilter == true,
          onTap: () => _onActiveFilterChanged(true),
        ),
        _FilterTab(
          label: 'Inactive',
          selected: _activeFilter == false,
          onTap: () => _onActiveFilterChanged(false),
        ),
        const SizedBox(width: 16),
        _DropdownFilter<String?>(
          value: _roleFilter,
          hint: 'All Roles',
          items: [
            DropdownMenuItem(value: null, child: Text('All Roles', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface))),
            ..._roles.map((r) => DropdownMenuItem(value: r, child: Text(r, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface)))),
          ],
          onChanged: (v) => setState(() {
            _roleFilter = v;
            _applyFilter();
          }),
        ),
        _DropdownFilter<String?>(
          value: _departmentFilter,
          hint: 'All Departments',
          items: [
            DropdownMenuItem(value: null, child: Text('All Departments', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface))),
            ..._departments.map((d) => DropdownMenuItem(value: d, child: Text(d, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface)))),
          ],
          onChanged: (v) => setState(() {
            _departmentFilter = v;
            _applyFilter();
          }),
        ),
        IconButton(
          icon: Icon(Icons.refresh_rounded, color: Theme.of(context).colorScheme.onSurfaceVariant),
          onPressed: _loading ? null : _load,
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outline)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 32),
        child: Column(
          children: [
            Icon(Icons.person_search_rounded, size: 64, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isEmpty ? 'No employees yet' : 'No matching employees',
              style: theme.textTheme.titleMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final total = _filtered.length;
    final start = _page * _kPageSize + 1;
    final end = (start + _kPageSize - 1).clamp(1, total);
    final tableHeaderStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 1.0,
      color: cs.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          color: cs.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outline)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  color: cs.surfaceContainerHighest,
                  child: Row(
                    children: [
                      Expanded(flex: 2, child: Text('NAME', style: tableHeaderStyle)),
                      Expanded(flex: 2, child: Text('EMAIL', style: tableHeaderStyle)),
                      SizedBox(width: 100, child: Center(child: Text('ROLE', style: tableHeaderStyle))),
                      SizedBox(width: 90, child: Text('STATUS', style: tableHeaderStyle)),
                      SizedBox(width: 100, child: Text('LAST ACTIVE', style: tableHeaderStyle)),
                      const SizedBox(width: 80),
                    ],
                  ),
                ),
                ...List.generate(_pagedList.length, (i) {
                  final e = _pagedList[i];
                  final globalIndex = _page * _kPageSize + i;
                  final isLast = i == _pagedList.length - 1;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        _navigateToEdit(e);
                        widget.onNavigate?.call('/edit-employee');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        decoration: BoxDecoration(
                          border: isLast ? null : Border(bottom: BorderSide(color: cs.outline.withValues(alpha: 0.6))),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: _avatarColorForIndex(globalIndex),
                                    child: Text(_initials(e.userName), style: theme.textTheme.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(e.userName ?? '—', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface)),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(e.userEmail ?? '—', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface)),
                            ),
                            SizedBox(
                              width: 100,
                              child: Center(child: _RoleBadge(role: e.userRole)),
                            ),
                            SizedBox(
                              width: 90,
                              child: _StatusWithDot(active: e.userActive ?? false),
                            ),
                            SizedBox(
                              width: 100,
                              child: Text(_lastActiveText(e.updatedAt), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                            ),
                            SizedBox(
                              width: 80,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _ActionButton(
                                    icon: Icons.edit_outlined,
                                    tooltip: 'Edit',
                                    onPressed: () {
                                      _navigateToEdit(e);
                                      widget.onNavigate?.call('/edit-employee');
                                    },
                                  ),
                                  _ActionButton(
                                    icon: Icons.delete_outline_rounded,
                                    tooltip: 'Delete',
                                    onPressed: () => _deleteEmployee(e),
                                    isDestructive: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildPagination(context, total, start, end),
      ],
    );
  }

  static String _initials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, 1).toUpperCase();
  }

  Widget _buildPagination(BuildContext context, int total, int start, int end) {
    if (total == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Showing $start to $end of $total results',
          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: _page > 0 ? () => setState(() => _page--) : null,
              child: const Text('Previous'),
            ),
            const SizedBox(width: 8),
            Material(
              color: cs.primary,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                child: Text('${_page + 1}', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: cs.onPrimary)),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _page < _totalPages - 1 ? () => setState(() => _page++) : null,
              child: const Text('Next'),
            ),
          ],
        ),
      ],
    );
  }

}

class _FilterTab extends StatelessWidget {
  const _FilterTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Material(
      color: selected ? cs.primary : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: selected ? cs.onPrimary : cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _DropdownFilter<T> extends StatelessWidget {
  const _DropdownFilter({
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  final T? value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final void Function(T?) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          items: items,
          onChanged: onChanged,
          isExpanded: false,
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});

  final String? role;

  static String _label(String? r) {
    switch (r?.toLowerCase()) {
      case 'admin': return 'Admin';
      case 'manager': return 'Manager';
      case 'supervisor': return 'Supervisor';
      default: return 'Employee';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final label = _label(role);
    Color bg;
    switch (role?.toLowerCase()) {
      case 'admin':
        bg = _kRoleAdminBg;
        break;
      case 'manager':
        bg = _kRoleManagerBg;
        break;
      default:
        bg = _kRoleEmployeeBg;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface)),
    );
  }
}

class _StatusWithDot extends StatelessWidget {
  const _StatusWithDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final color = active ? _kSuccess : _kError;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          active ? 'Active' : 'Inactive',
          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurface, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isDestructive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: IconButton(
        icon: Icon(icon, size: 20, color: isDestructive ? _kError : cs.onSurfaceVariant),
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: isDestructive ? _kError : cs.onSurfaceVariant,
        ),
      ),
    );
  }
}
