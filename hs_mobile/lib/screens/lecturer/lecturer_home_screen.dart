// Lecturer bottom navigation shell and QR controls.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/app_colors.dart';
import '../../core/app_language.dart';
import '../../models/class_model.dart';
import '../../models/user_model.dart';
import '../../models/attendance_model.dart';
import '../../services/auth_service.dart';
import '../../services/class_service.dart';
import '../../services/attendance_service.dart';
import '../../services/announcement_service.dart';
import '../../services/notification_service.dart';
import '../announcements_screen.dart';
import 'show_qr_screen.dart';
import 'lecturer_dashboard_screen.dart';
import 'lecturer_attendance_screen.dart';
import 'lecturer_profile_screen.dart';

class LecturerHomeScreen extends StatefulWidget {
  final String? lecturerEmail;
  final UserModel? user;

  const LecturerHomeScreen({super.key, this.lecturerEmail, this.user});

  @override
  State<LecturerHomeScreen> createState() => _LecturerHomeScreenState();
}

class _LecturerHomeScreenState extends State<LecturerHomeScreen> {
  int _currentIndex = 0;
  UserModel? _cachedLecturer;

  UserModel get lecturer {
    if (_cachedLecturer != null) return _cachedLecturer!;
    if (widget.user != null) return widget.user!;
    return UserModel(
      id: 0,
      name: AppLanguage.tr('លោកគ្រូ / អ្នកគ្រូ', 'Lecturer'),
      email: widget.lecturerEmail ?? '',
      role: 'lecturer',
    );
  }

  late List<ClassModel> _classes;
  late Map<int, bool> _classQrActive;
  late List<AttendanceModel> _attendanceRecords;
  bool _isLoading = true;

  bool _notificationsEnabled = true;
  int _unreadAnnouncementsCount = 0;
  String _selectedLanguage = 'ភាសាខ្មែរ (Khmer)';

  @override
  void initState() {
    super.initState();
    _classes = [];
    _classQrActive = {};
    _attendanceRecords = [];
    _loadBackendData();
  }

  Future<void> _loadBackendData() async {
    final enabled = await NotificationService.isEnabled();
    final cached = await AuthService.getCurrentUser();
    if (cached != null && mounted) {
      setState(() => _cachedLecturer = cached);
    }
    final freshUser = await AuthService.fetchCurrentUser();
    if (freshUser != null && mounted) {
      setState(() => _cachedLecturer = freshUser);
    }
    final activeUser = freshUser ?? cached ?? _cachedLecturer ?? widget.user;
    final remoteClasses = await ClassService.getLecturerClasses();

    final filteredClasses = (activeUser != null && activeUser.role == 'lecturer')
        ? remoteClasses.where((c) => c.lecturerId == activeUser.id).toList()
        : remoteClasses;

    final inbox = await AnnouncementService.getAnnouncements();

    if (mounted) {
      setState(() {
        _classes = filteredClasses;
        _classQrActive = {
          for (var c in _classes) c.id: c.isQrActive,
        };
        _notificationsEnabled = enabled;
        _unreadAnnouncementsCount = inbox.unreadCount;
        _isLoading = false;
      });

      if (enabled) {
        await NotificationService.requestPermission();
        await NotificationService.syncFcmToken();
      }
      NotificationService.consumePendingNavigation();

      final List<AttendanceModel> allAttendances = [];
      for (var c in filteredClasses) {
        final atts = await AttendanceService.getClassAttendances(c.id);
        allAttendances.addAll(atts);
      }
      if (mounted) {
        setState(() => _attendanceRecords = allAttendances);
      }
    }
  }

  void _toggleQrForClass(ClassModel c, {bool? forceStatus}) {
    final currentStatus = _classQrActive[c.id] ?? false;
    final newStatus = forceStatus ?? !currentStatus;
    if (newStatus && !c.canOpenOrScanNow) {
      final msg = c.isPastDate
          ? AppLanguage.tr(
              'ថ្នាក់រៀននេះផុតថ្ងៃកំណត់ហើយ មិនអាចបើក QR សម្រាប់ស្កេនបានទៀតទេ!',
              'Class date has passed — QR scanning can no longer be opened!',
            )
          : c.isEndedToday
              ? AppLanguage.tr(
                  'ម៉ោងរៀនសម្រាប់ថ្នាក់នេះបានបញ្ចប់ហើយ (${c.time}) មិនអាចបើក QR បានទៀតទេ!',
                  'Session time ended (${c.time}) — QR scanning is closed!',
                )
              : AppLanguage.tr(
                  'មិនទាន់ដល់ម៉ោងរៀនទេ (${c.time})! អាចបើក QR បានមុនម៉ោងចូលរៀន ១៥ នាទី។',
                  'Not class time yet (${c.time})! QR opens 15 min before start time.',
                );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      _classQrActive[c.id] = newStatus;
      final idx = _classes.indexWhere((item) => item.id == c.id);
      if (idx != -1) {
        _classes[idx] = _classes[idx].copyWith(isQrActive: newStatus);
      }
    });

    ClassService.toggleQr(c.id, newStatus, qrToken: c.qrToken);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              newStatus ? Icons.check_circle_rounded : Icons.info_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                newStatus
                    ? AppLanguage.tr('បានបើកដំណើរការ QR សម្រាប់ ${c.subjectName}', 'Activated QR for ${c.subjectName}')
                    : AppLanguage.tr('បានបិទដំណើរការ QR សម្រាប់ ${c.subjectName}', 'Deactivated QR for ${c.subjectName}'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: newStatus ? AppColors.success : AppColors.textSecondary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showQrBottomSheet(ClassModel c) {
    if (!c.canOpenOrScanNow) {
      final msg = c.isPastDate
          ? AppLanguage.tr(
              'ថ្នាក់រៀននេះផុតថ្ងៃកំណត់ហើយ មិនអាចបើក QR សម្រាប់ស្កេនបានទៀតទេ!',
              'Class date has passed — QR scanning can no longer be opened!',
            )
          : c.isEndedToday
              ? AppLanguage.tr(
                  'ម៉ោងរៀនសម្រាប់ថ្នាក់នេះបានបញ្ចប់ហើយ (${c.time}) មិនអាចបើក QR បានទៀតទេ!',
                  'Session time ended (${c.time}) — QR scanning is closed!',
                )
              : AppLanguage.tr(
                  'មិនទាន់ដល់ម៉ោងរៀនទេ (${c.time})! អាចបើក QR បានមុនម៉ោងចូលរៀន ១៥ នាទី។',
                  'Not class time yet (${c.time})! QR opens 15 min before start time.',
                );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    String currentSheetToken = c.qrToken ?? 'SCANIN-${c.subjectCode}-2026';

    setState(() {
      _classQrActive[c.id] = true;
      final idx = _classes.indexWhere((item) => item.id == c.id);
      if (idx != -1) {
        _classes[idx] = _classes[idx].copyWith(isQrActive: true, qrToken: currentSheetToken);
      }
    });

    ClassService.toggleQr(c.id, true, qrToken: currentSheetToken);

    int scannedCount = 0;
    int totalStudents = c.studentCount;
    bool isSheetOpen = true;
    StateSetter? sheetSetter;

    Future<void> refreshLiveCount() async {
      final students = await ClassService.getClassStudents(c.id);
      if (!isSheetOpen || !mounted) return;
      final scanned = students.where((s) {
        final status = (s['today_status'] ?? '').toString();
        return status == 'present' || status == 'late';
      }).length;
      sheetSetter?.call(() {
        scannedCount = scanned;
        if (students.isNotEmpty) {
          totalStudents = students.length;
        }
      });
    }

    refreshLiveCount();
    final sheetTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      refreshLiveCount();
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            sheetSetter = setSheetState;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [

                    Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF475569) : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 18),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.subjectName,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: textCol,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${c.room} · ${c.dayOfWeek} ${c.time}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: subTextCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: AppLanguage.tr('បញ្ចាំងពេញអេក្រង់ (Projector)', 'Projector Fullscreen'),
                          icon: const Icon(Icons.fullscreen_rounded, color: AppColors.primary, size: 28),
                          onPressed: () async {
                            Navigator.pop(context);
                            final activeClass = c.copyWith(
                              isQrActive: true,
                              qrToken: currentSheetToken,
                            );
                            final updatedStatus = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ShowQrScreen(classModel: activeClass),
                              ),
                            );
                            if (updatedStatus != null && mounted) {
                              setState(() {
                                _classQrActive[c.id] = updatedStatus;
                                final idx = _classes.indexWhere((item) => item.id == c.id);
                                if (idx != -1) {
                                  _classes[idx] = _classes[idx].copyWith(isQrActive: updatedStatus);
                                }
                              });
                            }
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    Container(
                      width: 220,
                      height: 220,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.primaryLight, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: QrImageView(
                          data: currentSheetToken,
                          version: QrVersions.auto,
                          size: 188,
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
                      ),
                    ),

                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withValues(alpha: isDark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF16A34A).withValues(alpha: isDark ? 0.4 : 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.security_update_good_rounded, color: Color(0xFF16A34A), size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'Dynamic QR Code: $currentSheetToken',
                            style: const TextStyle(
                              color: Color(0xFF16A34A),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.people_alt_rounded, size: 18, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppLanguage.tr('សិស្សបានស្កេនចូលរៀន', 'Students scanned attendance'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: textCol,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$scannedCount / $totalStudents ${AppLanguage.tr('នាក់', 'students')}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: totalStudents > 0 ? (scannedCount / totalStudents).clamp(0.0, 1.0) : 0.0,
                              backgroundColor: isDark ? const Color(0xFF334155) : Colors.grey.shade200,
                              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.success),
                              minHeight: 8,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final newToken = 'SCANIN-${c.subjectCode}-${DateTime.now().millisecondsSinceEpoch % 10000}';
                              setSheetState(() {
                                currentSheetToken = newToken;
                              });
                              final idx = _classes.indexWhere((item) => item.id == c.id);
                              if (idx != -1) {
                                _classes[idx] = _classes[idx].copyWith(qrToken: newToken);
                              }
                              await ClassService.toggleQr(c.id, true, qrToken: newToken);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppLanguage.tr('បានបន្តសុពលភាព QR Code ថ្មី ($newToken)', 'Regenerated new QR Code token ($newToken)')),
                                    duration: const Duration(seconds: 2),
                                    backgroundColor: AppColors.primary,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(AppLanguage.tr('បង្កើតថ្មី', 'Regenerate')),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _toggleQrForClass(c, forceStatus: false);
                            },
                            icon: const Icon(Icons.stop_circle_outlined, size: 18),
                            label: Text(AppLanguage.tr('បិទ QR', 'Close QR')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.error,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      isSheetOpen = false;
      sheetTimer.cancel();
    });
  }

  void _updateAttendanceStatus(AttendanceModel item, String newStatus) {
    final note = newStatus == 'present'
        ? AppLanguage.tr('កែប្រែដោយគ្រូ', 'Updated by lecturer')
        : (newStatus == 'late'
            ? AppLanguage.tr('មកយឺត', 'Late')
            : AppLanguage.tr('អវត្តមាន', 'Absent'));

    setState(() {
      final index = _attendanceRecords.indexWhere((a) => a.id == item.id);
      if (index != -1) {
        _attendanceRecords[index] = AttendanceModel(
          id: item.id,
          classId: item.classId,
          studentId: item.studentId,
          studentName: item.studentName,
          studentCode: item.studentCode,
          status: newStatus,
          scannedAt: newStatus == 'absent' ? null : DateTime.now(),
          date: item.date,
          note: note,
          createdAt: item.createdAt,
        );
      }
    });

    AttendanceService.updateAttendanceStatus(item.id, newStatus, note: note);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLanguage.tr('បានកែប្រែវត្តមាន ${item.studentName} រួចរាល់', 'Updated attendance for ${item.studentName}')),
        duration: const Duration(seconds: 1),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLanguage.currentLanguage,
      builder: (context, currentLang, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        const scaffoldBg = Color(0xFFC3E2D0);
        final navBg = isDark ? const Color(0xFF1E293B) : Colors.white;
        final navBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
        final unselectedCol = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

        return Scaffold(
          backgroundColor: scaffoldBg,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            centerTitle: true,
            title: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'វិទ្យាល័យ',
                  style: GoogleFonts.moul(
                    fontSize: 16,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
                const Text(
                  'University',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : IndexedStack(
              index: _currentIndex,
              children: [

                LecturerDashboardScreen(
                  lecturer: lecturer,
                  classes: _classes,
                  attendances: _attendanceRecords,
                  classQrActive: _classQrActive,
                  onShowQr: _showQrBottomSheet,
                  onToggleQr: _toggleQrForClass,
                  onGoToAttendanceTab: () => setState(() => _currentIndex = 1),
                  onGoToProfileTab: () => setState(() => _currentIndex = 2),
                  unreadAnnouncementsCount: _unreadAnnouncementsCount,
                  onOpenAnnouncements: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AnnouncementsScreen()),
                    );
                    final inbox = await AnnouncementService.getAnnouncements();
                    if (mounted) {
                      setState(() => _unreadAnnouncementsCount = inbox.unreadCount);
                    }
                  },
                  onRefresh: _loadBackendData,
                ),

                LecturerAttendanceScreen(
                  classes: _classes,
                  attendanceRecords: _attendanceRecords,
                  onUpdateAttendanceStatus: _updateAttendanceStatus,
                  onRefresh: _loadBackendData,
                ),

                LecturerProfileScreen(
                  lecturer: lecturer,
                  classes: _classes,
                  attendanceRecords: _attendanceRecords,
                  notificationsEnabled: _notificationsEnabled,
                  selectedLanguage: _selectedLanguage,
                  onToggleNotifications: (val) async {
                    setState(() => _notificationsEnabled = val);
                    await NotificationService.setEnabled(val);
                  },
                  onLanguageChanged: (lang) {
                    setState(() => _selectedLanguage = lang);
                  },
                  onRefresh: _loadBackendData,
                ),
              ],
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: navBg,
              border: Border(
                top: BorderSide(color: navBorder, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
              backgroundColor: navBg,
              selectedItemColor: AppColors.primary,
              unselectedItemColor: unselectedCol,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 12),
              elevation: 0,
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.home_rounded),
                  label: AppLanguage.tr('ដើម', 'Dashboard'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.fact_check_outlined),
                  activeIcon: const Icon(Icons.fact_check_rounded),
                  label: AppLanguage.tr('វត្តមាន', 'Attendance'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.person_outline_rounded),
                  activeIcon: const Icon(Icons.person_rounded),
                  label: AppLanguage.tr('ខ្ញុំ', 'Profile'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
