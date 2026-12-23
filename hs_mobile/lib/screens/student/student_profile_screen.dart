// Student profile, photo upload, and settings screen.
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/app_colors.dart';
import '../../core/app_language.dart';
import '../../core/api_config.dart';
import '../../models/user_model.dart';
import '../../models/attendance_model.dart';
import '../../services/auth_service.dart';
import '../leave_requests_screen.dart';
import '../login_screen.dart';

class StudentProfileScreen extends StatefulWidget {
  final UserModel student;
  final List<AttendanceModel> attendances;
  final bool notificationsEnabled;
  final String selectedLanguage;
  final ValueChanged<bool> onToggleNotifications;
  final ValueChanged<String> onLanguageChanged;
  final Future<void> Function()? onRefresh;

  const StudentProfileScreen({
    super.key,
    required this.student,
    this.attendances = const [],
    required this.notificationsEnabled,
    required this.selectedLanguage,
    required this.onToggleNotifications,
    required this.onLanguageChanged,
    this.onRefresh,
  });

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  late UserModel _currentStudent;
  final ImagePicker _picker = ImagePicker();
  bool _isUploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _currentStudent = widget.student;
  }

  @override
  void didUpdateWidget(covariant StudentProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.student != oldWidget.student) {
      _currentStudent = widget.student;
    }
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile == null) return;

      setState(() {
        _isUploadingAvatar = true;
      });

      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );

      final bytes = await pickedFile.readAsBytes();
      final result = await AuthService.uploadAvatar(
        bytes: bytes,
        filename: pickedFile.name,
      );

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      setState(() {
        _isUploadingAvatar = false;
        if (result.success && result.user != null) {
          _currentStudent = result.user!;
        }
      });

      if (result.success) {
        widget.onRefresh?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingAvatar = false;
        });
        Navigator.of(context, rootNavigator: true).maybePop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('បរាជ័យក្នុងការ Upload៖ $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showChangeAvatarSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppLanguage.tr('ប្តូររូបថត Profile', 'Change Profile Photo'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                  ),
                  title: Text(AppLanguage.tr('ថតរូបផ្ទាល់', 'Take Photo')),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadAvatar(ImageSource.camera);
                  },
                ),
              ),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.photo_library_rounded, color: AppColors.primary),
                  ),
                  title: Text(AppLanguage.tr('ជ្រើសរើសពីរូបភាព', 'Choose from Gallery')),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadAvatar(ImageSource.gallery);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.lock_reset_rounded, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              AppLanguage.tr('ប្តូរពាក្យសម្ងាត់', 'Change Password'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: oldPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: AppLanguage.tr('ពាក្យសម្ងាត់ចាស់', 'Current Password'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                validator: (v) => v == null || v.isEmpty ? AppLanguage.tr('សូមបញ្ចូលពាក្យសម្ងាត់ចាស់', 'Please enter current password') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: newPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: AppLanguage.tr('ពាក្យសម្ងាត់ថ្មី', 'New Password'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                validator: (v) => v == null || v.length < 6 ? AppLanguage.tr('ត្រូវមានយ៉ាងហោចណាស់ ៦ តួអក្សរ', 'Must be at least 6 characters') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: AppLanguage.tr('បញ្ជាក់ពាក្យសម្ងាត់ថ្មី', 'Confirm New Password'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                validator: (v) => v != newPasswordController.text ? AppLanguage.tr('ពាក្យសម្ងាត់មិនត្រូវគ្នាទេ', 'Passwords do not match') : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                );

                final result = await AuthService.changePassword(
                  currentPassword: oldPasswordController.text,
                  newPassword: newPasswordController.text,
                );

                if (!mounted) return;
                Navigator.of(context, rootNavigator: true).pop();

                if (result['success'] == true) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(result['message'] as String),
                        backgroundColor: AppColors.success,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(result['message'] as String),
                        backgroundColor: AppColors.error,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              }
            },
            child: Text(AppLanguage.tr('រក្សាទុក', 'Save'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppLanguage.tr('ជ្រើសរើសភាសា', 'Select Language'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        children: [
          SimpleDialogOption(
            onPressed: () async {
              await AppLanguage.changeLanguage('km');
              widget.onLanguageChanged('ខ្មែរ (Khmer)');
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Row(
              children: [
                const Text('🇰🇭  ខ្មែរ (Khmer)', style: TextStyle(fontSize: 16)),
                const Spacer(),
                if (AppLanguage.isKhmer)
                  const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () async {
              await AppLanguage.changeLanguage('en');
              widget.onLanguageChanged('English (US)');
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Row(
              children: [
                const Text('🇺🇸  English (US)', style: TextStyle(fontSize: 16)),
                const Spacer(),
                if (AppLanguage.isEnglish)
                  const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final borderCol = isDark ? const Color(0xFF334155) : AppColors.border;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 10),
            Text(
              AppLanguage.tr('អំពីកម្មវិធី ScanIn', 'About ScanIn App'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ScanIn Attendance App',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppLanguage.tr('កំណែទម្រង់៖ v1.0.0 (Build 2026)', 'Version: v1.0.0 (Build 2026)'),
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              AppLanguage.tr(
                'កម្មវិធីស្កេនវត្តមានទំនើប និងឆាប់រហ័សសម្រាប់វិទ្យាល័យ។ គាំទ្រការស្កេន Dynamic QR Code ជាមួយប្រព័ន្ធសុវត្ថិភាពខ្ពស់។',
                'Modern and fast attendance scanning application for high schools. Supports dynamic QR code scanning with high security.',
              ),
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.code_rounded, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        AppLanguage.tr('អ្នកអភិវឌ្ឍន៍៖', 'Developer:'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Jitsu Dev',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.email_outlined, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        AppLanguage.tr('ទំនាក់ទំនង៖', 'Contact:'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'jitsudev.support@gmail.com',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLanguage.tr('យល់ព្រម', 'OK')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final student = _currentStudent;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : AppColors.border;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final dividerCol = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
    final avatarBg = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);

    final int presentCount = widget.attendances.where((a) => a.isPresent).length;
    final int lateCount = widget.attendances.where((a) => a.isLate).length;
    final int absentCount = widget.attendances.where((a) => a.isAbsent).length;
    final int totalRecorded = presentCount + lateCount + absentCount;
    final int attendanceRate = totalRecorded > 0
        ? (((presentCount + lateCount) / totalRecorded) * 100).round()
        : 0;
    final String rateLabel = totalRecorded > 0
        ? AppLanguage.tr('អត្រាវត្តមាន $attendanceRate%', 'Attendance Rate $attendanceRate%')
        : AppLanguage.tr('អត្រាវត្តមាន ០%', 'Attendance Rate 0%');

    final content = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: AppColors.primaryLight,
                      child: _isUploadingAvatar
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
                            )
                          : (student.avatarUrl != null && student.avatarUrl!.isNotEmpty
                              ? ClipOval(
                                  child: Image.network(
                                    ApiConfig.resolveImageUrl(student.avatarUrl) ?? student.avatarUrl!,
                                    width: 88,
                                    height: 88,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.person,
                                      size: 52,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.person, size: 52, color: AppColors.primary)),
                    ),
                    InkWell(
                      onTap: _isUploadingAvatar ? null : _showChangeAvatarSheet,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  student.name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textCol,
                  ),
                ),
                if (student.latinName != null && student.latinName!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    student.latinName!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  '${AppLanguage.tr('អត្តលេខ៖ ', 'ID: ')}${student.studentCode ?? 'STU001'}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.school_rounded, size: 16, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Text(
                        student.classroom != null && student.classroom!.isNotEmpty
                            ? 'បន្ទប់ ${student.classroom!}'
                            : AppLanguage.tr('វិទ្យាល័យ', 'High School'),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.analytics_outlined, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLanguage.tr('ស្ថិតិវត្តមានសរុប (ឆមាសនេះ)', 'Attendance Statistics (This Semester)'),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textCol),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      rateLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: attendanceRate >= 80
                            ? AppColors.success
                            : (totalRecorded == 0 ? AppColors.textSecondary : AppColors.warning),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniStatBox(
                        title: AppLanguage.tr('វត្តមាន', 'Present'),
                        count: '$presentCount',
                        color: AppColors.success,
                        icon: Icons.check_circle_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMiniStatBox(
                        title: AppLanguage.tr('យឺត', 'Late'),
                        count: '$lateCount',
                        color: AppColors.warning,
                        icon: Icons.access_time_filled_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMiniStatBox(
                        title: AppLanguage.tr('អវត្តមាន', 'Absent'),
                        count: '$absentCount',
                        color: AppColors.error,
                        icon: Icons.cancel_rounded,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLanguage.tr('ព័ត៌មានលម្អិតនៃការសិក្សា', 'Academic Details'),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textCol),
                ),
                const SizedBox(height: 14),
                _buildProfileDetailRow(
                  icon: Icons.person_outline_rounded,
                  title: AppLanguage.tr('ឈ្មោះជាអក្សរខ្មែរ', 'Khmer Name'),
                  value: student.name,
                  isDark: isDark,
                ),
                if (student.latinName != null && student.latinName!.isNotEmpty) ...[
                  Divider(height: 18, color: dividerCol),
                  _buildProfileDetailRow(
                    icon: Icons.translate_rounded,
                    title: AppLanguage.tr('ឈ្មោះជាអក្សរឡាតាំង', 'Latin Name'),
                    value: student.latinName!,
                    isDark: isDark,
                  ),
                ],
                Divider(height: 18, color: dividerCol),
                _buildProfileDetailRow(
                  icon: Icons.email_outlined,
                  title: AppLanguage.tr('អ៊ីមែល', 'Email'),
                  value: student.email,
                  isDark: isDark,
                ),
                Divider(height: 18, color: dividerCol),
                _buildProfileDetailRow(
                  icon: Icons.phone_outlined,
                  title: AppLanguage.tr('លេខទូរស័ព្ទ', 'Phone Number'),
                  value: student.phone ?? '012 345 678',
                  isDark: isDark,
                ),
                Divider(height: 18, color: dividerCol),
                _buildProfileDetailRow(
                  icon: Icons.meeting_room_rounded,
                  title: AppLanguage.tr('បន្ទប់រៀន', 'Classroom'),
                  value: student.classroom ?? '-',
                  isDark: isDark,
                ),
                if (student.gradeLevel != null) ...[
                  Divider(height: 18, color: dividerCol),
                  _buildProfileDetailRow(
                    icon: Icons.stairs_rounded,
                    title: AppLanguage.tr('កម្រិតថ្នាក់', 'Grade Level'),
                    value: AppLanguage.tr('ថ្នាក់ទី ${student.gradeLevel}', 'Grade ${student.gradeLevel}'),
                    isDark: isDark,
                  ),
                ],
                if (student.parentPhone != null && student.parentPhone!.isNotEmpty) ...[
                  Divider(height: 18, color: dividerCol),
                  _buildProfileDetailRow(
                    icon: Icons.family_restroom_rounded,
                    title: AppLanguage.tr('លេខទូរស័ព្ទអាណាព្យាបាល', 'Parent Phone'),
                    value: student.parentPhone!,
                    isDark: isDark,
                  ),
                ],
                Divider(height: 18, color: dividerCol),
                _buildProfileDetailRow(
                  icon: Icons.calendar_today_outlined,
                  title: AppLanguage.tr('ឆ្នាំសិក្សា', 'Academic Year'),
                  value: AppLanguage.tr('2026-2027 (ឆមាសទី ១)', '2026-2027 (Semester 1)'),
                  isDark: isDark,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Card(
            color: cardBg,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderCol),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLanguage.tr('ការកំណត់ និងសុវត្ថិភាព', 'Settings & Security'),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textCol),
                  ),
                  const SizedBox(height: 8),

                  Material(
                    color: Colors.transparent,
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: avatarBg,
                          child: const Icon(Icons.notifications_active_outlined, size: 20, color: AppColors.primary),
                        ),
                        title: Text(
                          AppLanguage.tr('សេចក្ដីជូនដំណឹងពីសាលា', 'School Announcements'),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textCol),
                        ),
                        trailing: Switch(
                          value: widget.notificationsEnabled,
                          activeThumbColor: AppColors.primary,
                          onChanged: (val) {
                            widget.onToggleNotifications(val);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(val
                                    ? AppLanguage.tr('បានបើកការជូនដំណឹង', 'Notifications enabled')
                                    : AppLanguage.tr('បានបិទការជូនដំណឹង', 'Notifications disabled')),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                        onTap: () {
                          final newVal = !widget.notificationsEnabled;
                          widget.onToggleNotifications(newVal);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(newVal
                                  ? AppLanguage.tr('បានបើកការជូនដំណឹង', 'Notifications enabled')
                                  : AppLanguage.tr('បានបិទការជូនដំណឹង', 'Notifications disabled')),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Divider(height: 12, color: dividerCol),

                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: avatarBg,
                        child: const Icon(Icons.event_note_outlined, size: 20, color: AppColors.primary),
                      ),
                      title: Text(
                        AppLanguage.tr('សំណើសុំច្បាប់', 'Leave Requests'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textCol),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const LeaveRequestsScreen()),
                        );
                      },
                    ),
                  ),
                  Divider(height: 12, color: dividerCol),

                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: avatarBg,
                        child: const Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.primary),
                      ),
                      title: Text(
                        AppLanguage.tr('ប្តូរពាក្យសម្ងាត់', 'Change Password'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textCol),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      onTap: _showChangePasswordDialog,
                    ),
                  ),
                  Divider(height: 12, color: dividerCol),

                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: avatarBg,
                        child: const Icon(Icons.language_rounded, size: 20, color: AppColors.primary),
                      ),
                      title: Text(
                        AppLanguage.tr('ភាសា', 'Language'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textCol),
                      ),
                      trailing: Text(
                        AppLanguage.displayName,
                        style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600),
                      ),
                      onTap: _showLanguageDialog,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          Card(
            color: cardBg,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderCol),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLanguage.tr('ជំនួយ និងព័ត៌មានកម្មវិធី', 'Support & About'),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textCol),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: avatarBg,
                        child: const Icon(Icons.info_outline_rounded, size: 20, color: AppColors.primary),
                      ),
                      title: Text(
                        AppLanguage.tr('អំពីកម្មវិធី ScanIn', 'About ScanIn App'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textCol),
                      ),
                      trailing: const Text(
                        'v1.0.0',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      onTap: _showAboutDialog,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    title: Text(AppLanguage.tr('ចាកចេញពីគណនី', 'Log Out')),
                    content: Text(AppLanguage.tr('តើអ្នកពិតជាចង់ចាកចេញពីកម្មវិធីមែនទេ?', 'Are you sure you want to log out of the application?')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
                      ),
                      ElevatedButton(
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          Navigator.pop(dialogContext);
                          await AuthService.logout();
                          if (!mounted) return;
                          navigator.pushAndRemoveUntil(
                            MaterialPageRoute(builder: (context) => const LoginScreen()),
                            (route) => false,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(AppLanguage.tr('ចាកចេញ', 'Log Out')),
                      ),
                    ],
                  ),
                );
              },
              icon: const Icon(Icons.logout_rounded, color: AppColors.error),
              label: Text(
                AppLanguage.tr('ចាកចេញពីគណនី', 'Log Out'),
                style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.error),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );

    if (widget.onRefresh != null) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: widget.onRefresh!,
        child: content,
      );
    }
    return content;
  }

  Widget _buildMiniStatBox({
    required String title,
    required String count,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            count,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileDetailRow({
    required IconData icon,
    required String title,
    required String value,
    bool isDark = false,
    bool onGreen = false,
  }) {
    final labelColor = onGreen ? Colors.white.withValues(alpha: 0.82) : AppColors.textSecondary;
    final valColor = onGreen ? Colors.white : (isDark ? Colors.white : AppColors.textPrimary);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: labelColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: valColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
