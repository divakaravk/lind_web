import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../services/supabase_service.dart';

// Theme-aligned palette
const _kFontFamily = 'Inter';
const _kPrimary = Color(0xFF0F172A);
const _kAccent = Color(0xFF2563EB);
const _kAccentLight = Color(0xFFEFF6FF);
const _kOnSurfaceVariant = Color(0xFF64748B);
const _kBorder = Color(0xFFE2E8F0);
const _kSuccess = Color(0xFF059669);
const _kSurfaceSubtle = Color(0xFFF8FAFC);

class CreateEmployeeScreen extends StatefulWidget {
  const CreateEmployeeScreen({super.key});

  @override
  State<CreateEmployeeScreen> createState() => _CreateEmployeeScreenState();
}

class _CreateEmployeeScreenState extends State<CreateEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _mobController = TextEditingController();
  final _panController = TextEditingController();
  final _aadhaarController = TextEditingController();
  final _addressController = TextEditingController();

  String _userRole = 'user';
  DateTime? _dob;
  DateTime? _dateOfJoin;
  Uint8List? _pickedImageBytes;
  String? _pickedFileName;
  bool _submitting = false;
  String _error = '';
  bool _success = false;

  static const List<Map<String, String>> _roles = [
    {'value': 'user', 'label': 'Employee'},
    {'value': 'manager', 'label': 'Manager'},
    {'value': 'admin', 'label': 'Admin'},
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _mobController.dispose();
    _panController.dispose();
    _aadhaarController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    if (file.bytes == null) return;
    setState(() {
      _pickedImageBytes = file.bytes;
      _pickedFileName = file.name;
      _error = '';
    });
  }

  void _clearImage() {
    setState(() {
      _pickedImageBytes = null;
      _pickedFileName = null;
    });
  }

  Future<void> _submit() async {
    _error = '';
    _success = false;
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();
    if (password.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final exists = await SupabaseService.checkEmailExists(email);
      if (exists) {
        setState(() {
          _submitting = false;
          _error = 'A user with this email already exists.';
        });
        return;
      }

      final employeeId = const Uuid().v4();
      String? avatarUrl;

      if (_pickedImageBytes != null && _pickedImageBytes!.isNotEmpty) {
        final ext = _pickedFileName?.split('.').last ?? 'jpg';
        final name = 'avatar.$ext';
        avatarUrl = await SupabaseService.uploadEmployeeAvatar(
          employeeId,
          _pickedImageBytes!,
          name,
        );
      }

      await SupabaseService.createEmployee(
        id: employeeId,
        userName: name,
        userEmail: email,
        password: password,
        userRole: _userRole,
        userActive: true,
        mobNumber: _mobController.text.trim().isEmpty
            ? null
            : _mobController.text.trim(),
        panNo: _panController.text.trim().isEmpty
            ? null
            : _panController.text.trim(),
        aadhaarNo: _aadhaarController.text.trim().isEmpty
            ? null
            : _aadhaarController.text.trim(),
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        dob: _dob != null ? DateFormat('yyyy-MM-dd').format(_dob!) : null,
        dateOfJoin: _dateOfJoin != null
            ? DateFormat('yyyy-MM-dd').format(_dateOfJoin!)
            : null,
        avatarUrl: avatarUrl,
      );

      setState(() {
        _submitting = false;
        _success = true;
        _resetForm();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Employee created successfully.'),
            backgroundColor: _kSuccess,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
      });
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _nameController.clear();
    _emailController.clear();
    _passwordController.clear();
    _mobController.clear();
    _panController.clear();
    _aadhaarController.clear();
    _addressController.clear();
    setState(() {
      _userRole = 'user';
      _dob = null;
      _dateOfJoin = null;
      _pickedImageBytes = null;
      _pickedFileName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 32),
              if (_error.isNotEmpty) _buildErrorBanner(),
              if (_success) _buildSuccessBanner(context),
              const SizedBox(height: 24),
              Theme(
                data: Theme.of(context).copyWith(
                  inputDecorationTheme: InputDecorationTheme(
                    filled: true,
                    fillColor: _kSurfaceSubtle,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: _kBorder.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _kAccent, width: 2),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Color(0xFFDC2626),
                        width: 1.5,
                      ),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Color(0xFFDC2626),
                        width: 2,
                      ),
                    ),
                    labelStyle: const TextStyle(
                      fontFamily: _kFontFamily,
                      color: _kOnSurfaceVariant,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIconColor: _kOnSurfaceVariant.withValues(alpha: 0.8),
                  ),
                ),
                child: Form(
                  key: _formKey,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: _kPrimary.withValues(alpha: 0.04),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                        BoxShadow(
                          color: _kPrimary.withValues(alpha: 0.02),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                      border: Border.all(
                        color: _kBorder.withValues(alpha: 0.8),
                        width: 1,
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final narrow = constraints.maxWidth < 600;
                        return Padding(
                          padding: const EdgeInsets.all(40),
                          child: narrow
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildPhotoSection(context),
                                    const SizedBox(height: 40),
                                    _buildFormFields(context),
                                  ],
                                )
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: _buildFormFields(context),
                                    ),
                                    const SizedBox(width: 48),
                                    Expanded(
                                      flex: 3,
                                      child: _buildPhotoSection(context),
                                    ),
                                  ],
                                ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_kAccentLight, Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _kAccent.withValues(alpha: 0.1),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _kAccent.withValues(alpha: 0.2),
              width: 1.5,
            ),
          ),
          child: const Icon(
            Icons.person_add_rounded,
            color: _kAccent,
            size: 32,
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create Employee',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontFamily: _kFontFamily,
                  fontWeight: FontWeight.w800,
                  color: _kPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Add a new team member to your organization.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontFamily: _kFontFamily,
                  color: _kOnSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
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
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFDC2626),
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _error,
              style: const TextStyle(
                fontFamily: _kFontFamily,
                color: Color(0xFF991B1B),
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            color: _kSuccess,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Employee created successfully. You can add another below.',
              style: TextStyle(
                fontFamily: _kFontFamily,
                color: _kSuccess,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Profile Photo',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontFamily: _kFontFamily,
            color: _kPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'A clear face photo',
          style: TextStyle(
            fontFamily: _kFontFamily,
            color: _kOnSurfaceVariant,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 20),
        GestureDetector(
          onTap: _submitting ? null : _pickImage,
          child: MouseRegion(
            cursor: _submitting
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: _kBorder.withValues(alpha: 0.5),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
                border: Border.all(
                  color: _pickedImageBytes != null
                      ? _kAccent
                      : _kBorder.withValues(alpha: 0.8),
                  width: _pickedImageBytes != null ? 3 : 2,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
              ),
              child: _pickedImageBytes != null
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(21),
                          child: Image.memory(
                            _pickedImageBytes!,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Material(
                            color: Colors.white,
                            elevation: 4,
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: _submitting ? null : _clearImage,
                              customBorder: const CircleBorder(),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: Colors.red.shade700,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            color: _kAccentLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_a_photo_rounded,
                            size: 28,
                            color: _kAccent,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Upload Photo',
                          style: TextStyle(
                            fontFamily: _kFontFamily,
                            fontSize: 14,
                            color: _kPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'JPG, PNG (Max 5MB)',
                          style: TextStyle(
                            fontFamily: _kFontFamily,
                            fontSize: 11,
                            color: _kOnSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(context, 'Basic information'),
        const SizedBox(height: 12),
        TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Full name',
            hintText: 'e.g. John Doe',
            prefixIcon: Icon(Icons.person_outline_rounded, size: 22),
          ),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _emailController,
          decoration: const InputDecoration(
            labelText: 'Email address',
            hintText: 'john.doe@example.com',
            prefixIcon: Icon(Icons.email_outlined, size: 22),
          ),
          keyboardType: TextInputType.emailAddress,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Required';
            if (!RegExp(r'^[\w.-]+@[\w.-]+\.\w+$').hasMatch(v.trim()))
              return 'Enter a valid email';
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _passwordController,
          decoration: const InputDecoration(
            labelText: 'Password',
            hintText: 'Min 6 characters',
            prefixIcon: Icon(Icons.lock_outline_rounded, size: 22),
          ),
          obscureText: true,
          validator: (v) => (v == null || v.length < 6)
              ? 'At least 6 characters required'
              : null,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _userRole,
          decoration: const InputDecoration(
            labelText: 'Role',
            prefixIcon: Icon(Icons.badge_outlined, size: 22),
          ),
          items: _roles
              .map(
                (r) => DropdownMenuItem(
                  value: r['value'],
                  child: Text(r['label']!),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => _userRole = v ?? 'user'),
        ),
        const SizedBox(height: 28),
        _sectionLabel(context, 'Contact & identity'),
        const SizedBox(height: 12),
        TextFormField(
          controller: _mobController,
          decoration: const InputDecoration(
            labelText: 'Mobile number',
            hintText: 'e.g. 9876543210',
            prefixIcon: Icon(Icons.phone_outlined, size: 22),
          ),
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _panController,
          decoration: const InputDecoration(
            labelText: 'PAN number',
            hintText: 'ABCDE1234F',
            prefixIcon: Icon(Icons.credit_card_outlined, size: 22),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _aadhaarController,
          decoration: const InputDecoration(
            labelText: 'Aadhaar number',
            hintText: '12 digits',
            prefixIcon: Icon(Icons.fingerprint_rounded, size: 22),
          ),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'Address',
            hintText: 'Residential address',
            prefixIcon: Icon(Icons.home_outlined, size: 22),
            alignLabelWithHint: true,
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 28),
        _sectionLabel(context, 'Employment'),
        const SizedBox(height: 12),
        InkWell(
          onTap: _submitting
              ? null
              : () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _dob ?? DateTime(1990, 1, 1),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _dob = d);
                },
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Date of birth',
              prefixIcon: Icon(Icons.cake_outlined, size: 22),
            ),
            child: Text(
              _dob != null
                  ? DateFormat('MMM d, yyyy').format(_dob!)
                  : 'Select date',
              style: TextStyle(
                fontFamily: _kFontFamily,
                color: _dob != null ? _kPrimary : _kOnSurfaceVariant,
                fontSize: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: _submitting
              ? null
              : () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _dateOfJoin ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) setState(() => _dateOfJoin = d);
                },
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Date of joining',
              prefixIcon: Icon(Icons.event_rounded, size: 22),
            ),
            child: Text(
              _dateOfJoin != null
                  ? DateFormat('MMM d, yyyy').format(_dateOfJoin!)
                  : 'Select date',
              style: TextStyle(
                fontFamily: _kFontFamily,
                color: _dateOfJoin != null ? _kPrimary : _kOnSurfaceVariant,
                fontSize: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 40),
        Container(
          height: 56,
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: _kAccent.withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
            borderRadius: BorderRadius.circular(16),
          ),
          child: FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.person_add_rounded, size: 22),
            label: Text(
              _submitting ? 'Creating Employee…' : 'Create Employee',
              style: const TextStyle(
                fontFamily: _kFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              backgroundColor: _kAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: _kAccent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text.toUpperCase(),
            style: const TextStyle(
              fontFamily: _kFontFamily,
              color: _kPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
