import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../services/supabase_service.dart';

const _kFontFamily = 'Inter';
const _kPrimary = Color(0xFF0F172A);
const _kAccent = Color(0xFF2563EB);
const _kAccentLight = Color(0xFFEFF6FF);
const _kOnSurfaceVariant = Color(0xFF64748B);
const _kBorder = Color(0xFFE2E8F0);
const _kSurfaceSubtle = Color(0xFFF8FAFC);
const _kSuccess = Color(0xFF059669);
const _kError = Color(0xFFDC2626);

class EditEmployeeScreen extends StatefulWidget {
  const EditEmployeeScreen({
    super.key,
    required this.employeeId,
    this.onNavigate,
  });

  final String employeeId;
  final void Function(String route)? onNavigate;

  @override
  State<EditEmployeeScreen> createState() => _EditEmployeeScreenState();
}

class _EditEmployeeScreenState extends State<EditEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _mobController = TextEditingController();
  final _panController = TextEditingController();
  final _aadhaarController = TextEditingController();
  final _addressController = TextEditingController();

  UserProfile? _profile;
  bool _loading = true;
  bool _saving = false;
  String _error = '';
  String _userRole = 'user';
  bool _userActive = true;
  DateTime? _dob;
  DateTime? _dateOfJoin;
  Uint8List? _pickedImageBytes;

  static const List<Map<String, String>> _roles = [
    {'value': 'user', 'label': 'Employee'},
    {'value': 'supervisor', 'label': 'Supervisor'},
    {'value': 'manager', 'label': 'Manager'},
    {'value': 'admin', 'label': 'Admin'},
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final p = await SupabaseService.getEmployeeById(widget.employeeId);
      if (!mounted) return;
      if (p == null) {
        setState(() {
          _error = 'Employee not found.';
          _loading = false;
        });
        return;
      }
      _profile = p;
      _nameController.text = p.userName ?? '';
      _emailController.text = p.userEmail ?? '';
      _mobController.text = p.mobNumber ?? '';
      _panController.text = p.panNo ?? '';
      _aadhaarController.text = p.aadhaarNo ?? '';
      _addressController.text = p.address ?? '';
      _userRole = p.userRole ?? 'user';
      _userActive = p.userActive ?? true;
      _passwordController.clear();
      if (p.dob != null && p.dob!.isNotEmpty) {
        _dob = DateTime.tryParse(p.dob!);
      } else {
        _dob = null;
      }
      if (p.dateOfJoin != null && p.dateOfJoin!.isNotEmpty) {
        _dateOfJoin = DateTime.tryParse(p.dateOfJoin!);
      } else {
        _dateOfJoin = null;
      }
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
        _loading = false;
      });
    }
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
      _error = '';
    });
  }

  void _clearImage() {
    setState(() => _pickedImageBytes = null);
  }

  Future<void> _save() async {
    _error = '';
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Name is required.');
      return;
    }
    if (email.isEmpty) {
      setState(() => _error = 'Email is required.');
      return;
    }

    final otherHasEmail = await SupabaseService.checkEmailExistsForOtherUser(widget.employeeId, email);
    if (otherHasEmail) {
      setState(() => _error = 'Another employee already has this email.');
      return;
    }

    setState(() => _saving = true);
    try {
      await SupabaseService.updateEmployee(
        userId: widget.employeeId,
        userName: name,
        userEmail: email,
        userRole: _userRole,
        userActive: _userActive,
        mobNumber: _mobController.text.trim().isEmpty ? null : _mobController.text.trim(),
        panNo: _panController.text.trim().isEmpty ? null : _panController.text.trim(),
        aadhaarNo: _aadhaarController.text.trim().isEmpty ? null : _aadhaarController.text.trim(),
        address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
        dob: _dob != null ? DateFormat('yyyy-MM-dd').format(_dob!) : null,
        dateOfJoin: _dateOfJoin != null ? DateFormat('yyyy-MM-dd').format(_dateOfJoin!) : null,
        password: password.isEmpty ? null : password,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Employee updated successfully.'),
          backgroundColor: _kSuccess,
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onNavigate?.call('/employee-list');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_profile == null && _error.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline_rounded, size: 64, color: _kOnSurfaceVariant),
              const SizedBox(height: 16),
              Text(_error, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => widget.onNavigate?.call('/employee-list'),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Back to list'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 28),
              if (_error.isNotEmpty) _buildErrorBanner(),
              const SizedBox(height: 24),
              Form(
                key: _formKey,
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: const BorderSide(color: _kBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(36),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        return wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _sectionTitle('Basic information'),
                                        const SizedBox(height: 16),
                                        _buildBasicFields(context),
                                        const SizedBox(height: 32),
                                        _sectionTitle('Contact & identity'),
                                        const SizedBox(height: 16),
                                        _buildContactFields(context),
                                        const SizedBox(height: 32),
                                        _sectionTitle('Employment'),
                                        const SizedBox(height: 16),
                                        _buildEmploymentFields(context),
                                        const SizedBox(height: 32),
                                        _sectionTitle('Change password (optional)'),
                                        const SizedBox(height: 16),
                                        _buildPasswordField(context),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 40),
                                  Flexible(
                                    flex: 3,
                                    fit: FlexFit.loose,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _buildPhotoSection(context),
                                        const SizedBox(height: 32),
                                        _buildStatusCard(context),
                                        const SizedBox(height: 24),
                                        _buildActions(context),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildPhotoSection(context),
                                  const SizedBox(height: 24),
                                  _buildStatusCard(context),
                                  const SizedBox(height: 28),
                                  _sectionTitle('Basic information'),
                                  const SizedBox(height: 12),
                                  _buildBasicFields(context),
                                  const SizedBox(height: 24),
                                  _sectionTitle('Contact & identity'),
                                  const SizedBox(height: 12),
                                  _buildContactFields(context),
                                  const SizedBox(height: 24),
                                  _sectionTitle('Employment'),
                                  const SizedBox(height: 12),
                                  _buildEmploymentFields(context),
                                  const SizedBox(height: 24),
                                  _sectionTitle('Change password (optional)'),
                                  const SizedBox(height: 12),
                                  _buildPasswordField(context),
                                  const SizedBox(height: 32),
                                  _buildActions(context),
                                ],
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
      children: [
        Material(
          color: _kSurfaceSubtle,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => widget.onNavigate?.call('/employee-list'),
            borderRadius: BorderRadius.circular(12),
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Icon(Icons.arrow_back_rounded, color: _kPrimary, size: 24),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _kAccentLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.edit_rounded, color: _kAccent, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edit employee',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _kPrimary,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                _profile?.userName ?? 'Loading…',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _kOnSurfaceVariant,
                      fontWeight: FontWeight.w500,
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
          const Icon(Icons.error_outline_rounded, color: _kError, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(_error, style: const TextStyle(fontFamily: _kFontFamily, color: Color(0xFF991B1B), fontSize: 14))),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: _kFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: _kAccent,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildBasicFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
            if (!RegExp(r'^[\w.-]+@[\w.-]+\.\w+$').hasMatch(v.trim())) return 'Enter a valid email';
            return null;
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _userRole,
          decoration: const InputDecoration(
            labelText: 'Role',
            prefixIcon: Icon(Icons.badge_outlined, size: 22),
          ),
          items: _roles.map((r) => DropdownMenuItem(value: r['value'], child: Text(r['label']!))).toList(),
          onChanged: (v) => setState(() => _userRole = v ?? 'user'),
        ),
      ],
    );
  }

  Widget _buildContactFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
      ],
    );
  }

  Widget _buildEmploymentFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: _saving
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
              _dob != null ? DateFormat('MMM d, yyyy').format(_dob!) : 'Select date',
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
          onTap: _saving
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
              _dateOfJoin != null ? DateFormat('MMM d, yyyy').format(_dateOfJoin!) : 'Select date',
              style: TextStyle(
                fontFamily: _kFontFamily,
                color: _dateOfJoin != null ? _kPrimary : _kOnSurfaceVariant,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField(BuildContext context) {
    return TextFormField(
      controller: _passwordController,
      decoration: const InputDecoration(
        labelText: 'New password',
        hintText: 'Leave blank to keep current',
        prefixIcon: Icon(Icons.lock_outline_rounded, size: 22),
      ),
      obscureText: true,
      validator: (v) {
        if (v != null && v.isNotEmpty && v.length < 6) return 'At least 6 characters';
        return null;
      },
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Profile photo',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _kOnSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _saving ? null : _pickImage,
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: _kSurfaceSubtle,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _kBorder, width: 2),
            ),
            child: _pickedImageBytes != null
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.memory(
                          _pickedImageBytes!,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Material(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            onTap: _saving ? null : _clearImage,
                            borderRadius: BorderRadius.circular(20),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.close_rounded, color: Colors.white, size: 18),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_rounded,
                          size: 40, color: _kOnSurfaceVariant.withValues(alpha: 0.7)),
                      const SizedBox(height: 8),
                      Text(
                        'Upload',
                        style: TextStyle(fontFamily: _kFontFamily, fontSize: 13, color: _kOnSurfaceVariant, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _kSurfaceSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Account status',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: _kOnSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            value: _userActive,
            onChanged: _saving ? null : (v) => setState(() => _userActive = v),
            title: Text(
              _userActive ? 'Active' : 'Inactive',
              style: TextStyle(
                fontFamily: _kFontFamily,
                fontWeight: FontWeight.w600,
                color: _userActive ? const Color(0xFF166534) : const Color(0xFF991B1B),
              ),
            ),
            subtitle: Text(
              _userActive ? 'Can sign in and use the app' : 'Cannot sign in',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            contentPadding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return Row(
      children: [
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.save_rounded, size: 20),
          label: Text(_saving ? 'Saving…' : 'Save changes'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            backgroundColor: _kAccent,
          ),
        ),
        const SizedBox(width: 12),
        TextButton(
          onPressed: _saving ? null : () => widget.onNavigate?.call('/employee-list'),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
