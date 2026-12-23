// Shared Web Admin sidebar, top profile bar, and layout scaffold.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../core/api_config.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/leave_request_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/campus_setting_service.dart';
import '../services/class_service.dart';
import '../services/leave_request_service.dart';
import '../utils/web_export_helper.dart';

class AdminScaffold extends StatefulWidget {
  final String title;
  final String currentRoute;
  final Widget body;

  const AdminScaffold({
    super.key,
    required this.title,
    required this.currentRoute,
    required this.body,
  });

  @override
  State<AdminScaffold> createState() => _AdminScaffoldState();
}

class _AdminScaffoldState extends State<AdminScaffold> {
  UserModel? _currentUser;
  bool _reportsExpanded = false;
  List<LeaveRequestModel> _pendingLeaves = [];
  Timer? _notificationTimer;

  @override
  void initState() {
    super.initState();
    _reportsExpanded = widget.currentRoute == AppRoutes.attendances ||
        widget.currentRoute == AppRoutes.studentStats ||
        widget.currentRoute == AppRoutes.auditLogs;
    _currentUser = AuthService.cachedUser;
    if (_currentUser == null) {
      _loadUser();
    }
    _loadPendingLeaves();
    _notificationTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadPendingLeaves(),
    );
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadPendingLeaves() async {
    final items = await LeaveRequestService.getLeaveRequests(status: 'pending');
    if (mounted) {
      setState(() {
        _pendingLeaves = items;
      });
    }
  }

  Future<void> _loadUser() async {
    final user = await AuthService.getCurrentUser();
    if (mounted) setState(() => _currentUser = user);
  }

  void _navigateTo(String route) {
    if (widget.currentRoute != route) {
      Navigator.pushReplacementNamed(context, route);
    }
  }

  Future<Uint8List?> _showAvatarCropDialog(Uint8List rawBytes) async {
    final boundaryKey = GlobalKey();
    final transformCtrl = TransformationController();
    double zoom = 1.0;

    return showDialog<Uint8List?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                const Icon(Icons.crop_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  AppLanguage.tr('កាត់តម្រឹមរូបថត Profile', 'Crop Profile Photo'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppLanguage.tr(
                      'អូសរូបភាព ឬប្រើរបារខាងក្រោមដើម្បីពង្រីក/បង្រួម',
                      'Drag to reposition or use the slider to zoom',
                    ),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 3),
                      color: const Color(0xFF0F172A),
                    ),
                    child: ClipOval(
                      child: RepaintBoundary(
                        key: boundaryKey,
                        child: InteractiveViewer(
                          transformationController: transformCtrl,
                          minScale: 1.0,
                          maxScale: 3.5,
                          boundaryMargin: const EdgeInsets.all(80),
                          child: Image.memory(
                            rawBytes,
                            width: 260,
                            height: 260,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.zoom_out_rounded, size: 18),
                      Expanded(
                        child: Slider(
                          value: zoom,
                          min: 1.0,
                          max: 3.5,
                          activeColor: AppColors.primary,
                          onChanged: (v) {
                            setDlgState(() {
                              zoom = v;
                              final offset = (1.0 - zoom) * 130.0;
                              transformCtrl.value = Matrix4.identity()
                                ..translateByDouble(offset, offset, 0.0, 1.0)
                                ..scaleByDouble(zoom, zoom, 1.0, 1.0);
                            });
                          },
                        ),
                      ),
                      const Icon(Icons.zoom_in_rounded, size: 18),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  transformCtrl.dispose();
                  Navigator.pop(ctx, null);
                },
                child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.check_rounded, size: 17),
                label: Text(AppLanguage.tr('រក្សាទុក', 'Save Photo')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  try {
                    final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                    if (boundary != null) {
                      final image = await boundary.toImage(pixelRatio: 2.0);
                      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
                      if (byteData != null) {
                        final cropped = byteData.buffer.asUint8List();
                        transformCtrl.dispose();
                        if (ctx.mounted) Navigator.pop(ctx, cropped);
                        return;
                      }
                    }
                  } catch (_) {}
                  transformCtrl.dispose();
                  if (ctx.mounted) Navigator.pop(ctx, rawBytes);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleUploadAvatar() async {
    final picked = await pickFileBytes(accept: 'image/*');
    if (picked == null || !mounted) return;

    final croppedBytes = await _showAvatarCropDialog(picked.bytes);
    if (croppedBytes == null || !mounted) return;

    final result = await AuthService.uploadAvatar(
      bytes: croppedBytes,
      filename: 'avatar_cropped.png',
    );
    if (!mounted) return;

    if (result.success && result.user != null) {
      setState(() => _currentUser = result.user);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppColors.success : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLanguage.tr('ចាកចេញពីគណនី?', 'Sign Out?')),
        content: Text(
          AppLanguage.tr(
            'តើអ្នកពិតជាចង់ចាកចេញពីប្រព័ន្ធនេះឬទេ?',
            'Are you sure you want to sign out?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLanguage.tr('ចាកចេញ', 'Sign Out'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ClassService.clearCache();
      await AuthService.logout();
      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final currentPasswordCtrl = TextEditingController();
    final newPasswordCtrl = TextEditingController();
    final confirmPasswordCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isLoading = false;
    String? errorMessage;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
            final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
            final textCol = isDark ? Colors.white : const Color(0xFF0F172A);
            final subTextCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
            final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

            Future<void> handleSubmit() async {
              errorMessage = null;
              if (!formKey.currentState!.validate()) return;

              setDialogState(() => isLoading = true);

              final result = await AuthService.changePassword(
                currentPassword: currentPasswordCtrl.text,
                newPassword: newPasswordCtrl.text,
              );

              if (!mounted) return;

              if (result['success'] == true) {
                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppLanguage.tr(
                              'បានប្តូរពាក្យសម្ងាត់ដោយជោគជ័យ!',
                              'Password changed successfully!',
                            ),
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF10B981),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } else {
                setDialogState(() {
                  isLoading = false;
                  errorMessage = result['message']?.toString() ??
                      AppLanguage.tr('ការប្តូរពាក្យសម្ងាត់មិនជោគជ័យ', 'Failed to change password');
                });
              }
            }

            return AlertDialog(
              backgroundColor: cardBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.key_rounded, color: Color(0xFFF59E0B), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLanguage.tr('ប្តូរពាក្យសម្ងាត់', 'Change Password'),
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textCol),
                        ),
                        if (_currentUser?.email != null)
                          Text(
                            _currentUser!.email,
                            style: TextStyle(fontSize: 12, color: subTextCol, fontWeight: FontWeight.normal),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.error.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    errorMessage!,
                                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        Text(
                          AppLanguage.tr('ពាក្យសម្ងាត់បច្ចុប្បន្ន', 'Current Password'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: currentPasswordCtrl,
                          obscureText: obscureCurrent,
                          style: TextStyle(color: textCol, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: AppLanguage.tr('បញ្ចូលពាក្យសម្ងាត់ចាស់', 'Enter current password'),
                            hintStyle: TextStyle(color: subTextCol, fontSize: 13),
                            prefixIcon: Icon(Icons.lock_outline_rounded, color: subTextCol, size: 20),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureCurrent ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: subTextCol,
                                size: 20,
                              ),
                              onPressed: () => setDialogState(() => obscureCurrent = !obscureCurrent),
                            ),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return AppLanguage.tr('សូមបញ្ចូលពាក្យសម្ងាត់បច្ចុប្បន្ន', 'Current password is required');
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        Text(
                          AppLanguage.tr('ពាក្យសម្ងាត់ថ្មី (យ៉ាងតិច ៦ ខ្ទង់)', 'New Password (min 6 chars)'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: newPasswordCtrl,
                          obscureText: obscureNew,
                          style: TextStyle(color: textCol, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: AppLanguage.tr('បញ្ចូលពាក្យសម្ងាត់ថ្មី', 'Enter new password'),
                            hintStyle: TextStyle(color: subTextCol, fontSize: 13),
                            prefixIcon: Icon(Icons.lock_rounded, color: subTextCol, size: 20),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureNew ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: subTextCol,
                                size: 20,
                              ),
                              onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                            ),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return AppLanguage.tr('សូមបញ្ចូលពាក្យសម្ងាត់ថ្មី', 'New password is required');
                            }
                            if (val.trim().length < 6) {
                              return AppLanguage.tr('ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច ៦ ខ្ទង់', 'Password must be at least 6 characters');
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        Text(
                          AppLanguage.tr('ផ្ទៀងផ្ទាត់ពាក្យសម្ងាត់ថ្មី', 'Confirm New Password'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: confirmPasswordCtrl,
                          obscureText: obscureConfirm,
                          style: TextStyle(color: textCol, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: AppLanguage.tr('វាយពាក្យសម្ងាត់ថ្មីម្តងទៀត', 'Re-enter new password'),
                            hintStyle: TextStyle(color: subTextCol, fontSize: 13),
                            prefixIcon: Icon(Icons.lock_outline_rounded, color: subTextCol, size: 20),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: subTextCol,
                                size: 20,
                              ),
                              onPressed: () => setDialogState(() => obscureConfirm = !obscureConfirm),
                            ),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return AppLanguage.tr('សូមផ្ទៀងផ្ទាត់ពាក្យសម្ងាត់ថ្មី', 'Please confirm new password');
                            }
                            if (val.trim() != newPasswordCtrl.text.trim()) {
                              return AppLanguage.tr('ពាក្យសម្ងាត់ទាំងពីរមិនដូចគ្នាទេ!', 'Passwords do not match');
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(dialogCtx),
                  child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  ),
                  onPressed: isLoading ? null : handleSubmit,
                  icon: isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    isLoading
                        ? AppLanguage.tr('កំពុងរក្សាទុក...', 'Saving...')
                        : AppLanguage.tr('ប្តូរពាក្យសម្ងាត់', 'Change Password'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    currentPasswordCtrl.dispose();
    newPasswordCtrl.dispose();
    confirmPasswordCtrl.dispose();
  }

  /// ផ្ទាំងកំណត់ទីតាំង GPS សាលា សម្រាប់ Admin / Sub-Admin
  Future<void> _showCampusGpsDialog() async {
    final current = await CampusSettingService.getSettings();
    if (!mounted) return;

    final nameCtrl = TextEditingController(
      text: current?.campusName ?? 'វិទ្យាល័យ',
    );
    final pasteCtrl = TextEditingController(
      text: (current?.campusLat != null && current?.campusLng != null)
          ? '${current!.campusLat}, ${current.campusLng}'
          : '',
    );
    final latCtrl = TextEditingController(
      text: current?.campusLat?.toString() ?? '',
    );
    final lngCtrl = TextEditingController(
      text: current?.campusLng?.toString() ?? '',
    );
    final radiusCtrl = TextEditingController(
      text: (current?.allowedRadiusMeters ?? 65).toString(),
    );
    bool enforceGps = current?.enforceGps ?? false;
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                const Icon(Icons.location_on_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  AppLanguage.tr('កំណត់ទីតាំង GPS សាលា (Geofencing)', 'Campus GPS Geofencing'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: AppLanguage.tr('ឈ្មោះទីតាំង / សាខា', 'Campus Name'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pasteCtrl,
                      decoration: InputDecoration(
                        labelText: AppLanguage.tr(
                          'Paste ពី Google Maps (ឧ. 13.095742, 103.202218)',
                          'Paste from Google Maps (e.g. 13.095742, 103.202218)',
                        ),
                        prefixIcon: const Icon(Icons.map_rounded, size: 18),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onChanged: (val) {
                        final parts = val.split(',');
                        if (parts.length == 2) {
                          final lat = double.tryParse(parts[0].trim());
                          final lng = double.tryParse(parts[1].trim());
                          if (lat != null && lng != null) {
                            setDialogState(() {
                              latCtrl.text = lat.toString();
                              lngCtrl.text = lng.toString();
                            });
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: latCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            decoration: InputDecoration(
                              labelText: 'Latitude',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: lngCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            decoration: InputDecoration(
                              labelText: 'Longitude',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: radiusCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: AppLanguage.tr('កាំរង្វង់អនុញ្ញាត (ម៉ែត្រ)', 'Allowed Radius (meters)'),
                        suffixText: 'm',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final preset in [
                          (65, '65m (45×75m)'),
                          (80, '80m'),
                          (100, '100m'),
                          (150, '150m'),
                        ])
                          ActionChip(
                            label: Text(preset.$2, style: const TextStyle(fontSize: 12)),
                            onPressed: () => setDialogState(() => radiusCtrl.text = preset.$1.toString()),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AppLanguage.tr('បើកការផ្ទៀងផ្ទាត់ GPS ពេលស្កេន QR', 'Enforce GPS Check on QR Scan'),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      subtitle: Text(
                        AppLanguage.tr(
                          'សិស្សនៅក្រៅកាំរង្វង់សាលា ឬប្រើ Fake GPS នឹងមិនអាចស្កេនបានឡើយ',
                          'Reject scans outside campus radius or using Fake GPS',
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: enforceGps,
                      onChanged: (v) => setDialogState(() => enforceGps = v),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
              ),
              ElevatedButton.icon(
                icon: isSaving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded, size: 16),
                label: Text(AppLanguage.tr('រក្សាទុក', 'Save')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: isSaving
                    ? null
                    : () async {
                        final lat = double.tryParse(latCtrl.text.trim());
                        final lng = double.tryParse(lngCtrl.text.trim());
                        final rad = int.tryParse(radiusCtrl.text.trim()) ?? 65;

                        setDialogState(() => isSaving = true);
                        final res = await CampusSettingService.updateSettings(
                          campusName: nameCtrl.text,
                          campusLat: lat,
                          campusLng: lng,
                          allowedRadiusMeters: rad,
                          enforceGps: enforceGps,
                        );
                        if (!ctx.mounted) return;
                        setDialogState(() => isSaving = false);

                        if (res['success'] == true) {
                          Navigator.pop(ctx);
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res['message'] as String),
                            backgroundColor: res['success'] == true ? AppColors.success : AppColors.error,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sidebarBg = Colors.white;
    final contentBg = const Color(0xFFC3E2D0);
    final topBarBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final isLecturer = _currentUser?.role == 'lecturer';
    final isMasterAdmin = _currentUser?.isMasterAdmin == true;

    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 900;
    final sidebarWidth = isCompact ? 72.0 : 260.0;
    const double headerHeight = 70.0;

    return Scaffold(
      backgroundColor: contentBg,
      body: Row(
        children: [

          ClipRect(
            child: Container(
              width: sidebarWidth,
              decoration: BoxDecoration(
                color: sidebarBg,
                border: Border(right: BorderSide(color: borderCol)),
              ),
              child: Column(
              children: [

                Container(
                  height: headerHeight,
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 16 : 20,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: borderCol),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: isCompact
                      ? Center(
                          child: Tooltip(
                            message: isLecturer ? 'ScanIn Teacher' : 'ScanIn High School',
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [AppColors.primary, AppColors.primaryDark],
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Icon(
                                  isLecturer ? Icons.laptop_chromebook_rounded : Icons.admin_panel_settings_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 220,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [AppColors.primary, AppColors.primaryDark],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      isLecturer ? Icons.laptop_chromebook_rounded : Icons.admin_panel_settings_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isLecturer
                                            ? 'ScanIn Teacher'
                                            : (_currentUser?.isSubAdmin == true
                                                ? 'ScanIn Office'
                                                : 'ScanIn High School'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        isLecturer
                                            ? 'Laptop Workspace'
                                            : (_currentUser?.isSubAdmin == true
                                                ? 'Academic Affairs'
                                                : 'System Administration'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 11,
                                          height: 1.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),

                Expanded(
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 12,
                      vertical: 20,
                    ),
                    children: [

                      if (!isLecturer) ...[
                        _buildNavItem(
                          icon: Icons.dashboard_rounded,
                          title: AppLanguage.tr('ទំព័រដើម', 'Dashboard'),
                          route: AppRoutes.dashboard,
                          isCompact: isCompact,
                        ),
                        const SizedBox(height: 6),
                        _buildNavItem(
                          icon: Icons.badge_outlined,
                          title: AppLanguage.tr('គ្រប់គ្រងគណនីគ្រូ', 'Lecturers Management'),
                          route: AppRoutes.lecturers,
                          isCompact: isCompact,
                        ),
                        const SizedBox(height: 6),
                        _buildNavItem(
                          icon: Icons.school_outlined,
                          title: AppLanguage.tr('គ្រប់គ្រងគណនីសិស្ស', 'Students Management'),
                          route: AppRoutes.students,
                          isCompact: isCompact,
                        ),
                        const SizedBox(height: 6),
                        if (isMasterAdmin) ...[
                          _buildNavItem(
                            icon: Icons.admin_panel_settings_outlined,
                            title: AppLanguage.tr('នាយករង / លេខាធិការ', 'Vice Principal / Staff'),
                            route: AppRoutes.subAdmins,
                            isCompact: isCompact,
                          ),
                          const SizedBox(height: 6),
                        ],
                        _buildNavItem(
                          icon: Icons.campaign_outlined,
                          title: AppLanguage.tr('សេចក្ដីជូនដំណឹង', 'Announcements'),
                          route: AppRoutes.announcements,
                          isCompact: isCompact,
                        ),
                        const SizedBox(height: 6),
                      ],

                      _buildNavItem(
                        icon: Icons.class_outlined,
                        title: isLecturer
                            ? AppLanguage.tr('ថ្នាក់បង្រៀនរបស់ខ្ញុំ', 'My Teaching Classes')
                            : AppLanguage.tr('គ្រប់គ្រងថ្នាក់រៀន', 'Classes Management'),
                        route: AppRoutes.classes,
                        isCompact: isCompact,
                      ),
                      const SizedBox(height: 6),
                      _buildNavItem(
                        icon: Icons.event_note_outlined,
                        title: AppLanguage.tr('សំណើសុំច្បាប់', 'Leave Requests'),
                        route: AppRoutes.leaveRequests,
                        isCompact: isCompact,
                      ),
                      const SizedBox(height: 6),

                      if (isLecturer)
                        _buildNavItem(
                          icon: Icons.fact_check_outlined,
                          title: AppLanguage.tr('វត្តមានសិស្សក្នុងថ្នាក់', 'Class Attendance'),
                          route: AppRoutes.attendances,
                          isCompact: isCompact,
                        )
                      else
                        _buildReportsMenuGroup(isCompact: isCompact),
                    ],
                  ),
                ),

                const SizedBox(height: 12),
              ],
            ),
          ),
        ),

          Expanded(
            child: Column(
              children: [

                Container(
                  height: headerHeight,
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 16 : 32,
                  ),
                  decoration: BoxDecoration(
                    color: topBarBg,
                    border: Border(bottom: BorderSide(color: borderCol)),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isCompact ? 16 : 18,
                            fontWeight: FontWeight.bold,
                            color: textCol,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isLecturer)
                                Container(
                                  margin: const EdgeInsets.only(right: 10),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.tv_rounded, color: AppColors.primary, size: 16),
                                      if (!isCompact) ...[
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Projector Mode Ready',
                                          style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                              PopupMenuButton<String>(
                                tooltip: AppLanguage.tr('ម៉ឺនុយគណនី', 'Account Menu'),
                                offset: const Offset(0, 48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 8,
                                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                onSelected: (value) {
                                  switch (value) {
                                    case 'avatar':
                                      _handleUploadAvatar();
                                      break;
                                    case 'gps':
                                      _showCampusGpsDialog();
                                      break;
                                    case 'password':
                                      _showChangePasswordDialog();
                                      break;
                                    case 'logout':
                                      _handleLogout();
                                      break;
                                  }
                                },
                                itemBuilder: (ctx) {
                                  final canSetGps = _currentUser?.role == 'admin' || _currentUser?.role == 'sub_admin';
                                  return [
                                    PopupMenuItem<String>(
                                      value: 'avatar',
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.camera_alt_outlined, size: 18, color: AppColors.primary),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            AppLanguage.tr('ប្តូររូបថត Profile', 'Change Profile Photo'),
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (canSetGps)
                                      PopupMenuItem<String>(
                                        value: 'gps',
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Icon(Icons.location_on_outlined, size: 18, color: Color(0xFF0EA5E9)),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              AppLanguage.tr('កំណត់ GPS សាលា', 'Campus GPS Settings'),
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                                            ),
                                          ],
                                        ),
                                      ),
                                    PopupMenuItem<String>(
                                      value: 'password',
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.key_rounded, size: 18, color: Color(0xFFF59E0B)),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            AppLanguage.tr('ប្តូរពាក្យសម្ងាត់', 'Change Password'),
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuDivider(),
                                    PopupMenuItem<String>(
                                      value: 'logout',
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.logout_rounded, size: 18, color: Color(0xFFEF4444)),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            AppLanguage.tr('ចាកចេញ', 'Logout'),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFEF4444),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ];
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 17,
                                        backgroundColor: AppColors.primary,
                                        backgroundImage: _currentUser?.avatarUrl != null && _currentUser!.avatarUrl!.isNotEmpty
                                            ? NetworkImage(ApiConfig.resolveImageUrl(_currentUser!.avatarUrl) ?? _currentUser!.avatarUrl!)
                                            : null,
                                        child: _currentUser?.avatarUrl == null || _currentUser!.avatarUrl!.isEmpty
                                            ? Text(
                                                _currentUser?.name.isNotEmpty == true ? _currentUser!.name[0].toUpperCase() : 'A',
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                              )
                                            : null,
                                      ),
                                      if (!isCompact) ...[
                                        const SizedBox(width: 10),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              _currentUser?.name ?? (isLecturer ? 'លោកគ្រូ / អ្នកគ្រូ' : 'នាយកសាលា'),
                                              style: TextStyle(color: textCol, fontSize: 13, fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              isLecturer
                                                  ? 'លោកគ្រូ / អ្នកគ្រូ'
                                                  : (_currentUser?.isSubAdmin == true
                                                      ? 'នាយករង / លេខាធិការ'
                                                      : 'នាយកសាលា'),
                                              style: const TextStyle(
                                                color: AppColors.primary,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                          color: isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              _buildNotificationBell(isDark, textCol),
                            ],
                          ),
                    ],
                  ),
                ),

                Expanded(
                  child: widget.body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationBell(bool isDark, Color textCol) {
    final int pendingCount = _pendingLeaves.length;
    final Color subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final Color menuBg = isDark ? const Color(0xFF1E293B) : Colors.white;

    String badgeText = '$pendingCount';
    if (pendingCount > 99) {
      badgeText = '99+';
    }

    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: PopupMenuButton<String>(
        tooltip: AppLanguage.tr('ការជូនដំណឹងសំណើសុំច្បាប់', 'Leave Request Notifications'),
        offset: const Offset(0, 48),
        constraints: const BoxConstraints(minWidth: 320, maxWidth: 360),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 8,
        color: menuBg,
        onOpened: () {
          _loadPendingLeaves();
        },
        onSelected: (value) {
          if (value == 'open_leaves') {
            _navigateTo(AppRoutes.leaveRequests);
          }
        },
        itemBuilder: (context) {
          final List<PopupMenuEntry<String>> entries = [];

          entries.add(
            PopupMenuItem<String>(
              enabled: false,
              height: 44,
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppLanguage.tr(
                        'សំណើសុំច្បាប់ថ្មី ($pendingCount)',
                        'Pending Leave Requests ($pendingCount)',
                      ),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: textCol,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          entries.add(const PopupMenuDivider(height: 1));

          if (_pendingLeaves.isEmpty) {
            entries.add(
              PopupMenuItem<String>(
                enabled: false,
                height: 64,
                child: Center(
                  child: Text(
                    AppLanguage.tr('មិនមានសំណើសុំច្បាប់ថ្មីទេ', 'No pending leave requests'),
                    style: TextStyle(fontSize: 12.5, color: subTextCol),
                  ),
                ),
              ),
            );
          } else {
            int maxShow = _pendingLeaves.length;
            if (maxShow > 6) {
              maxShow = 6;
            }
            for (int i = 0; i < maxShow; i++) {
              final item = _pendingLeaves[i];
              String studentTitle = item.studentName;
              if (item.studentCode != null && item.studentCode!.isNotEmpty) {
                studentTitle = '${item.studentName} (${item.studentCode})';
              }
              entries.add(
                PopupMenuItem<String>(
                  value: 'open_leaves',
                  height: 68,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.event_note_rounded,
                          size: 18,
                          color: Color(0xFFD97706),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              studentTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: textCol,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.className} • ${item.leaveDate}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.reason,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: subTextCol),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
          }

          entries.add(const PopupMenuDivider(height: 1));
          entries.add(
            PopupMenuItem<String>(
              value: 'open_leaves',
              height: 42,
              child: Center(
                child: Text(
                  AppLanguage.tr('មើលសំណើសុំច្បាប់ទាំងអស់ →', 'View All Leave Requests →'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          );

          return entries;
        },
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: pendingCount > 0
                ? const Color(0xFFEF4444).withValues(alpha: 0.10)
                : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: pendingCount > 0
                  ? const Color(0xFFEF4444).withValues(alpha: 0.35)
                  : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Icon(
                  pendingCount > 0
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  size: 22,
                  color: pendingCount > 0 ? const Color(0xFFEF4444) : textCol,
                ),
              ),
              if (pendingCount > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? const Color(0xFF0F172A) : Colors.white,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                        ),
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

  Widget _buildNavItem({
    required IconData icon,
    required String title,
    required String route,
    bool isCompact = false,
  }) {
    final isActive = widget.currentRoute == route;
    final navContent = InkWell(
      onTap: () => _navigateTo(route),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 0 : 16,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: isCompact
            ? Center(
                child: Icon(
                  icon,
                  color: isActive ? Colors.white : AppColors.textSecondary,
                  size: 20,
                ),
              )
            : Row(
                children: [
                  Icon(icon, color: isActive ? Colors.white : AppColors.textSecondary, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isActive ? Colors.white : AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    if (isCompact) {
      return Tooltip(
        message: title,
        waitDuration: const Duration(milliseconds: 100),
        child: navContent,
      );
    }
    return navContent;
  }

  Widget _buildReportsMenuGroup({required bool isCompact}) {
    final isReportRoute = widget.currentRoute == AppRoutes.attendances ||
        widget.currentRoute == AppRoutes.studentStats ||
        widget.currentRoute == AppRoutes.auditLogs;

    if (isCompact) {
      return Column(
        children: [
          _buildNavItem(
            icon: Icons.analytics_outlined,
            title: AppLanguage.tr('ស្ថិតិសិស្ស & របាយការណ៍ប្រចាំខែ', 'Student Stats & Monthly Ledger'),
            route: AppRoutes.studentStats,
            isCompact: true,
          ),
          const SizedBox(height: 6),
          _buildNavItem(
            icon: Icons.fact_check_outlined,
            title: AppLanguage.tr('របាយការណ៍វត្តមាន', 'Attendance Reports'),
            route: AppRoutes.attendances,
            isCompact: true,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _reportsExpanded = !_reportsExpanded),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isReportRoute ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  color: isReportRoute ? AppColors.primary : AppColors.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppLanguage.tr('របាយការណ៍', 'Reports'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isReportRoute ? AppColors.primary : AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: isReportRoute ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
                Icon(
                  _reportsExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        if (_reportsExpanded) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(
              children: [
                _buildNavItem(
                  icon: Icons.analytics_outlined,
                  title: AppLanguage.tr('ស្ថិតិតាមឆ្នាំ & ជំនាញ', 'Yearly & Dept Stats'),
                  route: AppRoutes.studentStats,
                  isCompact: false,
                ),
                const SizedBox(height: 4),
                _buildNavItem(
                  icon: Icons.fact_check_outlined,
                  title: AppLanguage.tr('របាយការណ៍វត្តមាន', 'Attendance Reports'),
                  route: AppRoutes.attendances,
                  isCompact: false,
                ),
                const SizedBox(height: 4),
                _buildNavItem(
                  icon: Icons.history_edu_outlined,
                  title: AppLanguage.tr('ប្រវត្តិកែវត្តមាន', 'Audit Logs'),
                  route: AppRoutes.auditLogs,
                  isCompact: false,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
