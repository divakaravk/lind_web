import 'package:flutter/material.dart';

/// Production-style drawer: brand header, user block, MAIN / USER sections, refined nav and footer.
class AppDrawer extends StatefulWidget {
  const AppDrawer({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    required this.onLogout,
  });

  final String currentRoute;
  final void Function(String route) onNavigate;
  final VoidCallback onLogout;

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  bool _employeeExpanded = true;
  bool _settingsExpanded = false;

  static const _fontFamily = 'Inter';
  static const _primary = Color(0xFF0F172A);
  static const _primaryLight = Color(0xFF1E293B);
  static const _accent = Color(0xFF2563EB);
  static const _accentDark = Color(0xFF1D4ED8);
  static const _accentLight = Color(0xFFEFF6FF);
  static const _surface = Color(0xFFF8FAFC);
  static const _outline = Color(0xFFE2E8F0);
  static const _onVariant = Color(0xFF64748B);
  static const _muted = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: 300,
      backgroundColor: _surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(16)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            decoration: BoxDecoration(
              color: _surface,
              border: Border(right: BorderSide(color: _outline.withValues(alpha: 0.8), width: 1)),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context),
                _buildUserBlock(context),
                Expanded(
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      scrollbars: true,
                      overscroll: false,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _sectionLabel('MAIN'),
                          _navItem(Icons.dashboard_rounded, 'Dashboard', '/', isSub: false),
                          _navItem(Icons.message_outlined, 'Message', '/message', isSub: false, badge: true),
                          _expandable(
                            label: 'Employee',
                            icon: Icons.people_outline,
                            expanded: _employeeExpanded,
                            subRoutes: const ['/create-employee', '/employee-list', '/edit-employee', '/payroll', '/salary', '/attendance', '/statistics'],
                            onToggle: () => setState(() => _employeeExpanded = !_employeeExpanded),
                            children: [
                              _navItem(Icons.person_add_rounded, 'Add Employee', '/create-employee', isSub: true),
                              _navItem(Icons.people_rounded, 'Employee List', '/employee-list', isSub: true),
                              _navItem(Icons.payments_outlined, 'Payroll', '/payroll', isSub: true),
                              _navItem(Icons.currency_rupee_rounded, 'Salary', '/salary', isSub: true),
                              _navItem(Icons.event_note_outlined, 'Attendance', '/attendance', isSub: true),
                              _navItem(Icons.bar_chart_outlined, 'Statistics', '/statistics', isSub: true),
                            ],
                          ),
                          _navItem(Icons.event_busy_outlined, 'Leave Request', '/leave', isSub: false),
                          _navItem(Icons.savings_outlined, 'Advance Amount', '/advance', isSub: false),
                          _navItem(Icons.calendar_today_outlined, 'Schedule', '/schedule', isSub: false),
                          _navItem(Icons.assignment_outlined, 'Reports', '/reports', isSub: false),
                          const SizedBox(height: 8),
                          _sectionDivider(),
                          _sectionLabel('USER'),
                          _navItem(Icons.person_outline, 'Profile', '/profile', isSub: false),
                          _expandable(
                            label: 'Settings',
                            icon: Icons.settings_outlined,
                            expanded: _settingsExpanded,
                            subRoutes: const [],
                            onToggle: () => setState(() => _settingsExpanded = !_settingsExpanded),
                            children: const [],
                          ),
                          _navItem(Icons.help_outline_rounded, 'Help Center', '/help', isSub: false),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
                _buildFooter(context),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 48, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: _outline.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_accent, _accentDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: _accent.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(Icons.dashboard_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'LIND',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _primary,
                        letterSpacing: -0.5,
                        fontSize: 18,
                      ),
                ),
                Text(
                  'HR & Payroll',
                  style: TextStyle(
                    fontFamily: _fontFamily,
                    fontSize: 11,
                    color: _onVariant,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: _surface,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => Navigator.of(context).pop(),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(Icons.chevron_left_rounded, size: 22, color: _onVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserBlock(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _outline.withValues(alpha: 0.6)),
          boxShadow: [
            BoxShadow(
              color: _primary.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _accentLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.person_rounded, color: _accent, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Account',
                    style: TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'View profile',
                    style: TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 12,
                      color: _onVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  widget.onNavigate('/profile');
                  if (Navigator.of(context).canPop()) Navigator.of(context).pop();
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.arrow_forward_ios_rounded, size: 12, color: _muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Divider(height: 1, color: _outline.withValues(alpha: 0.8)),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: _fontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _onVariant,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, String label, String route, {bool isSub = false, bool badge = false}) {
    final isActive = widget.currentRoute == route;
    final leftPadding = isSub ? 44.0 : 16.0;
    return Padding(
      padding: EdgeInsets.only(left: leftPadding, right: 16, top: 2, bottom: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: () {
            widget.onNavigate(route);
            if (Navigator.of(context).canPop()) Navigator.of(context).pop();
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.only(left: isSub ? 12 : 14, right: 14, top: 11, bottom: 11),
            decoration: BoxDecoration(
              color: isActive ? _accentLight : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: isActive
                  ? null
                  : Border.all(color: Colors.transparent, width: 0),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: _accent.withValues(alpha: 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isActive ? _accent.withValues(alpha: 0.12) : _surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: isActive ? _accent : _onVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: _fontFamily,
                      fontSize: 14,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                      color: isActive ? _primaryLight : _primary,
                    ),
                  ),
                ),
                if (badge)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(left: 6),
                    decoration: BoxDecoration(
                      color: _accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _accent.withValues(alpha: 0.4),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _expandable({
    required String label,
    required IconData icon,
    required bool expanded,
    required VoidCallback onToggle,
    required List<Widget> children,
    List<String> subRoutes = const [],
  }) {
    final hasActiveChild = subRoutes.contains(widget.currentRoute);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: hasActiveChild ? _accentLight.withValues(alpha: 0.5) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 18, color: _onVariant),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontFamily: _fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _primary,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.expand_more_rounded, size: 22, color: _onVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (expanded) ...children,
      ],
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _outline.withValues(alpha: 0.8))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () {
                widget.onLogout();
                if (Navigator.of(context).canPop()) Navigator.of(context).pop();
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 20, color: _onVariant),
                    const SizedBox(width: 12),
                    Text(
                      'Log out',
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'LIND v1.0',
              style: TextStyle(
                fontFamily: _fontFamily,
                fontSize: 11,
                color: _muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
