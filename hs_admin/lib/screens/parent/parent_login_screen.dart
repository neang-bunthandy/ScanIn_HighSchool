// Parent Web Portal login screen using Telegram Phone + 6-digit OTP (iPhone/Android/Web friendly).
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../../services/parent_portal_service.dart';
import '../../utils/web_export_helper.dart';

class ParentLoginScreen extends StatefulWidget {
  const ParentLoginScreen({super.key});

  @override
  State<ParentLoginScreen> createState() => _ParentLoginScreenState();
}

class _ParentLoginScreenState extends State<ParentLoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _isLoading = false;
  bool _otpSent = false;
  String? _telegramLink;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty) {
      setState(() {
        _isError = true;
        _statusMessage = 'សូមបញ្ចូលលេខទូរស័ព្ទ Telegram របស់អាណាព្យាបាល';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = null;
      _telegramLink = null;
    });

    final res = await ParentPortalService.requestOtp(phone);
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (res['success'] == true) {
        if (res['linked'] == true) {
          _otpSent = true;
          _isError = false;
          _statusMessage = res['message']?.toString() ?? 'បានផ្ញើលេខកូដ ៦ ខ្ទង់ទៅ Telegram រួចហើយ';
        } else {
          _otpSent = false;
          _isError = false;
          _telegramLink = res['telegram_link']?.toString();
          _statusMessage = 'សូមចុចប៊ូតុងខាងក្រោមដើម្បីភ្ជាប់ Telegram Bot ជាមុនសិន (ធ្វើតែ ១ ដងគត់)';
        }
      } else {
        _isError = true;
        _statusMessage = res['message']?.toString() ?? 'រកមិនឃើញលេខទូរស័ព្ទនេះក្នុងប្រព័ន្ធសាលាទេ';
      }
    });
  }

  Future<void> _verifyOtp() async {
    final phone = _phoneCtrl.text.trim();
    final otp = _otpCtrl.text.trim();
    if (phone.isEmpty || otp.length < 4) {
      setState(() {
        _isError = true;
        _statusMessage = 'សូមបញ្ចូលលេខកូដ OTP ៦ ខ្ទង់ពី Telegram';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });

    final res = await ParentPortalService.verifyOtp(phone: phone, otpCode: otp);
    if (!mounted) return;

    if (res['success'] == true) {
      Navigator.pushReplacementNamed(context, AppRoutes.parentDashboard);
    } else {
      setState(() {
        _isLoading = false;
        _isError = true;
        _statusMessage = res['message']?.toString() ?? 'លេខកូដ OTP មិនត្រឹមត្រូវ ឬផុតកំណត់';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFC3E2D0),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 430),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.family_restroom_rounded, color: AppColors.primary, size: 32),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'ប្រព័ន្ធតាមដានវត្តមានកូន (អាណាព្យាបាល)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                const Text(
                  'ចូលប្រើដោយលេខទូរស័ព្ទ Telegram និងលេខកូដ OTP ៦ ខ្ទង់',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 22),
                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_isError ? AppColors.error : AppColors.primary).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (_isError ? AppColors.error : AppColors.primary).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isError ? AppColors.error : AppColors.primaryDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'លេខទូរស័ព្ទ Telegram អាណាព្យាបាល',
                    hintText: 'ឧ. 012345678',
                    prefixIcon: const Icon(Icons.phone_android_rounded),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 14),
                if (_telegramLink != null && _telegramLink!.isNotEmpty) ...[
                  ElevatedButton.icon(
                    onPressed: () {
                      downloadUrlFile(_telegramLink!);
                      setState(() {
                        _otpSent = true;
                        _statusMessage = 'បន្ទាប់ពីចុច START ក្នុង Telegram សូមបញ្ចូលលេខកូដ OTP ៦ ខ្ទង់ខាងក្រោម';
                      });
                    },
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                    label: const Text(
                      'បើក Telegram Bot ដើម្បីទទួលកូដ',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0088CC),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_otpSent) ...[
                  TextField(
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: InputDecoration(
                      labelText: 'លេខកូដ OTP ៦ ខ្ទង់',
                      hintText: '123456',
                      prefixIcon: const Icon(Icons.lock_clock_rounded),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onSubmitted: (_) => _verifyOtp(),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _verifyOtp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('ចូលពិនិត្យវត្តមានកូន', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _isLoading ? null : _requestOtp,
                    child: const Text('ផ្ញើលេខកូដ OTP ម្តងទៀត'),
                  ),
                ] else ...[
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _requestOtp,
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    label: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'ទទួលលេខកូដតាម Telegram Bot',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                  child: const Text('ត្រឡប់ទៅផ្ទាំងគ្រូ / នាយកសាលា'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
