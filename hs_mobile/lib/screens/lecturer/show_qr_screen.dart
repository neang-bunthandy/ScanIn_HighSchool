// Lecturer mobile QR display and live check-in screen.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/app_colors.dart';
import '../../core/app_language.dart';
import '../../models/class_model.dart';
import '../../services/class_service.dart';

class ShowQrScreen extends StatefulWidget {
  final ClassModel classModel;

  const ShowQrScreen({super.key, required this.classModel});

  @override
  State<ShowQrScreen> createState() => _ShowQrScreenState();
}

class _ShowQrScreenState extends State<ShowQrScreen> {
  late ClassModel _class;
  late int _remainingSeconds;
  Timer? _countdownTimer;
  Timer? _liveRefreshTimer;
  late bool _isQrActive;
  int _scannedCount = 0;
  List<Map<String, dynamic>> _students = [];
  static const int _qrDurationSeconds = 20;
  late String _currentToken;

  @override
  void initState() {
    super.initState();
    _class = widget.classModel;
    _isQrActive = widget.classModel.isQrActive;
    _remainingSeconds = _qrDurationSeconds;
    _currentToken = _class.qrToken ?? 'SCANIN-${_class.subjectCode}-2026';
    _startCountdown();
    _loadLiveStudents();
    _liveRefreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadLiveStudents();
    });
  }

  Future<void> _loadLiveStudents() async {
    final students = await ClassService.getClassStudents(_class.id);
    if (!mounted) return;
    final scanned = students.where((s) {
      final status = (s['today_status'] ?? '').toString();
      return status == 'present' || status == 'late';
    }).length;
    setState(() {
      _students = students;
      _scannedCount = scanned;
    });
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds > 0 && _isQrActive) {
        setState(() {
          _remainingSeconds--;
        });
      } else if (_remainingSeconds <= 0 && _isQrActive) {
        _regenerateQr(showSnack: false);
      }
    });
  }

  Future<void> _regenerateQr({bool showSnack = true}) async {
    final newToken = 'SCANIN-${_class.subjectCode}-${DateTime.now().millisecondsSinceEpoch % 1000000}';
    setState(() {
      _remainingSeconds = _qrDurationSeconds;
      _currentToken = newToken;
    });

    await ClassService.toggleQr(_class.id, _isQrActive, qrToken: newToken);

    if (!mounted) return;
    if (showSnack) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLanguage.tr(
            'ផុតកំណត់ ៤ នាទី - បានបង្កើតកូដ QR ថ្មីដោយស្វ័យប្រវត្តិ',
            'Expired 4 minutes - Regenerated new QR code automatically',
          )),
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _toggleQrActive() async {
    final newStatus = !_isQrActive;
    setState(() {
      _isQrActive = newStatus;
    });

    await ClassService.toggleQr(_class.id, newStatus, qrToken: _currentToken);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(newStatus
            ? AppLanguage.tr('បានបើកដំណើរការ QR ឡើងវិញ', 'Resumed QR code')
            : AppLanguage.tr('បានផ្អាកដំណើរការ QR', 'Paused QR code')),
        backgroundColor: newStatus ? AppColors.success : AppColors.textSecondary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _liveRefreshTimer?.cancel();
    super.dispose();
  }

  String _formatTimer(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final scannedStudents = _students.where((s) {
      final status = (s['today_status'] ?? '').toString();
      return status == 'present' || status == 'late';
    }).toList();
    final totalStudents = _students.isNotEmpty ? _students.length : _class.studentCount;
    final maxStudents = math.max(1, totalStudents);
    final progress = totalStudents == 0 ? 0.0 : (_scannedCount / maxStudents).clamp(0.0, 1.0);
    final absentCount = math.max(0, totalStudents - _scannedCount);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, _isQrActive);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            tooltip: AppLanguage.tr('ត្រឡប់ក្រោយ', 'Back'),
            onPressed: () => Navigator.pop(context, _isQrActive),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _class.subjectName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${_class.room} · ${_class.dayOfWeek} ${_class.time}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _isQrActive ? AppLanguage.tr('ផ្អាក QR', 'Pause QR') : AppLanguage.tr('បើក QR', 'Resume QR'),
              icon: Icon(
                _isQrActive ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                color: _isQrActive ? Colors.amber : Colors.greenAccent,
                size: 26,
              ),
              onPressed: _toggleQrActive,
            ),
            IconButton(
              tooltip: AppLanguage.tr('បង្កើត QR ថ្មី', 'Regenerate QR'),
              icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 24),
              onPressed: () => _regenerateQr(showSnack: true),
            ),
            const SizedBox(width: 8),
          ],
        ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadLiveStudents,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: _isQrActive
                      ? const Color(0xFF16A34A).withValues(alpha: 0.2)
                      : Colors.grey.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _isQrActive ? const Color(0xFF4ADE80) : Colors.grey,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: _isQrActive ? const Color(0xFF4ADE80) : Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isQrActive
                          ? AppLanguage.tr('QR កំពុងផ្សាយសម្រាប់ការស្កេន', 'QR is active for scanning')
                          : AppLanguage.tr('QR ត្រូវបានផ្អាកបណ្តោះអាសន្ន', 'QR is temporarily paused'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _isQrActive ? const Color(0xFF4ADE80) : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Center(
                child: Container(
                  width: 310,
                  height: 310,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      QrImageView(
                        data: _currentToken,
                        version: QrVersions.auto,
                        size: 266,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppColors.textPrimary,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      if (!_isQrActive)
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.pause_circle_filled_rounded, size: 54, color: Colors.amber),
                                const SizedBox(height: 8),
                                Text(
                                  AppLanguage.tr('បានផ្អាកការស្កេន', 'Scanning is paused'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timer_outlined, color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      '${AppLanguage.tr('នៅសល់៖ ', 'Remaining: ')}${_formatTimer(_remainingSeconds)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(width: 1, height: 16, color: Colors.white24),
                    const SizedBox(width: 14),
                    Text(
                      _currentToken,
                      style: const TextStyle(
                        color: Colors.lightBlueAccent,
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.people_alt_rounded, color: Colors.greenAccent, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              AppLanguage.tr('សិស្សបានកត់វត្តមានផ្ទាល់', 'Live Checked-in Students'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '$_scannedCount / $totalStudents ${AppLanguage.tr('នាក់', 'students')}',
                          style: const TextStyle(
                            color: Colors.greenAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 10,
                        backgroundColor: const Color(0xFF334155),
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF22C55E)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${AppLanguage.tr('វត្តមាន៖ ', 'Present: ')}${(progress * 100).toInt()}%',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '${AppLanguage.tr('អវត្តមាន៖ ', 'Absent: ')}$absentCount ${AppLanguage.tr('នាក់', 'students')}',
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              if (scannedStudents.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${AppLanguage.tr('សិស្សទើបបានស្កេនថ្មីៗ', 'Recently Scanned Students')} (${scannedStudents.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: scannedStudents.take(5).length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final s = scannedStudents[index];
                    final name = (s['name'] ?? '').toString();
                    final code = (s['student_code'] ?? '').toString();
                    final isLate = (s['today_status'] ?? '') == 'late';
                    final initial = name.isNotEmpty ? name.substring(0, 1) : '?';

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              initial,
                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                if (code.isNotEmpty)
                                  Text(
                                    code,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.6),
                                      fontSize: 11,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (isLate ? const Color(0xFFF59E0B) : const Color(0xFF16A34A)).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isLate ? Icons.schedule_rounded : Icons.check_rounded,
                                  color: isLate ? const Color(0xFFFBBF24) : const Color(0xFF4ADE80),
                                  size: 14,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isLate
                                      ? AppLanguage.tr('មកយឺត', 'Late')
                                      : AppLanguage.tr('បានស្កេន', 'Checked-in'),
                                  style: TextStyle(
                                    color: isLate ? const Color(0xFFFBBF24) : const Color(0xFF4ADE80),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Text(
                    AppLanguage.tr(
                      'មិនទាន់មានសិស្សស្កេនកត់វត្តមានថ្ងៃនេះនៅឡើយទេ',
                      'No students have scanned in today yet',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        ),
      ),
    ),
  );
}
}
