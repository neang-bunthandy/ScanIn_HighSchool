// Student home dashboard and today class schedule.
import 'package:flutter/material.dart';
import '../../core/api_config.dart';
import '../../core/app_colors.dart';
import '../../core/app_language.dart';
import '../../core/app_datetime.dart';
import '../../models/user_model.dart';
import '../../models/class_model.dart';
import '../../models/attendance_model.dart';
import '../../widgets/week_day_strip.dart';
import '../lecturer/class_detail_screen.dart';

class StudentDashboardScreen extends StatefulWidget {
  final UserModel student;
  final List<ClassModel> classes;
  final List<AttendanceModel> attendances;
  final bool isLoading;
  final VoidCallback onScanQr;
  final void Function(ClassModel)? onFaceCheckIn;
  final VoidCallback? onGoToProfileTab;
  final int unreadAnnouncementsCount;
  final VoidCallback? onOpenAnnouncements;
  final Future<void> Function()? onRefresh;

  const StudentDashboardScreen({
    super.key,
    required this.student,
    required this.classes,
    this.attendances = const [],
    this.isLoading = false,
    required this.onScanQr,
    this.onFaceCheckIn,
    this.onGoToProfileTab,
    this.unreadAnnouncementsCount = 0,
    this.onOpenAnnouncements,
    this.onRefresh,
  });

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  late DateTime _selectedDate;
  bool _showAllClasses = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.student;
    final classes = widget.classes;
    final isLoading = widget.isLoading;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : AppColors.border;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final dayClasses = classes.where((c) {
      return AppDateTime.matchesClassSchedule(c.dayOfWeek, c.classDate, _selectedDate);
    }).toList();
    final displayClasses = _showAllClasses ? classes : dayClasses;

    final List<String> headerParts = [];
    if (student.gradeLevel != null) {
      headerParts.add('ថ្នាក់ទី ${student.gradeLevel}');
    }
    if (student.classroom != null && student.classroom!.isNotEmpty) {
      headerParts.add('បន្ទប់ ${student.classroom!}');
    }
    final shiftText = ClassModel.shiftLabel(student.shift);
    if (shiftText.isNotEmpty) {
      headerParts.add(shiftText);
    }
    final String studentSubtitleText = headerParts.isNotEmpty
        ? headerParts.join(' · ')
        : AppDateTime.formatHeaderDate(DateTime.now());

    final scrollBody = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: widget.onGoToProfileTab,
                  borderRadius: BorderRadius.circular(10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 52,
                      height: 60,
                      color: Colors.white.withValues(alpha: 0.2),
                      child: student.avatarUrl != null && student.avatarUrl!.isNotEmpty
                          ? Image.network(
                              ApiConfig.resolveImageUrl(student.avatarUrl) ?? student.avatarUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                            )
                          : const Icon(
                              Icons.person_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${AppLanguage.tr('សួស្តី ', 'Hello, ')}${student.name}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        studentSubtitleText,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onOpenAnnouncements != null)
                  IconButton(
                    onPressed: widget.onOpenAnnouncements,
                    tooltip: AppLanguage.tr('សេចក្ដីជូនដំណឹង', 'Announcements'),
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.notifications_rounded, color: Colors.white, size: 22),
                        ),
                        if (widget.unreadAnnouncementsCount > 0)
                          Positioned(
                            right: -3,
                            top: -3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                widget.unreadAnnouncementsCount > 9
                                    ? '9+'
                                    : '${widget.unreadAnnouncementsCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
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
            child: WeekDayStrip(
              selectedDate: _selectedDate,
              classes: classes,
              onSelectDate: (d) {
                setState(() {
                  _selectedDate = d;
                  _showAllClasses = false;
                });
              },
                onResetToToday: () {
                  setState(() {
                    _selectedDate = DateTime.now();
                    _showAllClasses = false;
                  });
                },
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    _showAllClasses
                        ? AppLanguage.tr('ថ្នាក់ទាំងអស់', 'All Classes')
                        : AppLanguage.tr('ថ្នាក់រៀនតាមថ្ងៃ', 'Classes by Day'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: textCol,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${displayClasses.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              if (classes.isNotEmpty)
                InkWell(
                  onTap: () => setState(() => _showAllClasses = !_showAllClasses),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _showAllClasses
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: _showAllClasses ? 1.0 : 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showAllClasses ? Icons.calendar_today_rounded : Icons.list_alt_rounded,
                          size: 13,
                          color: _showAllClasses ? Colors.white : AppColors.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _showAllClasses
                              ? AppLanguage.tr('មើលតាមថ្ងៃ', 'Filter by Day')
                              : AppLanguage.tr('មើលទាំងអស់ (${classes.length})', 'View All (${classes.length})'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _showAllClasses ? Colors.white : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (isLoading && classes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (classes.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Icon(Icons.class_outlined, size: 38, color: subTextCol),
                  const SizedBox(height: 10),
                  Text(
                    AppLanguage.tr(
                      'មិនទាន់មានមុខវិជ្ជាក្នុងបន្ទប់រៀនរបស់អ្នកនៅឡើយទេ',
                      'No classes found for your classroom yet',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: subTextCol, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            )
          else if (displayClasses.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.event_busy_rounded, size: 26, color: subTextCol),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLanguage.tr(
                      'គ្មានថ្នាក់រៀនសម្រាប់ ${AppDateTime.formatTimetableDate(_selectedDate)} ទេ',
                      'No classes scheduled for ${AppDateTime.formatTimetableDate(_selectedDate)}',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: textCol, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () {

                      for (int i = 0; i < 14; i++) {
                        final checkDate = DateTime.now().add(Duration(days: i));
                        if (classes.any((c) => AppDateTime.matchesClassSchedule(c.dayOfWeek, c.classDate, checkDate))) {
                          setState(() {
                            _selectedDate = checkDate;
                            _showAllClasses = false;
                          });
                          break;
                        }
                      }
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                    label: Text(
                      AppLanguage.tr('មើលថ្នាក់រៀនបន្ទាប់ ➔', 'View upcoming class ➔'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: displayClasses.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final c = displayClasses[index];
                return _buildClassCard(
                  context,
                  c,
                  cardBg: const Color(0xFFF8FAFC),
                  borderCol: borderCol,
                  textCol: textCol,
                  subTextCol: subTextCol,
                  isDark: isDark,
                );
              },
            ),
              ],
            ),
          ),
        ],
      ),
    );

    if (widget.onRefresh != null) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: widget.onRefresh!,
        child: scrollBody,
      );
    }
    return scrollBody;
  }

  Widget _buildClassCard(
    BuildContext context,
    ClassModel c, {
    required Color cardBg,
    required Color borderCol,
    required Color textCol,
    required Color subTextCol,
    required bool isDark,
  }) {
    AttendanceModel? att;
    for (final item in widget.attendances) {
      if (item.classId == c.id) {
        att = item;
        break;
      }
    }
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final isFuture = _showAllClasses ? c.isFutureDate : (targetDate.isAfter(todayDate) || c.isFutureDate);
    final isPast = _showAllClasses ? c.isPastDate : (targetDate.isBefore(todayDate) || c.isPastDate);

    Widget statusBadge;
    if (att != null && att.isPresent) {
      statusBadge = _buildBadge(
        label: AppLanguage.tr('វត្តមាន', 'Present'),
        color: const Color(0xFF16A34A),
        bgColor: isDark ? const Color(0xFF16A34A).withValues(alpha: 0.15) : const Color(0xFFDCFCE7),
      );
    } else if (att != null && att.isLate) {
      statusBadge = _buildBadge(
        label: AppLanguage.tr('យឺត', 'Late'),
        color: const Color(0xFFD97706),
        bgColor: isDark ? const Color(0xFFD97706).withValues(alpha: 0.15) : const Color(0xFFFEF3C7),
      );
    } else if (isFuture) {
      statusBadge = _buildBadge(
        label: AppLanguage.tr('មិនទាន់ដល់ថ្ងៃ', 'Upcoming'),
        color: Colors.black,
        bgColor: Colors.black.withValues(alpha: 0.08),
      );
    } else if (c.isPastDate) {
      statusBadge = _buildBadge(
        label: AppLanguage.tr('ផុតថ្ងៃរៀន', 'Expired'),
        color: subTextCol,
        bgColor: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
      );
    } else if (isPast || c.isEndedToday) {
      statusBadge = _buildBadge(
        label: isPast
            ? AppLanguage.tr('អវត្តមាន', 'Absent')
            : AppLanguage.tr('ផុតម៉ោងស្កេន', 'Time Ended'),
        color: const Color(0xFFDC2626),
        bgColor: isDark ? const Color(0xFFDC2626).withValues(alpha: 0.15) : const Color(0xFFFEE2E2),
      );
    } else if (c.isTooEarlyToday) {
      statusBadge = _buildBadge(
        label: AppLanguage.tr('មិនទាន់ដល់ម៉ោង', 'Starts Soon'),
        color: const Color(0xFF0284C7),
        bgColor: isDark ? const Color(0xFF0284C7).withValues(alpha: 0.15) : const Color(0xFFE0F2FE),
      );
    } else {
      statusBadge = _buildBadge(
        label: AppLanguage.tr('មិនទាន់ស្កេន', 'Not Scanned'),
        color: const Color(0xFF7C3AED),
        bgColor: isDark ? const Color(0xFF7C3AED).withValues(alpha: 0.15) : const Color(0xFFEDE9FE),
      );
    }

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ClassDetailScreen(
              classModel: c,
              isStudentView: true,
              onScanQr: widget.onScanQr,
              onFaceCheckIn: widget.onFaceCheckIn,
              attendance: att,
              isToday: !isFuture && !isPast,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderCol),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                color: AppColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Text(
                    c.subjectName,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: textCol,
                    ),
                  ),
                  const SizedBox(height: 6),

                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time_rounded, size: 11, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              c.time,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        c.classDate != null && c.classDate!.isNotEmpty
                            ? AppDateTime.formatSessionDate(DateTime.tryParse(c.classDate!) ?? _selectedDate)
                            : (c.dayOfWeek.isNotEmpty ? c.dayOfWeek : AppDateTime.dayOfWeek(_selectedDate)),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: subTextCol,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  Row(
                    children: [
                      Icon(Icons.person_outline_rounded, size: 13, color: subTextCol),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          c.lecturerName ?? AppLanguage.tr('គ្រូបង្រៀន', 'Lecturer'),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: subTextCol),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${AppLanguage.tr('បន្ទប់', 'Room')} ${c.room.isNotEmpty ? c.room : '-'}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: subTextCol,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      statusBadge,
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 13,
              color: isDark ? const Color(0xFF64748B) : const Color(0xFFCBD5E1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
