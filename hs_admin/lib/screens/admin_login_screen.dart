// Web Admin & Lecturer login screen.
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../services/auth_service.dart';
import '../services/class_service.dart';
import '../utils/web_export_helper.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  String _selectedRole = 'admin';
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  void _onRoleChanged(String role) {
    setState(() {
      _selectedRole = role;
      _errorMessage = null;
    });
  }

  Future<void> _handleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final result = await AuthService.login(
      email: email,
      password: password,
      role: _selectedRole,
    );

    if (!mounted) return;

    if (result.success) {
      final userRole = result.user?.role;

      if (_selectedRole == 'admin' && userRole != 'admin') {
        await AuthService.logout();
        setState(() {
          _isLoading = false;
          _errorMessage = userRole == 'sub_admin'
              ? AppLanguage.tr(
                  'គណនីនេះជាគណនីនាយករង ឬលេខាធិការ មិនអាចចូលជានាយកសាលាបានឡើយ។ សូមជ្រើសរើសផ្ទាំង "គ្រូ / បុគ្គលិក"។',
                  'This is a Vice Principal / Secretary account! Please select the "Teacher / Staff" tab to sign in.',
                )
              : AppLanguage.tr(
                  'គណនីនេះជាគណនីលោកគ្រូ អ្នកគ្រូ! មិនអាចចូលជានាយកសាលាបានឡើយ។ សូមជ្រើសរើសផ្ទាំង "គ្រូ / បុគ្គលិក"។',
                  'This is a Teacher account! Please select the "Teacher / Staff" tab to sign in.',
                );
        });
        return;
      }

      if ((_selectedRole == 'staff' || _selectedRole == 'lecturer') && userRole == 'admin') {
        await AuthService.logout();
        setState(() {
          _isLoading = false;
          _errorMessage = AppLanguage.tr(
            'គណនីនេះជាគណនីនាយកសាលា។ សូមជ្រើសរើសផ្ទាំង "នាយកសាលា" ដើម្បីចូលគ្រប់គ្រង។',
            'This is a Principal account! Please select the "Principal" tab to sign in.',
          );
        });
        return;
      }

      if (userRole == 'student') {
        await AuthService.logout();
        setState(() {
          _isLoading = false;
          _errorMessage = AppLanguage.tr(
            'គណនីសិស្សមិនអាចចូលប្រើលើ Web បានឡើយ។ សូមប្រើប្រាស់ Mobile App ដើម្បីស្កេនវត្តមាន។',
            'Student accounts cannot access the Web Portal. Please use the Mobile App to scan attendance.',
          );
        });
        return;
      }

      ClassService.clearCache();

      if (userRole == 'lecturer') {
        Navigator.pushReplacementNamed(context, AppRoutes.classes);
      } else {

        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      }
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF0F172A) : const Color(0xFFC3E2D0);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final isAdminMode = _selectedRole == 'admin';

    return Scaffold(
      backgroundColor: bgCol,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(36),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [

                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => _onRoleChanged('admin'),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: isAdminMode ? AppColors.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.account_balance_rounded,
                                  size: 16,
                                  color: isAdminMode ? Colors.white : subTextCol,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppLanguage.tr('នាយកសាលា', 'Principal'),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: isAdminMode ? Colors.white : subTextCol,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => _onRoleChanged('lecturer'),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: !isAdminMode ? AppColors.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.school_rounded,
                                  size: 16,
                                  color: !isAdminMode ? Colors.white : subTextCol,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppLanguage.tr('គ្រូ / បុគ្គលិក', 'Lecturer / Staff'),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: !isAdminMode ? Colors.white : subTextCol,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Icon(
                        isAdminMode ? Icons.shield_rounded : Icons.laptop_chromebook_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  isAdminMode
                      ? AppLanguage.tr(
                          'ប្រព័ន្ធគ្រប់គ្រងវត្តមានវិទ្យាល័យ សម្រាប់នាយកសាលា និងរដ្ឋបាល',
                          'High School Attendance System for Principal and Administration'
                        )
                      : AppLanguage.tr(
                          'ផ្ទាំង Projector និងកាលវិភាគសម្រាប់ គ្រូ និងបុគ្គលិក',
                          'Projector and Schedule Panel for Teachers and Staff'
                        ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textCol,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),

                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppColors.error, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: TextStyle(color: textCol, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: isAdminMode
                        ? AppLanguage.tr('អ៊ីមែលនាយកសាលា', 'Principal Email')
                        : AppLanguage.tr('អ៊ីមែលគ្រូ / បុគ្គលិក', 'Teacher / Staff Email'),
                    prefixIcon: const Icon(Icons.email_outlined, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: TextStyle(color: textCol, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: AppLanguage.tr('ពាក្យសម្ងាត់', 'Password'),
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 20,
                        color: subTextCol,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      tooltip: _obscurePassword
                          ? AppLanguage.tr('បង្ហាញពាក្យសម្ងាត់', 'Show Password')
                          : AppLanguage.tr('លាក់ពាក្យសម្ងាត់', 'Hide Password'),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  onSubmitted: (_) => _handleLogin(),
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          AppLanguage.tr('ចូលប្រព័ន្ធ', 'Sign In'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pushNamed(context, AppRoutes.parentLogin);
                  },
                  icon: const Icon(Icons.family_restroom_rounded, size: 18, color: AppColors.primary),
                  label: Text(
                    AppLanguage.tr('ចូលប្រព័ន្ធសម្រាប់អាណាព្យាបាល', 'Parent Portal (Telegram OTP)'),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    downloadUrlFile(
                      'https://github.com/neang-bunthandy/ScanIn_App/releases/latest/download/ScanIn.apk',
                      filename: 'ScanInHighSchool.apk',
                    );
                  },
                  icon: const Icon(Icons.android_rounded, size: 18, color: Color(0xFF16A34A)),
                  label: Text(
                    AppLanguage.tr('ទាញយក Mobile App (.apk)', 'Download Mobile App (.apk)'),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF16A34A),
                    side: const BorderSide(color: Color(0xFF16A34A)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
