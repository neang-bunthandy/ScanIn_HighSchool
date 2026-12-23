// Class roster and manual attendance marking screen.
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_language.dart';
import '../../models/class_model.dart';
import '../../models/attendance_model.dart';
import '../../services/class_service.dart';
import '../../services/attendance_service.dart';
import '../../widgets/student_campus_location_card.dart';

class ClassDetailScreen extends StatefulWidget {
  final ClassModel? classModel;
  final bool isStudentView;
  final VoidCallback? onScanQr;
  final void Function(ClassModel)? onFaceCheckIn;
  final VoidCallback? onShowQr;
  final AttendanceModel? attendance;
  final bool isToday;

  const ClassDetailScreen({
    super.key,
    this.classModel,
    this.isStudentView = false,
    this.onScanQr,
    this.onFaceCheckIn,
    this.onShowQr,
    this.attendance,
    this.isToday = true,
  });

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen> {
  ClassModel? _class;
  List<Map<String, dynamic>> _students = [];
  bool _isLoading = true;
  bool _initialized = false;
  bool _multiSelectMode = false;
  final Set<int> _selectedStudentIds = {};
  bool _isSubmittingBulk = false;

  Future<void> _submitBulkAttendance(String status) async {
    if (_class == null || _selectedStudentIds.isEmpty || _isSubmittingBulk) return;
    setState(() => _isSubmittingBulk = true);
    final res = await AttendanceService.recordManualBulkAttendance(
      classId: _class!.id,
      studentIds: _selectedStudentIds.toList(),
      status: status,
      note: 'គ្មានទូរស័ព្ទ (គ្រូកត់ជំនួស)',
    );
    if (!mounted) return;
    setState(() {
      _isSubmittingBulk = false;
      if (res['success'] == true) {
        _multiSelectMode = false;
        _selectedStudentIds.clear();
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ?? ''),
        backgroundColor: res['success'] == true ? AppColors.primary : Colors.red,
      ),
    );
    if (res['success'] == true) {
      await _loadStudents();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final arg = ModalRoute.of(context)?.settings.arguments;
      _class = widget.classModel ?? (arg is ClassModel ? arg : null);
      _loadStudents();
    }
  }

  Future<void> _loadStudents() async {
    final c = _class;
    if (c == null || widget.isStudentView) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    setState(() => _isLoading = true);
    final list = await ClassService.getClassStudents(c.id);
    if (mounted) {
      setState(() {
        _students = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _showChangeAttendanceSheet(Map<String, dynamic> s, int classId) async {
    final name = (s['name'] ?? '').toString();
    final studentId = s['id'] as int;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;

    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppLanguage.tr('កែសម្រួលវត្តមាន៖ $name', 'Change Attendance: $name'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textCol),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A)),
                title: Text(AppLanguage.tr('មករៀន', 'Present'), style: TextStyle(color: textCol)),
                onTap: () => Navigator.pop(bCtx, 'present'),
              ),
              ListTile(
                leading: const Icon(Icons.access_time_filled_rounded, color: Color(0xFFD97706)),
                title: Text(AppLanguage.tr('មកយឺត', 'Late'), style: TextStyle(color: textCol)),
                onTap: () => Navigator.pop(bCtx, 'late'),
              ),
              ListTile(
                leading: const Icon(Icons.cancel_rounded, color: Color(0xFFDC2626)),
                title: Text(AppLanguage.tr('អវត្តមាន', 'Absent'), style: TextStyle(color: textCol)),
                onTap: () => Navigator.pop(bCtx, 'absent'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.restart_alt_rounded, color: Color(0xFF64748B)),
                title: Text(AppLanguage.tr('កំណត់ឡើងវិញ (មិនទាន់ស្កេន)', 'Reset (Not Scanned)'), style: TextStyle(color: textCol)),
                onTap: () => Navigator.pop(bCtx, 'reset'),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected != null) {
      final res = await AttendanceService.recordManualAttendance(
        classId: classId,
        studentId: studentId,
        status: selected,
      );
      if (res['success'] == true && mounted) {
        setState(() {
          s['today_status'] = selected == 'reset' ? null : selected;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] as String),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _class;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : AppColors.border;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final appBarBg = isDark ? const Color(0xFF1E293B) : AppColors.primary;

    if (c == null) {
      return Scaffold(
        backgroundColor: scaffoldBg,
        appBar: AppBar(
          title: Text(AppLanguage.tr('ព័ត៌មានថ្នាក់រៀន', 'Class Details')),
          backgroundColor: appBarBg,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: Center(
          child: Text(
            AppLanguage.tr('រកមិនឃើញព័ត៌មានថ្នាក់រៀនទេ', 'Class information not found'),
            style: TextStyle(color: subTextCol, fontSize: 15),
          ),
        ),
      );
    }

    final displayStudentCount = (widget.isStudentView || _isLoading) ? c.studentCount : _students.length;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          AppLanguage.tr('ព័ត៌មានថ្នាក់រៀន', 'Class Details'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: appBarBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: isDark
            ? const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1, color: Color(0xFF334155)),
              )
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: _loadStudents,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF1E3A8A), const Color(0xFF0F172A)]
                      : [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: isDark ? Border.all(color: const Color(0xFF334155)) : null,
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.3)
                        : AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          c.subjectCode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (c.isQrActive && c.canOpenOrScanNow) ? AppColors.success : Colors.white24,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          c.isPastDate
                              ? AppLanguage.tr('ផុតថ្ងៃរៀន', 'Expired')
                              : c.isEndedToday
                                  ? AppLanguage.tr('ផុតម៉ោងរៀន', 'Time Ended')
                                  : ((c.isQrActive && c.canOpenOrScanNow)
                                      ? AppLanguage.tr('● QR កំពុងបើក', '● Active QR')
                                      : AppLanguage.tr('○ QR បិទ', '○ Inactive QR')),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    c.subjectName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${c.semester} · ${AppLanguage.tr('ឆ្នាំសិក្សា', 'Academic Year')} ${c.academicYear}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  if ((c.classroom != null && c.classroom!.isNotEmpty) || c.gradeLevel != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.meeting_room_outlined, size: 15, color: Colors.white.withValues(alpha: 0.9)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            [
                              if (c.gradeLevel != null) 'ថ្នាក់ទី ${c.gradeLevel}',
                              if (c.classroom != null && c.classroom!.isNotEmpty) 'បន្ទប់ ${c.classroom!}',
                              if (ClassModel.shiftLabel(c.shift).isNotEmpty) ClassModel.shiftLabel(c.shift),
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(color: Colors.white24, height: 24),
                  Row(
                    children: [
                      const Icon(Icons.person_outline_rounded, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        '${AppLanguage.tr('គ្រូបង្រៀន៖ ', 'Lecturer: ')}${c.lecturerName ?? AppLanguage.tr("លោកគ្រូ", "Lecturer")}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        '${AppLanguage.tr('បន្ទប់៖ ', 'Room: ')}${c.room}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      const Spacer(),
                      const Icon(Icons.access_time_rounded, size: 18, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(
                        '${c.dayOfWeek} ${c.time}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: _buildInfoBox(
                    context: context,
                    title: AppLanguage.tr('សិស្សសរុប', 'Total Students'),
                    value: '$displayStudentCount ${AppLanguage.tr('នាក់', 'students')}',
                    icon: Icons.people_outline_rounded,
                    color: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInfoBox(
                    context: context,
                    title: AppLanguage.tr('វគ្គសិក្សា', 'Sessions'),
                    value: '${c.completedSessions}/${c.totalSessions} ${AppLanguage.tr('សប្តាហ៍', 'weeks')}',
                    icon: Icons.calendar_today_rounded,
                    color: const Color(0xFF0D9488),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            if (c.description != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppLanguage.tr('អំពីមុខវិជ្ជា', 'About Subject'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textCol,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.description!,
                      style: TextStyle(
                        fontSize: 14,
                        color: subTextCol,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            if (widget.isStudentView) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppLanguage.tr('កត់វត្តមានចូលរៀន', 'Attendance Check-In'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textCol,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (widget.attendance != null &&
                        (widget.attendance!.isPresent || widget.attendance!.isLate))
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: widget.attendance!.isPresent
                              ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                              : const Color(0xFFD97706).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              widget.attendance!.isPresent
                                  ? Icons.check_circle_rounded
                                  : Icons.access_time_filled_rounded,
                              color: widget.attendance!.isPresent
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFD97706),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.attendance!.isPresent
                                    ? AppLanguage.tr('អ្នកបានកត់វត្តមាន រួចរាល់ហើយ', 'You have already checked in')
                                    : AppLanguage.tr('អ្នកបានកត់វត្តមានយឺត រួចរាល់ហើយ', 'You have already checked in'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: widget.attendance!.isPresent
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFFD97706),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (!widget.isToday || c.isPastSession || c.isTooEarlyToday)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: c.isEndedToday
                              ? const Color(0xFFDC2626).withValues(alpha: 0.1)
                              : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          c.isEndedToday
                              ? AppLanguage.tr(
                                  'ម៉ោងរៀនបានបញ្ចប់ហើយ (${c.time}) — មិនអាចស្កេនកត់វត្តមានបានទៀតទេ',
                                  'Class session has ended (${c.time}) — check-in is closed',
                                )
                              : c.isTooEarlyToday
                                  ? AppLanguage.tr(
                                      'មិនទាន់ដល់ម៉ោងរៀនទេ (${c.time}) — អាចស្កេនបានមុនម៉ោងចូលរៀន ១៥ នាទី',
                                      'Class has not started yet (${c.time}) — opens 15 min before start',
                                    )
                                  : AppLanguage.tr(
                                      'អាចស្កេន QR ឬ Face ID បានតែក្នុងថ្ងៃរៀនជាក់ស្ដែងប៉ុណ្ណោះ',
                                      'QR Scan & Face ID Check-In are only available on today\'s session',
                                    ),
                          style: TextStyle(
                            fontSize: 13,
                            color: c.isEndedToday ? const Color(0xFFDC2626) : subTextCol,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: widget.onScanQr == null
                                  ? null
                                  : () {
                                      Navigator.pop(context);
                                      widget.onScanQr!();
                                    },
                              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                              label: Text(AppLanguage.tr('ស្កេន QR', 'Scan QR')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: widget.onFaceCheckIn == null
                                  ? null
                                  : () {
                                      Navigator.pop(context);
                                      widget.onFaceCheckIn!(c);
                                    },
                              icon: const Icon(Icons.face_retouching_natural_rounded, size: 18),
                              label: Text(AppLanguage.tr('Face ID', 'Face ID')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF7C3AED),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const StudentCampusLocationCard(),
              const SizedBox(height: 20),
            ],

            if (!widget.isStudentView) ...[
              if (widget.onShowQr != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onShowQr!();
                    },
                    icon: const Icon(Icons.qr_code_2_rounded, size: 20),
                    label: Text(
                      AppLanguage.tr('បង្ហាញ QR កត់វត្តមាន', 'Show Attendance QR'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLanguage.tr('បញ្ជីឈ្មោះសិស្សក្នុងថ្នាក់', 'Student Class Roster'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: textCol,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : AppColors.pillBg,
                    borderRadius: BorderRadius.circular(12),
                    border: isDark ? Border.all(color: const Color(0xFF334155)) : null,
                  ),
                  child: Text(
                    '$displayStudentCount ${AppLanguage.tr('នាក់', 'students')}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!widget.isStudentView && _students.isNotEmpty) ...[
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _multiSelectMode = !_multiSelectMode;
                        _selectedStudentIds.clear();
                      });
                    },
                    icon: Icon(_multiSelectMode ? Icons.close_rounded : Icons.checklist_rounded, size: 18),
                    label: Text(_multiSelectMode ? 'បិទការធីក' : 'កត់វត្តមានសិស្សគ្មានទូរស័ព្ទ'),
                  ),
                  if (_multiSelectMode) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          if (_selectedStudentIds.length == _students.length) {
                            _selectedStudentIds.clear();
                          } else {
                            for (final st in _students) {
                              final sid = st['id'] is int ? st['id'] as int : int.tryParse('${st['id']}');
                              if (sid != null) _selectedStudentIds.add(sid);
                            }
                          }
                        });
                      },
                      child: Text(
                        _selectedStudentIds.length == _students.length ? 'ដកធីកទាំងអស់' : 'ធីកទាំងអស់',
                      ),
                    ),
                  ],
                ],
              ),
              if (_multiSelectMode && _selectedStudentIds.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: _isSubmittingBulk ? null : () => _submitBulkAttendance('present'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                      child: Text('មករៀន (${_selectedStudentIds.length})'),
                    ),
                    ElevatedButton(
                      onPressed: _isSubmittingBulk ? null : () => _submitBulkAttendance('late'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
                      child: const Text('មកយឺត'),
                    ),
                    ElevatedButton(
                      onPressed: _isSubmittingBulk ? null : () => _submitBulkAttendance('absent'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                      child: const Text('អវត្តមាន'),
                    ),
                    ElevatedButton(
                      onPressed: _isSubmittingBulk ? null : () => _submitBulkAttendance('excused'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                      child: const Text('មានច្បាប់'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
            ],

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_students.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  children: [
                    Icon(Icons.people_outline_rounded, size: 36, color: subTextCol),
                    const SizedBox(height: 8),
                    Text(
                      (c.classroom == null || c.classroom!.isEmpty)
                          ? AppLanguage.tr(
                              'ថ្នាក់រៀននេះមិនទាន់បានកំណត់បន្ទប់រៀននៅឡើយទេ',
                              'This class has no classroom assigned yet',
                            )
                          : AppLanguage.tr(
                              'មិនទាន់មានសិស្សក្នុងបន្ទប់ "${c.classroom}" នៅឡើយទេ',
                              'No students registered in "${c.classroom}" yet',
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: subTextCol),
                    ),
                  ],
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _students.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final s = _students[index];
                  final name = (s['name'] ?? '').toString();
                  final latinName = (s['latin_name'] ?? '').toString();
                  final code = (s['student_code'] ?? '').toString();
                  final phone = (s['phone'] ?? '').toString();
                  final todayStatus = (s['today_status'] ?? '').toString();
                  final initial = name.isNotEmpty ? name.substring(0, 1) : '?';

                  final bool isPresent = todayStatus == 'present';
                  final bool isLate = todayStatus == 'late';
                  final bool isAbsent = todayStatus == 'absent';
                  final Color badgeColor = isPresent
                      ? (isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
                      : isLate
                          ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706))
                          : isAbsent
                              ? const Color(0xFFDC2626)
                              : subTextCol;
                  final Color badgeBg = isPresent
                      ? (isDark ? const Color(0xFF16A34A).withValues(alpha: 0.2) : const Color(0xFFF0FDF4))
                      : isLate
                          ? (isDark ? const Color(0xFFF59E0B).withValues(alpha: 0.2) : const Color(0xFFFFFBEB))
                          : isAbsent
                              ? const Color(0xFFDC2626).withValues(alpha: 0.15)
                              : (isDark ? const Color(0xFF334155).withValues(alpha: 0.4) : const Color(0xFFF1F5F9));
                  final String statusLabel = isPresent
                      ? AppLanguage.tr('មករៀន', 'Present')
                      : isLate
                          ? AppLanguage.tr('យឺត', 'Late')
                          : isAbsent
                              ? AppLanguage.tr('អវត្តមាន', 'Absent')
                              : AppLanguage.tr('មិនទាន់ស្កេន', 'Not scanned');

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        if (_multiSelectMode) ...[
                          Checkbox(
                            value: _selectedStudentIds.contains(
                              s['id'] is int ? s['id'] as int : int.tryParse('${s['id']}') ?? -1,
                            ),
                            activeColor: AppColors.primary,
                            onChanged: (checked) {
                              final sid = s['id'] is int ? s['id'] as int : int.tryParse('${s['id']}');
                              if (sid == null) return;
                              setState(() {
                                if (checked == true) {
                                  _selectedStudentIds.add(sid);
                                } else {
                                  _selectedStudentIds.remove(sid);
                                }
                              });
                            },
                          ),
                        ],
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: isDark
                              ? const Color(0xFF334155)
                              : AppColors.primaryLight.withValues(alpha: 0.5),
                          child: Text(
                            initial,
                            style: TextStyle(
                              color: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                latinName.isNotEmpty ? '$name ($latinName)' : name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: textCol,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [code, phone].where((v) => v.isNotEmpty).join(' · '),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: subTextCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: widget.isStudentView ? null : () => _showChangeAttendanceSheet(s, c.id),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  statusLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: badgeColor,
                                  ),
                                ),
                                if (!widget.isStudentView) ...[
                                  const SizedBox(width: 3),
                                  Icon(Icons.arrow_drop_down_rounded, size: 14, color: badgeColor),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildInfoBox({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : AppColors.border;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: subTextCol,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textCol,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
