// Attendance audit, Excel/PDF export, and GPS settings screen.
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/class_model.dart';
import '../models/attendance_model.dart';
import '../models/user_model.dart';
import '../services/class_service.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../utils/web_export_helper.dart';
import 'admin_scaffold.dart';

class AdminAttendancesScreen extends StatefulWidget {
  final int? initialClassId;

  const AdminAttendancesScreen({super.key, this.initialClassId});

  @override
  State<AdminAttendancesScreen> createState() => _AdminAttendancesScreenState();
}

class _AdminAttendancesScreenState extends State<AdminAttendancesScreen> {
  List<ClassModel> _classes = [];
  int? _selectedClassId;
  List<AttendanceModel> _attendances = [];
  UserModel? _currentUser;
  bool _isLoading = true;

  List<ClassModel> _filterForRole(List<ClassModel> allClasses, UserModel? user) {
    if (user?.role == 'lecturer' && user?.id != null) {
      return allClasses.where((c) => c.lecturerId == user!.id).toList();
    }
    return allClasses;
  }

  @override
  void initState() {
    super.initState();
    _currentUser = AuthService.cachedUser;
    final cached = ClassService.cachedClasses;
    if (cached != null) {
      _classes = _filterForRole(cached, _currentUser);
      int? selectedId = widget.initialClassId;
      if (_classes.isNotEmpty) {
        if (selectedId == null || !_classes.any((c) => c.id == selectedId)) {
          selectedId = _classes.first.id;
        }
      }
      _selectedClassId = selectedId;
      if (selectedId != null) {
        _loadAttendancesForClass(selectedId);
      } else {
        _isLoading = false;
      }
    } else {
      _initData();
    }
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    final user = await AuthService.getCurrentUser();
    final allClasses = await ClassService.getStudentClasses();
    final displayClasses = _filterForRole(allClasses, user);

    int? selectedId = widget.initialClassId;

    if (displayClasses.isNotEmpty) {
      if (selectedId == null || !displayClasses.any((c) => c.id == selectedId)) {
        selectedId = displayClasses.first.id;
      }
    }

    List<AttendanceModel> atts = [];
    if (selectedId != null) {
      atts = await AttendanceService.getClassAttendances(selectedId);
    }

    if (mounted) {
      setState(() {
        _currentUser = user;
        _classes = displayClasses;
        _selectedClassId = selectedId;
        _attendances = atts;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadAttendancesForClass(int classId) async {
    setState(() {
      _selectedClassId = classId;
      _isLoading = true;
    });

    final atts = await AttendanceService.getClassAttendances(classId);
    if (mounted) {
      setState(() {
        _attendances = atts;
        _isLoading = false;
      });
    }
  }

  Future<void> _exportExcelCsv() async {
    if (_attendances.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLanguage.tr(
            'គ្មានកំណត់ត្រាវត្តមានសម្រាប់ Export ទេ',
            'No attendance records to export',
          )),
        ),
      );
      return;
    }

    final selectedClass = _classes.where((c) => c.id == _selectedClassId).firstOrNull;
    final safeCode = (selectedClass?.subjectCode ?? 'all')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final today = DateTime.now().toIso8601String().split('T').first;
    final filename = 'attendance_${safeCode}_$today.csv';

    Uint8List? bytes;
    if (_selectedClassId != null) {
      bytes = await AttendanceService.fetchExportCsvBytes(classId: _selectedClassId!);
    }

    if (bytes == null) {
      final header = [
        '#',
        'Student Code',
        'Student Name',
        'Class Code',
        'Class Name',
        'Date',
        'Time Scanned',
        'Status',
        'Note / Reason',
      ].join(',');

      final rows = _attendances.asMap().entries.map((entry) {
        final idx = entry.key + 1;
        final a = entry.value;
        final scanTime = a.scannedAt != null
            ? '${a.scannedAt!.hour.toString().padLeft(2, '0')}:${a.scannedAt!.minute.toString().padLeft(2, '0')}'
            : '-';
        return [
          idx,
          '"${a.studentCode}"',
          '"${a.studentName.replaceAll('"', '""')}"',
          '"${a.subjectCode ?? selectedClass?.subjectCode ?? ''}"',
          '"${(a.subjectName ?? selectedClass?.subjectName ?? '').replaceAll('"', '""')}"',
          '"${a.date}"',
          '"$scanTime"',
          '"${a.statusText}"',
          '"${(a.note ?? '').replaceAll('"', '""')}"',
        ].join(',');
      });

      final csv = [header, ...rows].join('\r\n');
      bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
    }

    downloadBytesFile(bytes: bytes, filename: filename);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLanguage.tr(
          'បានទាញយកឯកសារ Excel ($filename) រួចរាល់!',
          'Downloaded Excel CSV ($filename) successfully!',
        )),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  String _escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
  }

  Future<void> _showBulkCheckInDialog() async {
    if (_selectedClassId == null) return;
    final students = await ClassService.getClassStudents(_selectedClassId!);
    if (!mounted) return;
    if (students.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLanguage.tr('មិនមានសិស្សក្នុងថ្នាក់នេះទេ', 'No students in this class')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final Set<int> selectedIds = {};
    String selectedStatus = 'present';
    final noteCtrl = TextEditingController(text: 'គ្មានទូរស័ព្ទ (គ្រូកត់ជំនួស)');
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            AppLanguage.tr('កត់វត្តមានសិស្សគ្មានទូរស័ព្ទ', 'Bulk Manual Check-In'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          content: SizedBox(
            width: 520,
            height: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedStatus,
                        decoration: InputDecoration(
                          labelText: AppLanguage.tr('ស្ថានភាព', 'Status'),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'present', child: Text('មករៀន')),
                          DropdownMenuItem(value: 'late', child: Text('មកយឺត')),
                          DropdownMenuItem(value: 'absent', child: Text('អវត្តមាន')),
                          DropdownMenuItem(value: 'excused', child: Text('មានច្បាប់')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDlg(() => selectedStatus = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton.icon(
                      onPressed: () {
                        setDlg(() {
                          if (selectedIds.length == students.length) {
                            selectedIds.clear();
                          } else {
                            for (final s in students) {
                              final id = s['id'] is int ? s['id'] as int : int.tryParse('${s['id']}');
                              if (id != null) selectedIds.add(id);
                            }
                          }
                        });
                      },
                      icon: const Icon(Icons.select_all_rounded, size: 18),
                      label: Text(
                        selectedIds.length == students.length ? 'ដកធីកទាំងអស់' : 'ធីកទាំងអស់',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(
                    labelText: AppLanguage.tr('កំណត់សម្គាល់', 'Note'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ListView.builder(
                      itemCount: students.length,
                      itemBuilder: (_, idx) {
                        final s = students[idx];
                        final id = s['id'] is int ? s['id'] as int : int.tryParse('${s['id']}') ?? 0;
                        final name = (s['name'] ?? '').toString();
                        final code = (s['student_code'] ?? '').toString();
                        final checked = selectedIds.contains(id);
                        return CheckboxListTile(
                          value: checked,
                          dense: true,
                          activeColor: AppColors.primary,
                          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(code.isNotEmpty ? 'អត្តលេខ: $code' : ''),
                          onChanged: (v) {
                            setDlg(() {
                              if (v == true) {
                                selectedIds.add(id);
                              } else {
                                selectedIds.remove(id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
            ),
            ElevatedButton.icon(
              onPressed: (isSaving || selectedIds.isEmpty)
                  ? null
                  : () async {
                      setDlg(() => isSaving = true);
                      final res = await AttendanceService.recordManualBulkAttendance(
                        classId: _selectedClassId!,
                        studentIds: selectedIds.toList(),
                        status: selectedStatus,
                        note: noteCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res['message']?.toString() ?? ''),
                          backgroundColor: res['success'] == true ? AppColors.primary : AppColors.error,
                        ),
                      );
                      if (res['success'] == true) {
                        await _loadAttendancesForClass(_selectedClassId!);
                      }
                    },
              icon: const Icon(Icons.check_rounded, color: Colors.white),
              label: Text(
                'រក្សាទុក (${selectedIds.length} នាក់)',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ],
        ),
      ),
    );
    noteCtrl.dispose();
  }

  /// បើកផ្ទាំងរបាយការណ៍ផ្លូវការសម្រាប់ Print / Save as PDF (គាំទ្រអក្សរខ្មែរ ១០០%)
  void _exportPdfPrint() {
    if (_attendances.isEmpty) return;

    final selectedClass = _classes.where((c) => c.id == _selectedClassId).firstOrNull;
    final present = _attendances.where((a) => a.isPresent).length;
    final lateCount = _attendances.where((a) => a.isLate).length;
    final absent = _attendances.where((a) => a.isAbsent).length;
    final excused = _attendances.where((a) => a.status.toLowerCase() == 'excused').length;
    final total = _attendances.length;
    final today = DateTime.now().toIso8601String().split('T').first;

    final rowsHtml = _attendances.asMap().entries.map((entry) {
      final idx = entry.key + 1;
      final a = entry.value;
      final scanTime = a.scannedAt != null
          ? '${a.scannedAt!.hour.toString().padLeft(2, '0')}:${a.scannedAt!.minute.toString().padLeft(2, '0')}'
          : '-';
      final badgeClass = a.isPresent
          ? 'st-present'
          : (a.isLate ? 'st-late' : (a.status.toLowerCase() == 'excused' ? 'st-excused' : 'st-absent'));
      return '''
        <tr>
          <td style="text-align:center;">$idx</td>
          <td>${_escapeHtml(a.studentCode)}</td>
          <td><strong>${_escapeHtml(a.studentName)}</strong></td>
          <td style="text-align:center;">${_escapeHtml(a.date)}</td>
          <td style="text-align:center;">$scanTime</td>
          <td style="text-align:center;"><span class="badge $badgeClass">${_escapeHtml(a.statusText)}</span></td>
          <td>${_escapeHtml(a.note ?? '')}</td>
        </tr>
      ''';
    }).join('\n');

    final subjectTitle = selectedClass != null
        ? '${_escapeHtml(selectedClass.subjectCode)} — ${_escapeHtml(selectedClass.subjectName)}'
        : 'គ្រប់មុខវិជ្ជា';
    final deptInfo = selectedClass != null ? _escapeHtml(selectedClass.classroom ?? '-') : '-';
    final lecturerInfo = selectedClass != null ? _escapeHtml(selectedClass.lecturerName ?? '-') : '-';

    final html = '''
<!DOCTYPE html>
<html lang="km">
<head>
  <meta charset="UTF-8">
  <title>Attendance Report - $subjectTitle</title>
  <style>
    @page { size: A4; margin: 16mm; }
    body {
      font-family: "Khmer OS Siemreap", "Noto Sans Khmer", "Battambang", Arial, sans-serif;
      color: #1e293b;
      margin: 0;
      padding: 20px;
      font-size: 12px;
    }
    .header {
      text-align: center;
      border-bottom: 2px solid #2563eb;
      padding-bottom: 12px;
      margin-bottom: 16px;
    }
    .header h1 { margin: 0 0 4px; font-size: 18px; color: #0f172a; }
    .header p { margin: 0; color: #64748b; font-size: 12px; }
    .meta {
      display: flex;
      justify-content: space-between;
      background: #f8fafc;
      border: 1px solid #e2e8f0;
      border-radius: 8px;
      padding: 10px 14px;
      margin-bottom: 14px;
      line-height: 1.7;
    }
    .summary {
      display: flex;
      gap: 10px;
      margin-bottom: 14px;
    }
    .sum-box {
      flex: 1;
      border: 1px solid #e2e8f0;
      border-radius: 6px;
      padding: 8px;
      text-align: center;
    }
    .sum-box .num { font-size: 16px; font-weight: bold; }
    .sum-box .lbl { font-size: 11px; color: #64748b; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 24px; }
    th, td { border: 1px solid #cbd5e1; padding: 7px 8px; text-align: left; }
    th { background: #f1f5f9; font-weight: bold; color: #0f172a; text-align: center; }
    .badge { padding: 2px 8px; border-radius: 10px; font-size: 11px; font-weight: bold; }
    .st-present { background: #dcfce7; color: #166534; }
    .st-late { background: #fef3c7; color: #92400e; }
    .st-excused { background: #dbeafe; color: #1e40af; }
    .st-absent { background: #fee2e2; color: #991b1b; }
    .signatures {
      display: flex;
      justify-content: space-between;
      margin-top: 36px;
      padding: 0 24px;
    }
    .sig-box { text-align: center; width: 200px; }
    .sig-line { margin-top: 52px; border-top: 1px solid #64748b; padding-top: 4px; font-size: 11px; }
  </style>
</head>
<body>
  <div class="header">
    <h1>របាយការណ៍វត្តមាននិស្សិត</h1>
    <p>ScanIn Smart Attendance System • ថ្ងៃបោះពុម្ព៖ $today</p>
  </div>
  <div class="meta">
    <div>
      <strong>មុខវិជ្ជា៖</strong> $subjectTitle<br>
      <strong>ដេប៉ាតឺម៉ង់៖</strong> $deptInfo
    </div>
    <div>
      <strong>គ្រូបង្រៀន៖</strong> $lecturerInfo<br>
      <strong>ចំនួនសរុប៖</strong> $total នាក់
    </div>
  </div>
  <div class="summary">
    <div class="sum-box"><div class="num">$total</div><div class="lbl">សរុប</div></div>
    <div class="sum-box"><div class="num" style="color:#16a34a;">$present</div><div class="lbl">មករៀន</div></div>
    <div class="sum-box"><div class="num" style="color:#d97706;">$lateCount</div><div class="lbl">យឺត</div></div>
    <div class="sum-box"><div class="num" style="color:#2563eb;">$excused</div><div class="lbl">ច្បាប់</div></div>
    <div class="sum-box"><div class="num" style="color:#dc2626;">$absent</div><div class="lbl">អវត្តមាន</div></div>
  </div>
  <table>
    <thead>
      <tr>
        <th style="width:36px;">ល.រ</th>
        <th style="width:100px;">អត្តលេខ</th>
        <th>ឈ្មោះនិស្សិត</th>
        <th style="width:95px;">កាលបរិច្ឆេទ</th>
        <th style="width:70px;">ម៉ោងស្កេន</th>
        <th style="width:110px;">ស្ថានភាព</th>
        <th>កំណត់សម្គាល់</th>
      </tr>
    </thead>
    <tbody>
      $rowsHtml
    </tbody>
  </table>
  <div class="signatures">
    <div class="sig-box">
      <strong>សាស្ត្រាចារ្យទទួលបន្ទុក</strong>
      <div class="sig-line">ហត្ថលេខា និងឈ្មោះ</div>
    </div>
    <div class="sig-box">
      <strong>ការិយាល័យសិក្សា / រដ្ឋបាល</strong>
      <div class="sig-line">បានពិនិត្យ និងឯកភាព</div>
    </div>
  </div>
</body>
</html>
''';

    printHtmlReport(html);
  }

  /// បើកផ្ទាំង Dialog ឱ្យគ្រូ ឬ Admin កែប្រែស្ថានភាពវត្តមានសិស្សជាក់ស្តែង
  Future<void> _showEditAttendanceDialog(AttendanceModel item) async {
    String currentStatus = item.status;
    final noteCtrl = TextEditingController(text: item.note ?? '');

    await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDlgState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final textCol = isDark ? Colors.white : AppColors.textPrimary;
            final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.edit_note_rounded, color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLanguage.tr('កែប្រែស្ថានភាពវត្តមានជាក់ស្តែង', 'Edit Actual Attendance'),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textCol),
                        ),
                        Text(
                          '${item.studentName} (${item.studentCode})',
                          style: TextStyle(fontSize: 12, color: subTextCol),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppLanguage.tr('ជ្រើសរើសស្ថានភាពវត្តមាន៖', 'Select Attendance Status:'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                    ),
                    const SizedBox(height: 12),
                    // Status Options: present, late, absent, excused
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildStatusChoice(
                          label: AppLanguage.tr('វត្តមាន', 'Present'),
                          icon: Icons.check_circle_rounded,
                          color: const Color(0xFF16A34A),
                          isSelected: currentStatus == 'present',
                          onTap: () => setDlgState(() => currentStatus = 'present'),
                        ),
                        _buildStatusChoice(
                          label: AppLanguage.tr('មកយឺត', 'Late'),
                          icon: Icons.access_time_filled_rounded,
                          color: const Color(0xFFD97706),
                          isSelected: currentStatus == 'late',
                          onTap: () => setDlgState(() => currentStatus = 'late'),
                        ),
                        _buildStatusChoice(
                          label: AppLanguage.tr('អវត្តមាន', 'Absent'),
                          icon: Icons.cancel_rounded,
                          color: const Color(0xFFDC2626),
                          isSelected: currentStatus == 'absent',
                          onTap: () => setDlgState(() => currentStatus = 'absent'),
                        ),
                        _buildStatusChoice(
                          label: AppLanguage.tr('មានច្បាប់', 'Excused'),
                          icon: Icons.event_note_rounded,
                          color: const Color(0xFF2563EB),
                          isSelected: currentStatus == 'excused',
                          onTap: () => setDlgState(() => currentStatus = 'excused'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Quick Note Presets
                    Text(
                      AppLanguage.tr('កំណត់សម្គាល់៖', 'Note / Reason:'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildQuickChip('មានច្បាប់ឈឺ', noteCtrl),
                        _buildQuickChip('ធុរៈគ្រួសារ', noteCtrl),
                        _buildQuickChip('មកយឺត', noteCtrl),
                        _buildQuickChip('ទូរស័ព្ទអស់ថ្ម', noteCtrl),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      decoration: InputDecoration(
                        hintText: AppLanguage.tr('បញ្ចូលមូលហេតុ ឬចំណាំផ្សេងៗ...', 'Enter reason or note...'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx, true);
                    final noteText = noteCtrl.text.trim();
                    final success = await AttendanceService.updateAttendanceStatus(
                      item.id,
                      currentStatus,
                      note: noteText.isNotEmpty ? noteText : null,
                    );
                    if (success) {
                      setState(() {
                        final idx = _attendances.indexWhere((a) => a.id == item.id);
                        if (idx != -1) {
                          _attendances[idx] = AttendanceModel(
                            id: item.id,
                            classId: item.classId,
                            studentId: item.studentId,
                            studentName: item.studentName,
                            studentCode: item.studentCode,
                            status: currentStatus,
                            scannedAt: (currentStatus == 'absent' || currentStatus == 'excused') ? null : (item.scannedAt ?? DateTime.now()),
                            date: item.date,
                            note: noteText.isNotEmpty ? noteText : item.note,
                            createdAt: item.createdAt,
                          );
                        }
                      });
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(AppLanguage.tr(
                              'បានកែប្រែវត្តមាន ${item.studentName} ចូល Database រួចរាល់!',
                              'Updated attendance in database successfully!',
                            )),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(AppLanguage.tr('រក្សាទុក', 'Save')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStatusChoice({
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : Colors.grey.withValues(alpha: 0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? color : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickChip(String text, TextEditingController controller) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 11)),
      onPressed: () {
        controller.text = text;
      },
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final isLecturer = _currentUser?.role == 'lecturer';

    return AdminScaffold(
      title: isLecturer
          ? AppLanguage.tr('វត្តមានសិស្សក្នុងថ្នាក់', 'Class Attendance')
          : AppLanguage.tr('របាយការណ៍ និងគ្រប់គ្រងវត្តមាន', 'Attendance Management'),
      currentRoute: AppRoutes.attendances,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _selectedClassId != null
            ? _loadAttendancesForClass(_selectedClassId!)
            : _initData(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(MediaQuery.of(context).size.width < 768 ? 16 : 32),
        children: [
          // Filter & Class Dropdown Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: LayoutBuilder(
              builder: (context, filterConstraints) {
                final isNarrow = filterConstraints.maxWidth < 600;
                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppLanguage.tr('ជ្រើសរើសថ្នាក់រៀន៖', 'Select Class:'),
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textCol),
                      ),
                      const SizedBox(height: 8),
                      if (_classes.isNotEmpty)
                        DropdownButton<int>(
                          isExpanded: true,
                          value: _selectedClassId,
                          dropdownColor: cardBg,
                          style: TextStyle(color: textCol, fontSize: 14),
                          items: _classes.map((c) {
                            return DropdownMenuItem<int>(
                              value: c.id,
                              child: Text('${c.subjectCode} - ${c.subjectName}${c.classDate != null && c.classDate!.isNotEmpty ? ' (${c.classDate})' : (c.dayOfWeek.isNotEmpty ? ' (${c.dayOfWeek})' : '')}', overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) _loadAttendancesForClass(val);
                          },
                        )
                      else
                        Text(AppLanguage.tr('គ្មានថ្នាក់រៀន', 'No classes'), style: TextStyle(color: subTextCol)),
                    ],
                  );
                }
                return Row(
                  children: [
                    Text(
                      AppLanguage.tr('ជ្រើសរើសថ្នាក់រៀន៖', 'Select Class:'),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textCol),
                    ),
                    const SizedBox(width: 16),
                    if (_classes.isNotEmpty)
                      Expanded(
                        child: DropdownButton<int>(
                          isExpanded: true,
                          value: _selectedClassId,
                          dropdownColor: cardBg,
                          style: TextStyle(color: textCol, fontSize: 14),
                          items: _classes.map((c) {
                            return DropdownMenuItem<int>(
                              value: c.id,
                              child: Text('${c.subjectCode} - ${c.subjectName}${c.classDate != null && c.classDate!.isNotEmpty ? ' (${c.classDate})' : (c.dayOfWeek.isNotEmpty ? ' (${c.dayOfWeek})' : '')}', overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) _loadAttendancesForClass(val);
                          },
                        ),
                      )
                    else
                      Text(AppLanguage.tr('គ្មានថ្នាក់រៀន', 'No classes'), style: TextStyle(color: subTextCol)),
                    const SizedBox(width: 16),
                    if (_selectedClassId != null)
                      IconButton(
                        tooltip: 'Refresh',
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: () => _loadAttendancesForClass(_selectedClassId!),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // Attendance Records Table
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguage.tr('កំណត់ត្រាវត្តមានសិស្សជាក់ស្តែង', 'Class Attendances List'),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textCol),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isLecturer
                                  ? AppLanguage.tr(
                                      'គ្រូអាចចុចប៊ូតុង "កែប្រែ" ដើម្បីប្តូរវត្តមានជាក់ស្តែងក្នុងថ្នាក់ (មក, យឺត, អវត្តមាន ឬច្បាប់)',
                                      'Lecturers can click Edit to change actual attendance status in class',
                                    )
                                  : AppLanguage.tr(
                                      'សវនកម្ម និងពិនិត្យរបាយការណ៍វត្តមានសិស្សទូទាំងវិទ្យាល័យ',
                                      'Audit and review school-wide student attendance reports',
                                    ),
                              style: TextStyle(fontSize: 12, color: subTextCol),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.checklist_rounded, size: 16, color: Colors.white),
                        label: Text(
                          AppLanguage.tr('កត់វត្តមានសិស្សគ្មានទូរស័ព្ទ', 'Bulk Check-In'),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _selectedClassId == null ? null : _showBulkCheckInDialog,
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.table_view_rounded, size: 16),
                        label: Text(AppLanguage.tr('Export Excel', 'Export Excel')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF10B981),
                          side: const BorderSide(color: Color(0xFF10B981)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _attendances.isEmpty ? null : _exportExcelCsv,
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                        label: Text(AppLanguage.tr('Print / PDF', 'Print / PDF')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _attendances.isEmpty ? null : _exportPdfPrint,
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${_attendances.length} ${AppLanguage.tr('កំណត់ត្រា', 'Records')}',
                          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                  )
                else if (_attendances.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        AppLanguage.tr('មិនទាន់មានកំណត់ត្រាវត្តមានក្នុងថ្នាក់នេះទេ', 'No attendance records for this class yet'),
                        style: TextStyle(color: subTextCol),
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, tableConstraints) {
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: tableConstraints.maxWidth),
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(
                              isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            ),
                            columns: [
                              DataColumn(label: Text(AppLanguage.tr('ID', 'ID'))),
                              DataColumn(label: Text(AppLanguage.tr('អត្តលេខសិស្ស', 'Student Code'))),
                              DataColumn(label: Text(AppLanguage.tr('ឈ្មោះសិស្ស', 'Student Name'))),
                              DataColumn(label: Text(AppLanguage.tr('ស្ថានភាព', 'Status'))),
                              DataColumn(label: Text(AppLanguage.tr('កាលបរិច្ឆេទ', 'Date'))),
                              DataColumn(label: Text(AppLanguage.tr('ម៉ោងស្កេន', 'Scanned Time'))),
                              DataColumn(label: Text(AppLanguage.tr('សម្គាល់', 'Note'))),
                              DataColumn(label: Text(AppLanguage.tr('សកម្មភាព', 'Actions'))),
                            ],
                            rows: _attendances.map((a) {
                              Color statusColor;
                              String statusLabel;
                              if (a.isLate) {
                                statusColor = const Color(0xFFD97706);
                                statusLabel = AppLanguage.tr('យឺត', 'Late');
                              } else if (a.isAbsent) {
                                statusColor = const Color(0xFFDC2626);
                                statusLabel = AppLanguage.tr('អវត្តមាន', 'Absent');
                              } else if (a.isExcused) {
                                statusColor = const Color(0xFF2563EB);
                                statusLabel = AppLanguage.tr('មានច្បាប់', 'Excused');
                              } else {
                                statusColor = const Color(0xFF16A34A);
                                statusLabel = AppLanguage.tr('មក', 'Present');
                              }

                              return DataRow(
                                cells: [
                                  DataCell(Text('#${a.id}')),
                                  DataCell(Text(a.studentCode.isNotEmpty ? a.studentCode : '-', style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(a.studentName)),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(a.date)),
                                  DataCell(Text(a.scannedAt != null ? a.scannedAt!.toLocal().toString().substring(11, 16) : '-')),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: (a.checkInMethod == 'face_id'
                                                    ? const Color(0xFF8B5CF6)
                                                    : const Color(0xFF64748B))
                                                .withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            a.checkInMethod == 'face_id' ? 'Face ID' : 'QR',
                                            style: TextStyle(
                                              color: a.checkInMethod == 'face_id'
                                                  ? const Color(0xFF7C3AED)
                                                  : const Color(0xFF475569),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        if (a.distanceMeters != null) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '📍 ${a.distanceMeters}m',
                                              style: const TextStyle(color: Color(0xFF0284C7), fontSize: 11, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Flexible(
                                          child: Text(a.note ?? '-', style: TextStyle(color: subTextCol, fontSize: 12), overflow: TextOverflow.ellipsis),
                                        ),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    ElevatedButton.icon(
                                      icon: const Icon(Icons.edit_note_rounded, size: 16),
                                      label: Text(AppLanguage.tr('កែប្រែ', 'Edit')),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        elevation: 0,
                                      ),
                                      onPressed: () => _showEditAttendanceDialog(a),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      );
                    },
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
