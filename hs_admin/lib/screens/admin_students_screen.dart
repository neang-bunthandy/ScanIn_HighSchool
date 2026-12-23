// High School student account management, Excel/CSV batch import (with parent_phone), and grade promotion.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/class_service.dart';
import '../utils/web_export_helper.dart';
import '../widgets/admin_search_field.dart';
import '../widgets/editable_combo_field.dart';
import 'admin_scaffold.dart';

class AdminStudentsScreen extends StatefulWidget {
  const AdminStudentsScreen({super.key});

  @override
  State<AdminStudentsScreen> createState() => _AdminStudentsScreenState();
}

class _AdminStudentsScreenState extends State<AdminStudentsScreen> {
  final ScrollController _horizontalScrollCtrl = ScrollController();
  List<Map<String, dynamic>> _students = [];
  final TextEditingController _searchCtrl = TextEditingController();
  String? _searchQuery;
  int? _filterGradeLevel;
  String? _filterClassroom;
  String? _filterShift;
  String? _filterStatus;
  Timer? _searchDebounce;

  int _page = 1;
  final int _rowsPerPage = 30;
  int _totalPages = 1;
  int _total = 0;
  int _from = 0;
  int _to = 0;
  bool _pageLoading = false;
  bool _isLoading = true;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = AuthService.cachedUser;
    ClassService.fetchClassrooms().then((_) {
      if (mounted) setState(() {});
    });
    _initData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _horizontalScrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    final user = await AuthService.getCurrentUser();
    if (mounted) setState(() => _currentUser = user);
    await _loadStudents(page: 1);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadStudents({int? page}) async {
    final targetPage = page ?? _page;
    if (mounted) setState(() => _pageLoading = true);

    final res = await ClassService.getStudentsPaginated(
      page: targetPage,
      perPage: _rowsPerPage,
      search: _searchQuery,
      classroom: _filterClassroom,
      gradeLevel: _filterGradeLevel,
      shift: _filterShift,
      status: _filterStatus,
    );

    if (!mounted) return;
    if (res != null) {
      final list = List<Map<String, dynamic>>.from(res['data'] as List? ?? []);
      final meta = Map<String, dynamic>.from(res['meta'] as Map? ?? {});
      setState(() {
        _students = list;
        _page = (meta['current_page'] as num?)?.toInt() ?? targetPage;
        _totalPages = (meta['last_page'] as num?)?.toInt() ?? 1;
        _total = (meta['total'] as num?)?.toInt() ?? list.length;
        _from = (meta['from'] as num?)?.toInt() ?? 0;
        _to = (meta['to'] as num?)?.toInt() ?? 0;
        _pageLoading = false;
      });
    } else {
      setState(() => _pageLoading = false);
    }
  }

  Future<void> _openCreateStudentDialog() async {
    await _openStudentFormDialog();
  }

  Future<void> _openEditStudentDialog(Map<String, dynamic> stu) async {
    await _openStudentFormDialog(existing: stu);
  }

  Future<void> _openStudentFormDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: (existing?['name'] ?? '').toString());
    final latinNameCtrl = TextEditingController(text: (existing?['latin_name'] ?? '').toString());
    final emailCtrl = TextEditingController(text: (existing?['email'] ?? '').toString());
    final passwordCtrl = TextEditingController(text: isEdit ? '' : 'password123');
    final codeCtrl = TextEditingController(
      text: (existing?['student_code'] ?? 'HS10-${(_total + 1).toString().padLeft(3, '0')}').toString(),
    );
    final phoneCtrl = TextEditingController(text: (existing?['phone'] ?? '').toString());
    final parentPhoneCtrl = TextEditingController(text: (existing?['parent_phone'] ?? '').toString());
    final dobCtrl = TextEditingController(text: (existing?['date_of_birth'] ?? '').toString());

    final classroomCtrl = TextEditingController(
      text: (existing?['classroom'] ?? ClassService.presetClassrooms.first).toString(),
    );
    final classroomOptions = ClassService.buildClassroomOptions(
      _students.map((s) => (s['classroom'] ?? '').toString()),
    );

    int selectedGradeLevel = (existing?['grade_level'] as num?)?.toInt() ?? 10;
    if (!ClassService.allSupportedGrades.contains(selectedGradeLevel)) {
      selectedGradeLevel = 10;
    }
    String selectedShift = ClassService.normalizeShift(existing?['shift']?.toString()) ?? 'morning';
    String selectedGender = (existing?['gender'] ?? 'male').toString();
    String selectedTrack = (existing?['study_track'] ?? 'science').toString();
    String selectedStatus = (existing?['status'] ?? 'active').toString();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit
                ? AppLanguage.tr('កែសម្រួលព័ត៌មានសិស្ស', 'Edit Student')
                : AppLanguage.tr('បន្ថែមសិស្សថ្មី', 'Add New Student'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ឈ្មោះសិស្ស (ខ្មែរ) *', 'Khmer Name *'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: latinNameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ឈ្មោះឡាតាំង', 'Latin Name'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('អត្តលេខសិស្ស *', 'Student Code *'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('អ៊ីមែល *', 'Email *'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: passwordCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: isEdit
                                ? AppLanguage.tr('ពាក្យសម្ងាត់ថ្មី (ទុកទទេបើមិនដូរ)', 'New Password (Optional)')
                                : AppLanguage.tr('ពាក្យសម្ងាត់ *', 'Password *'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedGender,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ភេទ', 'Gender'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'male', child: Text('ប្រុស')),
                            DropdownMenuItem(value: 'female', child: Text('ស្រី')),
                          ],
                          onChanged: (v) {
                            if (v != null) setDlgState(() => selectedGender = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: selectedGradeLevel,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('កម្រិតថ្នាក់', 'Grade Level'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          items: ClassService.allSupportedGrades
                              .map((g) => DropdownMenuItem(value: g, child: Text(ClassService.gradeLevelLabel(g))))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDlgState(() => selectedGradeLevel = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: EditableComboField(
                          controller: classroomCtrl,
                          labelText: AppLanguage.tr('បន្ទប់រៀន', 'Classroom'),
                          hintText: '10A, 11B, 12A',
                          suggestions: classroomOptions,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedShift,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('វេនសិក្សា', 'Shift'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          items: ClassService.presetShifts
                              .map((s) => DropdownMenuItem(value: s, child: Text(ClassService.shiftLabel(s))))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDlgState(() => selectedShift = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedTrack,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ផ្នែកសិក្សា (ថ្នាក់ ១១-១២)', 'Study Track'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'science', child: Text('វិទ្យាសាស្ត្រ')),
                            DropdownMenuItem(value: 'social', child: Text('វិទ្យាសាស្ត្រសង្គម')),
                          ],
                          onChanged: (v) {
                            if (v != null) setDlgState(() => selectedTrack = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: parentPhoneCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('លេខទូរស័ព្ទអាណាព្យាបាល (Telegram)', 'Parent Phone (Telegram)'),
                            hintText: '012345678',
                            prefixIcon: const Icon(Icons.send_rounded, size: 18, color: AppColors.primary),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('លេខទូរស័ព្ទសិស្ស', 'Student Phone'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      decoration: InputDecoration(
                        labelText: AppLanguage.tr('ស្ថានភាពសិក្សា', 'Status'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      items: ClassService.presetStatuses
                          .map((st) => DropdownMenuItem(value: st, child: Text(ClassService.studentStatusLabel(st))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => selectedStatus = v);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    emailCtrl.text.trim().isEmpty ||
                    codeCtrl.text.trim().isEmpty ||
                    (!isEdit && passwordCtrl.text.isEmpty)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('សូមបំពេញឈ្មោះ អត្តលេខ អ៊ីមែល និងពាក្យសម្ងាត់ឱ្យបានត្រឹមត្រូវ'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                  return;
                }

                final Map<String, dynamic> res;
                if (isEdit) {
                  res = await ClassService.updateStudent(
                    id: (existing['id'] as num).toInt(),
                    name: nameCtrl.text.trim(),
                    latinName: latinNameCtrl.text.trim().isNotEmpty ? latinNameCtrl.text.trim() : null,
                    email: emailCtrl.text.trim(),
                    password: passwordCtrl.text.isNotEmpty ? passwordCtrl.text : null,
                    studentCode: codeCtrl.text.trim(),
                    gender: selectedGender,
                    dateOfBirth: dobCtrl.text.trim().isNotEmpty ? dobCtrl.text.trim() : null,
                    classroom: classroomCtrl.text.trim(),
                    gradeLevel: selectedGradeLevel,
                    studyTrack: selectedTrack,
                    shift: selectedShift,
                    status: selectedStatus,
                    phone: phoneCtrl.text.trim(),
                    parentPhone: parentPhoneCtrl.text.trim(),
                  );
                } else {
                  res = await ClassService.createStudent(
                    name: nameCtrl.text.trim(),
                    latinName: latinNameCtrl.text.trim().isNotEmpty ? latinNameCtrl.text.trim() : null,
                    email: emailCtrl.text.trim(),
                    password: passwordCtrl.text,
                    studentCode: codeCtrl.text.trim(),
                    gender: selectedGender,
                    dateOfBirth: dobCtrl.text.trim().isNotEmpty ? dobCtrl.text.trim() : null,
                    classroom: classroomCtrl.text.trim(),
                    gradeLevel: selectedGradeLevel,
                    studyTrack: selectedTrack,
                    shift: selectedShift,
                    phone: phoneCtrl.text.trim(),
                    parentPhone: parentPhoneCtrl.text.trim(),
                  );
                }

                if (!ctx.mounted) return;
                if (res['success'] == true) {
                  Navigator.pop(ctx, true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res['message']?.toString() ?? 'Operation failed'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              },
              child: Text(isEdit ? 'រក្សាទុក' : 'បង្កើតគណនី'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await _loadStudents(page: isEdit ? _page : 1);
    }
  }

  Excel _decodeExcelBytesSafely(Uint8List bytes) {
    try {
      return Excel.decodeBytes(bytes);
    } catch (_) {
      final sourceArchive = ZipDecoder().decodeBytes(bytes);
      final fixedArchive = Archive();

      for (final file in sourceArchive.files) {
        if (!file.isFile) continue;
        file.decompress();
        final lowerName = file.name.toLowerCase();
        if (lowerName.endsWith('.rels') && lowerName.startsWith('xl/_rels/')) {
          var relsXml = utf8.decode(file.content, allowMalformed: true);
          relsXml = relsXml
              .replaceAll('\\', '/')
              .replaceAll('Target="/xl/', 'Target="')
              .replaceAll('Target="./', 'Target="');
          final encoded = utf8.encode(relsXml);
          fixedArchive.addFile(ArchiveFile(file.name, encoded.length, encoded));
        } else {
          fixedArchive.addFile(ArchiveFile(file.name, file.content.length, file.content));
        }
      }

      final fixedBytes = ZipEncoder().encode(fixedArchive);
      if (fixedBytes == null) {
        return Excel.decodeBytes(bytes);
      }
      return Excel.decodeBytes(fixedBytes);
    }
  }

  Future<void> _openImportDialog() async {
    final batchClassroomCtrl = TextEditingController(text: '10A');
    int batchGradeLevel = 10;
    String batchShift = 'morning';
    String batchTrack = 'science';
    List<Map<String, dynamic>> parsedStudents = [];
    String selectedFileName = '';
    bool isImporting = false;
    String importProgressText = '';

    void processRows(List<List<String>> rows, void Function(void Function()) setDlgState) {
      if (rows.isEmpty) return;
      final firstLower = rows.first.map((e) => e.toLowerCase().trim()).toList();
      final hasHeader = firstLower.any((c) =>
          c.contains('name') || c.contains('code') || c.contains('email') || c.contains('ឈ្មោះ'));
      final startIdx = hasHeader ? 1 : 0;

      int colIndex(List<String> keys, int fallback) {
        if (!hasHeader) return fallback;
        for (int i = 0; i < firstLower.length; i++) {
          for (final k in keys) {
            if (firstLower[i].contains(k)) return i;
          }
        }
        return fallback;
      }

      final idxCode = colIndex(['student_code', 'code', 'អត្តលេខ'], 0);
      final idxName = colIndex(['name', 'ឈ្មោះ'], 1);
      final idxLatin = colIndex(['latin', 'english'], 2);
      final idxGender = colIndex(['gender', 'ភេទ'], 3);
      final idxEmail = colIndex(['email', 'អ៊ីមែល'], 4);
      final idxClassroom = colIndex(['classroom', 'room', 'បន្ទប់'], 5);
      final idxGrade = colIndex(['grade', 'ថ្នាក់'], 6);
      final idxParentPhone = colIndex(['parent_phone', 'parent', 'អាណាព្យាបាល'], 7);
      final idxTrack = colIndex(['track', 'study_track', 'ផ្នែក'], 8);

      String cellAt(List<String> r, int idx) => (idx >= 0 && idx < r.length) ? r[idx].trim() : '';

      final List<Map<String, dynamic>> items = [];
      for (int i = startIdx; i < rows.length; i++) {
        final r = rows[i];
        final name = cellAt(r, idxName);
        if (name.isEmpty) continue;

        final code = cellAt(r, idxCode).isNotEmpty ? cellAt(r, idxCode) : 'HS-$i';
        final emailRaw = cellAt(r, idxEmail);
        final email = emailRaw.isNotEmpty
            ? emailRaw
            : '${code.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}@hs.scanin.edu';
        final room = cellAt(r, idxClassroom).isNotEmpty
            ? ClassService.normalizeClassroom(cellAt(r, idxClassroom))
            : ClassService.normalizeClassroom(batchClassroomCtrl.text);
        final grade = int.tryParse(ClassService.toArabicDigits(cellAt(r, idxGrade))) ?? batchGradeLevel;
        final parentPhone = cellAt(r, idxParentPhone);
        final trackRaw = cellAt(r, idxTrack).toLowerCase();
        final track = trackRaw.contains('social') || trackRaw.contains('សង្គម')
            ? 'social'
            : (trackRaw.contains('science') || trackRaw.contains('វិទ្យា') ? 'science' : batchTrack);

        items.add({
          'student_code': code,
          'name': name,
          'latin_name': cellAt(r, idxLatin),
          'gender': cellAt(r, idxGender).toLowerCase().startsWith('f') || cellAt(r, idxGender).contains('ស្រី')
              ? 'female'
              : 'male',
          'email': email,
          'classroom': room,
          'grade_level': grade,
          'shift': batchShift,
          'study_track': track,
          if (parentPhone.isNotEmpty) 'parent_phone': parentPhone,
        });
      }
      setDlgState(() => parsedStudents = items);
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Import បញ្ជីសិស្សពី Excel / CSV', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 580,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'ជួរឈរ Excel/CSV: student_code, name, latin_name, gender, email, classroom, grade_level, parent_phone, study_track',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: batchGradeLevel,
                        decoration: InputDecoration(
                          labelText: 'ថ្នាក់រួម',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: ClassService.allSupportedGrades
                            .map((g) => DropdownMenuItem(value: g, child: Text(ClassService.gradeLevelLabel(g))))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDlgState(() => batchGradeLevel = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: batchClassroomCtrl,
                        decoration: InputDecoration(
                          labelText: 'បន្ទប់រួម',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: batchShift,
                        decoration: InputDecoration(
                          labelText: 'វេនរួម',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: ClassService.presetShifts
                            .map((s) => DropdownMenuItem(value: s, child: Text(ClassService.shiftLabel(s))))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDlgState(() => batchShift = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: isImporting
                      ? null
                      : () async {
                          final picked = await pickFileBytes(accept: '.xlsx,.xls,.csv,.txt');
                          if (picked == null) return;
                          final lower = picked.name.toLowerCase();
                          if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
                            final excel = _decodeExcelBytesSafely(picked.bytes);
                            if (excel.tables.isNotEmpty) {
                              final sheet = excel.tables[excel.tables.keys.first];
                              if (sheet != null) {
                                final rows = <List<String>>[];
                                for (final r in sheet.rows) {
                                  final strRow = r.map((c) => (c?.value?.toString() ?? '').trim()).toList();
                                  if (strRow.any((v) => v.isNotEmpty)) rows.add(strRow);
                                }
                                setDlgState(() => selectedFileName = picked.name);
                                processRows(rows, setDlgState);
                              }
                            }
                          } else {
                            final txt = utf8.decode(picked.bytes, allowMalformed: true).replaceFirst('\uFEFF', '');
                            final rows = const LineSplitter()
                                .convert(txt)
                                .map((l) => l.split(',').map((c) => c.trim()).toList())
                                .where((r) => r.any((v) => v.isNotEmpty))
                                .toList();
                            setDlgState(() => selectedFileName = picked.name);
                            processRows(rows, setDlgState);
                          }
                        },
                  icon: const Icon(Icons.upload_file_rounded),
                  label: Text(
                    selectedFileName.isEmpty
                        ? 'ជ្រើសរើស File Excel (.xlsx) ឬ CSV'
                        : 'បានជ្រើស៖ $selectedFileName (${parsedStudents.length} នាក់)',
                  ),
                ),
                if (importProgressText.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(importProgressText, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isImporting ? null : () => Navigator.pop(ctx),
              child: const Text('បិទ'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: (isImporting || parsedStudents.isEmpty)
                  ? null
                  : () async {
                      setDlgState(() => isImporting = true);
                      int totalCreated = 0;
                      int totalUpdated = 0;
                      const int chunkSize = 50;
                      for (int i = 0; i < parsedStudents.length; i += chunkSize) {
                        final end = (i + chunkSize < parsedStudents.length) ? i + chunkSize : parsedStudents.length;
                        final chunk = parsedStudents.sublist(i, end);
                        setDlgState(() {
                          importProgressText = 'កំពុងបញ្ចូល $end / ${parsedStudents.length} នាក់...';
                        });
                        final res = await ClassService.importStudents(chunk);
                        if (res['success'] == true) {
                          totalCreated += (res['created'] as num?)?.toInt() ?? 0;
                          totalUpdated += (res['updated'] as num?)?.toInt() ?? 0;
                        }
                      }
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Import ជោគជ័យ៖ បង្កើតថ្មី $totalCreated, អាប់ដេត $totalUpdated'),
                          backgroundColor: AppColors.primary,
                        ),
                      );
                      await _loadStudents(page: 1);
                    },
              child: Text('Import (${parsedStudents.length} នាក់)'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPromoteDialog() async {
    int fromGrade = 10;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('ដំឡើងថ្នាក់សិស្សប្រចាំឆ្នាំ', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ជ្រើសរើសកម្រិតថ្នាក់ដែលត្រូវដំឡើង (ថ្នាក់ទី ១២ នឹងប្តូរជា "បញ្ចប់ថ្នាក់ទី ១២")៖'),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: fromGrade,
                decoration: InputDecoration(
                  labelText: 'ពីកម្រិតថ្នាក់',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: ClassService.allSupportedGrades
                    .map((g) => DropdownMenuItem(value: g, child: Text(ClassService.gradeLevelLabel(g))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDlg(() => fromGrade = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('បោះបង់')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('យល់ព្រមដំឡើងថ្នាក់'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final res = await ClassService.promoteStudents(fromGradeLevel: fromGrade);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'បានដំឡើងថ្នាក់ជោគជ័យ'),
          backgroundColor: res['success'] == true ? AppColors.primary : AppColors.error,
        ),
      );
      if (res['success'] == true) {
        await _loadStudents(page: 1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = _currentUser?.isAdmin ?? true;

    return AdminScaffold(
      title: AppLanguage.tr('គ្រប់គ្រងគណនីសិស្ស', 'Students Management'),
      currentRoute: AppRoutes.students,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AdminSearchField(
                          width: 280,
                          controller: _searchCtrl,
                          hintText: AppLanguage.tr('ស្វែងរកឈ្មោះ, អត្តលេខ, លេខអាណាព្យាបាល...', 'Search student...'),
                          onChanged: (val) {
                            _searchQuery = val;
                            _searchDebounce?.cancel();
                            _searchDebounce = Timer(const Duration(milliseconds: 350), () {
                              _loadStudents(page: 1);
                            });
                          },
                          onClear: () {
                            _searchDebounce?.cancel();
                            setState(() {
                              _searchCtrl.clear();
                              _searchQuery = '';
                            });
                            _loadStudents(page: 1);
                          },
                        ),
                        SizedBox(
                          width: 150,
                          child: DropdownButtonFormField<int?>(
                            initialValue: _filterGradeLevel,
                            decoration: InputDecoration(
                              labelText: 'កម្រិតថ្នាក់',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                            items: [
                              const DropdownMenuItem<int?>(value: null, child: Text('គ្រប់ថ្នាក់')),
                              ...ClassService.allSupportedGrades.map(
                                (g) => DropdownMenuItem<int?>(value: g, child: Text(ClassService.gradeLevelLabel(g))),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() => _filterGradeLevel = v);
                              _loadStudents(page: 1);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: DropdownButtonFormField<String?>(
                            initialValue: _filterClassroom,
                            decoration: InputDecoration(
                              labelText: 'បន្ទប់រៀន',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text('គ្រប់បន្ទប់')),
                              ...ClassService.buildClassroomOptions().map(
                                (c) => DropdownMenuItem<String?>(value: c, child: Text(c)),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() => _filterClassroom = v);
                              _loadStudents(page: 1);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: DropdownButtonFormField<String?>(
                            initialValue: _filterShift,
                            decoration: InputDecoration(
                              labelText: 'វេនសិក្សា',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text('គ្រប់វេន')),
                              ...ClassService.presetShifts.map(
                                (s) => DropdownMenuItem<String?>(value: s, child: Text(ClassService.shiftLabel(s))),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() => _filterShift = v);
                              _loadStudents(page: 1);
                            },
                          ),
                        ),
                        if (canManage) ...[
                          ElevatedButton.icon(
                            onPressed: _openCreateStudentDialog,
                            icon: const Icon(Icons.person_add_rounded, size: 18, color: Colors.white),
                            label: const Text('បន្ថែមសិស្ស', style: TextStyle(color: Colors.white)),
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                          ),
                          OutlinedButton.icon(
                            onPressed: _openImportDialog,
                            icon: const Icon(Icons.file_upload_outlined, size: 18),
                            label: const Text('Import Excel'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _openPromoteDialog,
                            icon: const Icon(Icons.upgrade_rounded, size: 18),
                            label: const Text('ដំឡើងថ្នាក់'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_pageLoading) const LinearProgressIndicator(minHeight: 2),
                        LayoutBuilder(
                          builder: (context, tableConstraints) {
                            return ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context).copyWith(
                                dragDevices: {
                                  PointerDeviceKind.touch,
                                  PointerDeviceKind.mouse,
                                  PointerDeviceKind.trackpad,
                                },
                              ),
                              child: SingleChildScrollView(
                                controller: _horizontalScrollCtrl,
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minWidth: tableConstraints.maxWidth),
                                  child: DataTable(
                                    headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                                    columns: const [
                                      DataColumn(label: Text('អត្តលេខ')),
                                      DataColumn(label: Text('ឈ្មោះសិស្ស')),
                                      DataColumn(label: Text('ថ្នាក់ / បន្ទប់')),
                                      DataColumn(label: Text('វេនសិក្សា')),
                                      DataColumn(label: Text('លេខអាណាព្យាបាល')),
                                      DataColumn(label: Text('Telegram')),
                                      DataColumn(label: Text('ស្ថានភាព')),
                                      DataColumn(label: Text('សកម្មភាព')),
                                    ],
                                    rows: _students.map((stu) {
                                      final id = (stu['id'] as num).toInt();
                                      final name = (stu['name'] ?? '').toString();
                                      final code = (stu['student_code'] ?? '-').toString();
                                      final grade = (stu['grade_level'] as num?)?.toInt();
                                      final room = (stu['classroom'] ?? '-').toString();
                                      final shift = stu['shift']?.toString();
                                      final parentPhone = (stu['parent_phone'] ?? '-').toString();
                                      final tgLinked = stu['parent_telegram_linked'] == true ||
                                          (stu['parent_telegram_chat_id'] ?? '').toString().isNotEmpty;
                                      final status = (stu['status'] ?? 'active').toString();

                                      return DataRow(
                                        cells: [
                                          DataCell(Text(code, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary))),
                                          DataCell(Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
                                          DataCell(Text('${ClassService.gradeLevelLabel(grade)} · $room')),
                                          DataCell(Text(ClassService.shiftLabel(shift))),
                                          DataCell(Text(parentPhone)),
                                          DataCell(
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: tgLinked
                                                    ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                                                    : Colors.grey.shade200,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                tgLinked ? 'ភ្ជាប់រួច' : 'មិនទាន់ភ្ជាប់',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: tgLinked ? const Color(0xFF16A34A) : Colors.grey.shade700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          DataCell(Text(ClassService.studentStatusLabel(status))),
                                          DataCell(
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  tooltip: 'កែប្រែ',
                                                  icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blue),
                                                  onPressed: () => _openEditStudentDialog(stu),
                                                ),
                                                IconButton(
                                                  tooltip: 'កំណត់ឧបករណ៍ឡើងវិញ',
                                                  icon: const Icon(Icons.phonelink_erase_rounded, size: 18, color: Colors.orange),
                                                  onPressed: () async {
                                                    final res = await ClassService.resetStudentDevice(id);
                                                    if (!mounted) return;
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(content: Text(res['message']?.toString() ?? '')),
                                                    );
                                                  },
                                                ),
                                                IconButton(
                                                  tooltip: 'លុប',
                                                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                                                  onPressed: () async {
                                                    final res = await ClassService.deleteStudent(id);
                                                    if (!mounted) return;
                                                    if (res['success'] == true) {
                                                      await _loadStudents(page: _page);
                                                    }
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('បង្ហាញ $_from - $_to នៃ $_total នាក់'),
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: _page > 1 ? () => _loadStudents(page: _page - 1) : null,
                                    icon: const Icon(Icons.chevron_left_rounded),
                                  ),
                                  Text('$_page / $_totalPages'),
                                  IconButton(
                                    onPressed: _page < _totalPages ? () => _loadStudents(page: _page + 1) : null,
                                    icon: const Icon(Icons.chevron_right_rounded),
                                  ),
                                ],
                              ),
                            ],
                          ),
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
