import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'config/env_config.dart';
import 'screens/advance_amount_screen.dart';
import 'screens/attendance_list_screen.dart';
import 'screens/create_employee_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/edit_employee_screen.dart';
import 'screens/employee_list_screen.dart';
import 'screens/leave_request_screen.dart';
import 'screens/employee_list_screen.dart'
    show employeeIdToEdit, EmployeeListScreen;
import 'screens/login_screen.dart';
import 'screens/salary_management_screen.dart';
import 'services/supabase_service.dart';
import 'widgets/app_drawer.dart';
import 'widgets/settings_drawer.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Workaround for Flutter web: defaultStackFilter uses a Map that can be compiled
  // so containsKey is not a function, causing "removedPackagesAndClasses[$containsKey] is not a function".
  if (kIsWeb) {
    final existingOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      // Avoid passing context/informationCollector on web — they can be JS interop
      // objects that cause "LegacyJavaScriptObject is not a subtype of DiagnosticsNode".
      final safeDetails = FlutterErrorDetails(
        exception: details.exception,
        stack: details.stack,
        library: details.library,
        context: null,
        informationCollector: null,
        stackFilter: (Iterable<String> frames) => frames,
      );
      if (existingOnError != null) {
        existingOnError(safeDetails);
      } else {
        FlutterError.presentError(safeDetails);
      }
    };
  }
  await EnvConfig.load();
  await SupabaseService.init();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.light;
  Color _accentColor = const Color(0xFF2563EB);

  void _setThemeMode(ThemeMode mode) => setState(() => _themeMode = mode);
  void _setAccentColor(Color color) => setState(() => _accentColor = color);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LIND',
      debugShowCheckedModeBanner: false,
      theme: _buildLightTheme(_accentColor),
      darkTheme: _buildDarkTheme(_accentColor),
      themeMode: _themeMode,
      home: SupabaseService.currentUser == null
          ? LoginScreen(onLoginSuccess: () => setState(() {}))
          : AppShell(
              themeMode: _themeMode,
              accentColor: _accentColor,
              onThemeModeChanged: _setThemeMode,
              onAccentColorChanged: _setAccentColor,
              onLogout: () => setState(() => SupabaseService.signOut()),
            ),
    );
  }

  static const Color _primary = Color(0xFF0F172A);
  static const Color _onSurfaceVariant = Color(0xFF64748B);
  static const Color _outline = Color(0xFFE2E8F0);
  static const String _fontFamily = 'Inter';

  static ThemeData _buildLightTheme(Color accent) {
    final accentLight = accent.withValues(alpha: 0.12);
    const surface = Color(0xFFFFFFFF);
    const surfaceSubtle = Color(0xFFF8FAFC);
    final baseTextTheme = GoogleFonts.interTextTheme(
      ThemeData.light().textTheme,
    );
    final textTheme = baseTextTheme
        .apply(bodyColor: _primary, displayColor: _primary)
        .copyWith(
          headlineSmall: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            letterSpacing: -0.5,
            height: 1.3,
            color: _primary,
          ),
          titleLarge: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 18,
            letterSpacing: -0.4,
            color: _primary,
          ),
          titleMedium: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            letterSpacing: -0.2,
            color: _primary,
          ),
          titleSmall: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: _primary,
          ),
          bodyLarge: GoogleFonts.inter(
            fontSize: 15,
            height: 1.5,
            color: _primary,
          ),
          bodyMedium: GoogleFonts.inter(
            fontSize: 14,
            height: 1.5,
            color: _primary,
          ),
          bodySmall: GoogleFonts.inter(
            fontSize: 12,
            color: _onSurfaceVariant,
            height: 1.4,
          ),
          labelLarge: GoogleFonts.inter(
            fontWeight: FontWeight.w500,
            fontSize: 14,
            color: _primary,
          ),
        );
    return ThemeData(
      useMaterial3: true,
      fontFamily: _fontFamily,
      colorScheme: ColorScheme.light(
        primary: accent,
        onPrimary: Colors.white,
        primaryContainer: accentLight,
        surface: surface,
        onSurface: _primary,
        onSurfaceVariant: _onSurfaceVariant,
        outline: _outline,
        shadow: const Color(0x0F0F172A),
      ),
      scaffoldBackgroundColor: surfaceSubtle,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: surface,
        foregroundColor: _primary,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.inter(
          color: _primary,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        iconTheme: const IconThemeData(color: _primary, size: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: GoogleFonts.inter(
          color: _onSurfaceVariant,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: GoogleFonts.inter(
          color: _onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceSubtle,
        selectedColor: accentLight,
        labelStyle: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(surfaceSubtle),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered))
            return accentLight.withValues(alpha: 0.5);
          return null;
        }),
        headingTextStyle: GoogleFonts.inter(
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: _onSurfaceVariant,
          letterSpacing: 0.5,
        ),
        dataTextStyle: GoogleFonts.inter(fontSize: 14, color: _primary),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: surface,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: _outline,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData _buildDarkTheme(Color accent) {
    const darkPrimary = Color(0xFFF1F5F9);
    const darkSurface = Color(0xFF0F172A);
    const darkSurfaceSubtle = Color(0xFF1E293B);
    const darkOutline = Color(0xFF334155);
    final accentLight = accent.withValues(alpha: 0.25);
    final baseTextTheme = GoogleFonts.interTextTheme(
      ThemeData.dark().textTheme,
    );
    final textTheme = baseTextTheme
        .apply(bodyColor: darkPrimary, displayColor: darkPrimary)
        .copyWith(
          headlineSmall: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            letterSpacing: -0.5,
            height: 1.3,
            color: darkPrimary,
          ),
          titleLarge: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 18,
            letterSpacing: -0.4,
            color: darkPrimary,
          ),
          titleMedium: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            letterSpacing: -0.2,
            color: darkPrimary,
          ),
          titleSmall: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: darkPrimary,
          ),
          bodyLarge: GoogleFonts.inter(
            fontSize: 15,
            height: 1.5,
            color: darkPrimary,
          ),
          bodyMedium: GoogleFonts.inter(
            fontSize: 14,
            height: 1.5,
            color: darkPrimary,
          ),
          bodySmall: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFF94A3B8),
            height: 1.4,
          ),
          labelLarge: GoogleFonts.inter(
            fontWeight: FontWeight.w500,
            fontSize: 14,
            color: darkPrimary,
          ),
        );
    return ThemeData(
      useMaterial3: true,
      fontFamily: _fontFamily,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: accent,
        onPrimary: Colors.white,
        primaryContainer: accentLight,
        surface: darkSurface,
        onSurface: darkPrimary,
        onSurfaceVariant: const Color(0xFF94A3B8),
        outline: darkOutline,
        shadow: const Color(0x1A000000),
      ),
      scaffoldBackgroundColor: darkSurfaceSubtle,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: darkSurface,
        foregroundColor: darkPrimary,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.inter(
          color: darkPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        iconTheme: const IconThemeData(color: darkPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: GoogleFonts.inter(
          color: const Color(0xFF94A3B8),
          fontWeight: FontWeight.w400,
        ),
        labelStyle: GoogleFonts.inter(
          color: const Color(0xFF94A3B8),
          fontWeight: FontWeight.w500,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSurfaceSubtle,
        selectedColor: accentLight,
        labelStyle: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(darkSurfaceSubtle),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered))
            return accentLight.withValues(alpha: 0.3);
          return null;
        }),
        headingTextStyle: GoogleFonts.inter(
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: const Color(0xFF94A3B8),
          letterSpacing: 0.5,
        ),
        dataTextStyle: GoogleFonts.inter(fontSize: 14, color: darkPrimary),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: darkSurface,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: darkOutline,
        thickness: 1,
        space: 1,
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.themeMode,
    required this.accentColor,
    required this.onThemeModeChanged,
    required this.onAccentColorChanged,
    required this.onLogout,
  });

  final ThemeMode themeMode;
  final Color accentColor;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<Color> onAccentColorChanged;
  final VoidCallback onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String _currentRoute = '/';
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _navigate(String route) {
    setState(() => _currentRoute = route);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);

    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentRoute: _currentRoute,
        onNavigate: _navigate,
        onLogout: widget.onLogout,
      ),
      endDrawer: SettingsDrawer(
        themeMode: widget.themeMode,
        accentColor: widget.accentColor,
        onThemeModeChanged: widget.onThemeModeChanged,
        onAccentColorChanged: widget.onAccentColorChanged,
      ),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Text(_pageTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            tooltip: 'Settings',
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: dividerColor),
        ),
      ),
      body: _body,
    );
  }

  String get _pageTitle {
    switch (_currentRoute) {
      case '/':
        return 'Dashboard';
      case '/leave':
        return 'Leave Request';
      case '/attendance':
        return 'Attendance List';
      case '/advance':
        return 'Advance Amount';
      case '/create-employee':
        return 'Create Employee';
      case '/employee-list':
        return 'Employee List';
      case '/edit-employee':
        return 'Edit Employee';
      case '/message':
        return 'Message';
      case '/payroll':
        return 'Payroll';
      case '/salary':
        return 'Salary Management';
      case '/statistics':
        return 'Statistics';
      case '/schedule':
        return 'Schedule';
      case '/reports':
        return 'Reports';
      case '/profile':
        return 'Profile';
      case '/help':
        return 'Help Center';
      default:
        return 'LIND';
    }
  }

  Widget get _body {
    switch (_currentRoute) {
      case '/':
        return const DashboardScreen();
      case '/leave':
        return const LeaveRequestScreen();
      case '/attendance':
        return AttendanceListScreen(onNavigate: _navigate);
      case '/advance':
        return const AdvanceAmountScreen();
      case '/create-employee':
        return const CreateEmployeeScreen();
      case '/employee-list':
        return EmployeeListScreen(onNavigate: _navigate);
      case '/salary':
        return const SalaryManagementScreen();
      case '/edit-employee':
        if (employeeIdToEdit == null || employeeIdToEdit!.isEmpty) {
          return EmployeeListScreen(onNavigate: _navigate);
        }
        return EditEmployeeScreen(
          employeeId: employeeIdToEdit!,
          onNavigate: _navigate,
        );
      default:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.construction, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                '$_currentRoute – Coming soon',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        );
    }
  }
}
