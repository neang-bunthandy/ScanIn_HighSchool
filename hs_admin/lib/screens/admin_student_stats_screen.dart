// High School student statistics and Monthly Class Attendance Ledger (Excel / PDF A4 Landscape).
import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../services/attendance_service.dart';
import '../services/class_service.dart';
import '../utils/web_export_helper.dart';
import 'admin_scaffold.dart';

class AdminStudentStatsScreen extends StatefulWidget {
  const AdminStudentStatsScreen({super.key});

  @override
  State<AdminStudentStatsScreen> createState() => _AdminStudentStatsScreenState();
}

class _AdminStudentStatsScreenState extends State<AdminStudentStatsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Stats state
  bool _isLoadingStats = true;
  Map<String, dynamic>? _statsData;
  int? _statsGradeFilter;
  String? _statsClassroomFilter;
  String? _statsShiftFilter;

  // Monthly Ledger state
  bool _isLoadingMonthly = false;
  String _selectedClassroom = '10A';
  int _selectedGradeLevel = 10;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, dynamic>? _monthlyData;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    ClassService.fetchClassrooms().then((_) {
      if (mounted) setState(() {});
    });
    _loadStats();
    _loadMonthlyReport();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoadingStats = true);
    final res = await ClassService.getAdminStudentStats(
      gradeLevel: _statsGradeFilter,
      classroom: _statsClassroomFilter,
      shift: _statsShiftFilter,
    );
    if (!mounted) return;
    setState(() {
      _statsData = res;
      _isLoadingStats = false;
    });
  }

  String get _monthParam {
    final y = _selectedMonth.year.toString().padLeft(4, '0');
    final m = _selectedMonth.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  Future<void> _loadMonthlyReport() async {
    setState(() => _isLoadingMonthly = true);
    final res = await AttendanceService.getMonthlyReport(
      classroom: _selectedClassroom,
      gradeLevel: _selectedGradeLevel,
      month: _monthParam,
    );
    if (!mounted) return;
    setState(() {
      _monthlyData = res;
      _isLoadingMonthly = false;
    });
  }

  void _exportMonthlyExcel() {
    final data = _monthlyData;
    if (data == null) return;
    final students = List<Map<String, dynamic>>.from(data['students'] as List? ?? []);
    if (students.isEmpty) return;

    final int daysInMonth = (data['days_in_month'] as num?)?.toInt() ?? 31;
    final workbook = xl.Excel.createExcel();
    final sheet = workbook['Monthly_Ledger'];
    if (workbook.sheets.containsKey('Sheet1')) {
      workbook.delete('Sheet1');
    }

    final header = <xl.CellValue>[
      xl.TextCellValue('ល.រ'),
      xl.TextCellValue('អត្តលេខ'),
      xl.TextCellValue('ឈ្មោះសិស្ស'),
      for (int d = 1; d <= daysInMonth; d++) xl.TextCellValue('$d'),
      xl.TextCellValue('មក'),
      xl.TextCellValue('យឺត'),
      xl.TextCellValue('អវត្តមាន'),
      xl.TextCellValue('ច្បាប់'),
    ];
    sheet.appendRow(header);

    for (int i = 0; i < students.length; i++) {
      final s = students[i];
      final days = Map<String, dynamic>.from(s['days'] as Map? ?? {});
      final summary = Map<String, dynamic>.from(s['summary'] as Map? ?? {});
      final row = <xl.CellValue>[
        xl.IntCellValue(i + 1),
        xl.TextCellValue((s['student_code'] ?? '').toString()),
        xl.TextCellValue((s['name'] ?? '').toString()),
        for (int d = 1; d <= daysInMonth; d++)
          xl.TextCellValue((days['$d'] ?? '').toString()),
        xl.IntCellValue((summary['present'] as num?)?.toInt() ?? 0),
        xl.IntCellValue((summary['late'] as num?)?.toInt() ?? 0),
        xl.IntCellValue((summary['absent'] as num?)?.toInt() ?? 0),
        xl.IntCellValue((summary['excused'] as num?)?.toInt() ?? 0),
      ];
      sheet.appendRow(row);
    }

    final encoded = workbook.encode();
    if (encoded == null) return;
    downloadBytesFile(
      bytes: Uint8List.fromList(encoded),
      filename: 'monthly_ledger_${_selectedClassroom}_$_monthParam.xlsx',
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  void _printMonthlyPdf() {
    final data = _monthlyData;
    if (data == null) return;
    final students = List<Map<String, dynamic>>.from(data['students'] as List? ?? []);
    final int daysInMonth = (data['days_in_month'] as num?)?.toInt() ?? 31;

    final dayHeaders = List.generate(daysInMonth, (i) => '<th>${i + 1}</th>').join();
    final rowsHtml = students.asMap().entries.map((entry) {
      final idx = entry.key + 1;
      final s = entry.value;
      final days = Map<String, dynamic>.from(s['days'] as Map? ?? {});
      final summary = Map<String, dynamic>.from(s['summary'] as Map? ?? {});
      final dayCells = List.generate(daysInMonth, (i) {
        final code = (days['${i + 1}'] ?? '').toString();
        String cls = '';
        if (code == 'P') cls = 'p';
        if (code == 'L') cls = 'l';
        if (code == 'A') cls = 'a';
        if (code == 'E') cls = 'e';
        return '<td class="$cls">$code</td>';
      }).join();
      return '''
        <tr>
          <td>$idx</td>
          <td>${s['student_code'] ?? ''}</td>
          <td style="text-align:left;white-space:nowrap;">${s['name'] ?? ''}</td>
          $dayCells
          <td><strong>${summary['present'] ?? 0}</strong></td>
          <td>${summary['late'] ?? 0}</td>
          <td style="color:#dc2626;font-weight:bold;">${summary['absent'] ?? 0}</td>
          <td>${summary['excused'] ?? 0}</td>
        </tr>
      ''';
    }).join('\n');

    final html = '''
<!DOCTYPE html>
<html lang="km">
<head>
  <meta charset="UTF-8">
  <title>តារាងវត្តមានប្រចាំខែ $_selectedClassroom ($_monthParam)</title>
  <style>
    @page { size: A4 landscape; margin: 10mm; }
    body { font-family: "Khmer OS Siemreap", "Noto Sans Khmer", Arial, sans-serif; font-size: 10px; color: #0f172a; }
    h2 { text-align: center; margin: 0 0 4px; font-size: 15px; }
    p.sub { text-align: center; margin: 0 0 10px; color: #475569; font-size: 11px; }
    table { width: 100%; border-collapse: collapse; }
    th, td { border: 1px solid #cbd5e1; padding: 3px 2px; text-align: center; }
    th { background: #f1f5f9; font-weight: bold; }
    td.p { color: #15803d; font-weight: bold; }
    td.l { color: #d97706; font-weight: bold; }
    td.a { color: #dc2626; font-weight: bold; background: #fef2f2; }
    td.e { color: #2563eb; font-weight: bold; }
    .legend { margin-top: 8px; font-size: 10px; color: #475569; }
  </style>
</head>
<body>
  <h2>តារាងវត្តមានប្រចាំខែ — ថ្នាក់ទី $_selectedGradeLevel បន្ទប់ $_selectedClassroom</h2>
  <p class="sub">ប្រចាំខែ៖ $_monthParam | ចំនួនសិស្សសរុប៖ ${students.length} នាក់</p>
  <table>
    <thead>
      <tr>
        <th>ល.រ</th>
        <th>អត្តលេខ</th>
        <th>ឈ្មោះសិស្ស</th>
        $dayHeaders
        <th>មក</th>
        <th>យឺត</th>
        <th>អវត្តមាន</th>
        <th>ច្បាប់</th>
      </tr>
    </thead>
    <tbody>
      $rowsHtml
    </tbody>
  </table>
  <p class="legend">សម្គាល់៖ P = មករៀន, L = មកយឺត, A = អវត្តមាន, E = មានច្បាប់</p>
  <script>window.onload = function() { window.print(); };</script>
</body>
</html>
''';
    printHtmlReport(html);
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: AppLanguage.tr('ស្ថិតិសិស្ស & របាយការណ៍ប្រចាំខែ', 'Student Stats & Monthly Ledger'),
      currentRoute: AppRoutes.studentStats,
      body: Column(
        children: [
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              tabs: [
                Tab(
                  icon: const Icon(Icons.bar_chart_rounded, size: 18),
                  text: AppLanguage.tr('ស្ថិតិសិស្សតាមថ្នាក់', 'Grade & Classroom Stats'),
                ),
                Tab(
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  text: AppLanguage.tr('តារាងវត្តមានប្រចាំខែ', 'Monthly Class Ledger'),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildStatsTab(),
                _buildMonthlyLedgerTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsTab() {
    final summary = Map<String, dynamic>.from(_statsData?['summary'] as Map? ?? {});
    final byGrade = List<Map<String, dynamic>>.from(_statsData?['by_grade'] as List? ?? []);
    final byClassroom = List<Map<String, dynamic>>.from(_statsData?['by_classroom'] as List? ?? []);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<int?>(
                  initialValue: _statsGradeFilter,
                  decoration: InputDecoration(
                    labelText: AppLanguage.tr('កម្រិតថ្នាក់', 'Grade Level'),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    DropdownMenuItem<int?>(value: null, child: Text(AppLanguage.tr('គ្រប់ថ្នាក់', 'All Grades'))),
                    ...ClassService.allSupportedGrades.map(
                      (g) => DropdownMenuItem<int?>(value: g, child: Text(ClassService.gradeLevelLabel(g))),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _statsGradeFilter = v);
                    _loadStats();
                  },
                ),
              ),
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String?>(
                  initialValue: _statsClassroomFilter,
                  decoration: InputDecoration(
                    labelText: AppLanguage.tr('បន្ទប់រៀន', 'Classroom'),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(AppLanguage.tr('គ្រប់បន្ទប់', 'All Classrooms'))),
                    ...ClassService.buildClassroomOptions().map(
                      (c) => DropdownMenuItem<String?>(value: c, child: Text(c)),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _statsClassroomFilter = v);
                    _loadStats();
                  },
                ),
              ),
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String?>(
                  initialValue: _statsShiftFilter,
                  decoration: InputDecoration(
                    labelText: AppLanguage.tr('វេនសិក្សា', 'Shift'),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(AppLanguage.tr('គ្រប់វេន', 'All Shifts'))),
                    ...ClassService.presetShifts.map(
                      (s) => DropdownMenuItem<String?>(value: s, child: Text(ClassService.shiftLabel(s))),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _statsShiftFilter = v);
                    _loadStats();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (_isLoadingStats)
            const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()))
          else ...[
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _statCard('សិស្សសរុប', '${summary['total'] ?? 0}', Icons.groups_rounded, AppColors.primary),
                _statCard('កំពុងរៀន', '${summary['active'] ?? 0}', Icons.check_circle_rounded, const Color(0xFF16A34A)),
                _statCard('បញ្ចប់ថ្នាក់ទី ១២', '${summary['graduated'] ?? 0}', Icons.school_rounded, const Color(0xFF2563EB)),
                _statCard('ឈប់រៀន / ផ្អាក', '${summary['inactive'] ?? 0}', Icons.pause_circle_rounded, const Color(0xFFD97706)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _breakdownCard(
                    'សង្ខេបតាមកម្រិតថ្នាក់',
                    byGrade
                        .map((e) => MapEntry(
                              ClassService.gradeLevelLabel((e['grade_level'] as num?)?.toInt()),
                              '${e['total'] ?? 0} នាក់',
                            ))
                        .toList(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _breakdownCard(
                    'សង្ខេបតាមបន្ទប់រៀន',
                    byClassroom
                        .map((e) => MapEntry(
                              'បន្ទប់ ${e['classroom'] ?? '-'}',
                              '${e['total'] ?? 0} នាក់',
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Container(
      width: 210,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _breakdownCard(String title, List<MapEntry<String, String>> rows) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const Divider(height: 20),
          if (rows.isEmpty)
            const Text('មិនទាន់មានទិន្នន័យ', style: TextStyle(color: AppColors.textSecondary))
          else
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(r.key, style: const TextStyle(fontWeight: FontWeight.w500)),
                    Text(r.value, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMonthlyLedgerTab() {
    final students = List<Map<String, dynamic>>.from(_monthlyData?['students'] as List? ?? []);
    final int daysInMonth = (_monthlyData?['days_in_month'] as num?)?.toInt() ?? 31;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<int>(
                    initialValue: _selectedGradeLevel,
                    decoration: InputDecoration(
                      labelText: AppLanguage.tr('កម្រិតថ្នាក់', 'Grade'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: ClassService.allSupportedGrades
                        .map((g) => DropdownMenuItem(value: g, child: Text(ClassService.gradeLevelLabel(g))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedGradeLevel = v);
                        _loadMonthlyReport();
                      }
                    },
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedClassroom,
                    decoration: InputDecoration(
                      labelText: AppLanguage.tr('បន្ទប់រៀន', 'Classroom'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: ClassService.buildClassroomOptions([_selectedClassroom])
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedClassroom = v);
                        _loadMonthlyReport();
                      }
                    },
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
                    });
                    _loadMonthlyReport();
                  },
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: Text(_monthParam),
                ),
                IconButton(
                  tooltip: 'ខែបន្ទាប់',
                  onPressed: () {
                    setState(() {
                      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
                    });
                    _loadMonthlyReport();
                  },
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoadingMonthly ? null : _loadMonthlyReport,
                  icon: const Icon(Icons.refresh_rounded, size: 18, color: Colors.white),
                  label: const Text('ផ្ទុកឡើងវិញ', style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                ),
                OutlinedButton.icon(
                  onPressed: students.isEmpty ? null : _exportMonthlyExcel,
                  icon: const Icon(Icons.table_view_rounded, size: 18),
                  label: const Text('Export Excel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF16A34A),
                    side: const BorderSide(color: Color(0xFF16A34A)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: students.isEmpty ? null : _printMonthlyPdf,
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                  label: const Text('Print PDF'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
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
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: _isLoadingMonthly
                ? const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()))
                : students.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: Text('មិនទាន់មានទិន្នន័យសិស្សសម្រាប់បន្ទប់នេះទេ'),
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 12,
                          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                          columns: [
                            const DataColumn(label: Text('អត្តលេខ')),
                            const DataColumn(label: Text('ឈ្មោះសិស្ស')),
                            for (int d = 1; d <= daysInMonth; d++) DataColumn(label: Text('$d')),
                            const DataColumn(label: Text('មក')),
                            const DataColumn(label: Text('យឺត')),
                            const DataColumn(label: Text('អវត្តមាន')),
                            const DataColumn(label: Text('ច្បាប់')),
                          ],
                          rows: students.map((s) {
                            final days = Map<String, dynamic>.from(s['days'] as Map? ?? {});
                            final summary = Map<String, dynamic>.from(s['summary'] as Map? ?? {});
                            return DataRow(
                              cells: [
                                DataCell(Text((s['student_code'] ?? '').toString())),
                                DataCell(Text((s['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600))),
                                for (int d = 1; d <= daysInMonth; d++)
                                  DataCell(Text((days['$d'] ?? '-').toString())),
                                DataCell(Text('${summary['present'] ?? 0}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold))),
                                DataCell(Text('${summary['late'] ?? 0}', style: const TextStyle(color: Color(0xFFD97706)))),
                                DataCell(Text('${summary['absent'] ?? 0}', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold))),
                                DataCell(Text('${summary['excused'] ?? 0}', style: const TextStyle(color: Color(0xFF2563EB)))),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
