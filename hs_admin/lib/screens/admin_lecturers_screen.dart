// Lecturers account management screen.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../widgets/admin_search_field.dart';
import '../widgets/editable_combo_field.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/class_service.dart';
import 'admin_scaffold.dart';

class AdminLecturersScreen extends StatefulWidget {
  const AdminLecturersScreen({super.key});

  @override
  State<AdminLecturersScreen> createState() => _AdminLecturersScreenState();
}

class _AdminLecturersScreenState extends State<AdminLecturersScreen> {
  final ScrollController _horizontalScrollCtrl = ScrollController();
  List<Map<String, dynamic>> _lecturers = [];
  final TextEditingController _searchCtrl = TextEditingController();
  String? _searchQuery;
  String? _filterClassroom;
  Timer? _searchDebounce;

  int? _currentPage;
  int? _perPage;
  int? _lastPage;
  int? _totalCount;
  int? _fromItem;
  int? _toItem;
  bool? _isPageLoading;

  int get _page => _currentPage ?? 1;
  int get _rowsPerPage => _perPage ?? 30;
  int get _totalPages => _lastPage ?? 1;
  int get _total => _totalCount ?? _lecturers.length;
  int get _from => _fromItem ?? 0;
  int get _to => _toItem ?? 0;
  bool get _pageLoading => _isPageLoading ?? false;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _horizontalScrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }
  UserModel? _currentUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _currentUser = AuthService.cachedUser;
    ClassService.fetchClassrooms().then((_) {
      if (mounted) setState(() {});
    });
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    final user = await AuthService.getCurrentUser();
    if (mounted) {
      setState(() => _currentUser = user);
    }
    await _loadLecturers(page: 1);
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadLecturers({int? page}) async {
    final targetPage = page ?? _page;
    if (mounted) {
      setState(() => _isPageLoading = true);
    }
    final res = await ClassService.getLecturersPaginated(
      page: targetPage,
      perPage: _rowsPerPage,
      search: _searchQuery,
    );
    if (!mounted) return;
    if (res != null) {
      final list = List<Map<String, dynamic>>.from(res['data'] as List? ?? []);
      final meta = Map<String, dynamic>.from(res['meta'] as Map? ?? {});
      setState(() {
        _lecturers = list;
        _currentPage = (meta['current_page'] as num?)?.toInt() ?? targetPage;
        _lastPage = (meta['last_page'] as num?)?.toInt() ?? 1;
        _totalCount = (meta['total'] as num?)?.toInt() ?? list.length;
        _fromItem = (meta['from'] as num?)?.toInt() ?? 0;
        _toItem = (meta['to'] as num?)?.toInt() ?? 0;
        _isPageLoading = false;
      });
    } else {
      setState(() => _isPageLoading = false);
    }
  }

  Future<void> _openCreateLecturerDialog() async {
    final nameCtrl = TextEditingController();
    final latinNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController(text: 'password123');
    final deptCtrl = TextEditingController(text: ClassService.presetClassrooms.first);
    final deptOptions = ClassService.buildClassroomOptions(
      _lecturers.map((l) => (l['classroom'] ?? '').toString()),
    );
    final staffIdCtrl = TextEditingController(text: 'LEC-0${_lecturers.length + 1}');
    final phoneCtrl = TextEditingController(text: '012 345 678');

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textCol = isDark ? Colors.white : AppColors.textPrimary;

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
                child: const Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Text(
                AppLanguage.tr('បង្កើតគណនីគ្រូបង្រៀនថ្មី', 'Create New Lecturer Account'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textCol),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppLanguage.tr(
                      'Admin ជាអ្នកបង្កើតគណនី និងកំណត់ពាក្យសម្ងាត់ដំបូងឱ្យគ្រូ៖',
                      'Admin sets up email and initial password for the lecturer:',
                    ),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ឈ្មោះជាអក្សរខ្មែរ *', 'Khmer Name *'),
                            hintText: 'បញ្ចូលឈ្មោះ',
                            prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: latinNameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ឈ្មោះជាអក្សរឡាតាំង', 'Latin Name'),
                            hintText: 'e.g. Chan Dara',
                            prefixIcon: const Icon(Icons.translate_rounded, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('អ៊ីមែល (Email)', 'Email Address'),
                            hintText: 'teacher@scanin.app',
                            prefixIcon: const Icon(Icons.email_outlined, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: passwordCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ពាក្យសម្ងាត់ (Password)', 'Initial Password'),
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  EditableComboField(
                    controller: deptCtrl,
                    labelText: AppLanguage.tr('បន្ទប់ទទួលបន្ទុក', 'Assigned Classroom'),
                    hintText: 'ឧ. 10A, 11B ឬវាយបញ្ចូលបន្ទប់ថ្មី',
                    prefixIcon: Icons.meeting_room_outlined,
                    suggestions: deptOptions,
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: staffIdCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('អត្តលេខគ្រូ', 'Staff ID'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('លេខទូរស័ព្ទ', 'Phone Number'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty || passwordCtrl.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppLanguage.tr(
                        'សូមបញ្ចូលឈ្មោះ អ៊ីមែល និងពាក្យសម្ងាត់ឱ្យបានត្រឹមត្រូវ!',
                        'Please fill in Name, Email and Password!',
                      )),
                      backgroundColor: AppColors.error,
                    ),
                  );
                  return;
                }

                final deptVal = deptCtrl.text.trim();

                final result = await ClassService.createLecturer(
                  name: nameCtrl.text.trim(),
                  latinName: latinNameCtrl.text.trim().isNotEmpty ? latinNameCtrl.text.trim() : null,
                  email: emailCtrl.text.trim(),
                  password: passwordCtrl.text,
                  classroom: deptVal.isNotEmpty ? deptVal : null,
                  staffId: staffIdCtrl.text.trim().isNotEmpty ? staffIdCtrl.text.trim() : null,
                  phone: phoneCtrl.text.trim().isNotEmpty ? phoneCtrl.text.trim() : null,
                );

                if (ctx.mounted) {
                  if (result['success'] == true) {
                    Navigator.pop(ctx, true);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(result['message'] as String),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                }
              },
              child: Text(AppLanguage.tr('បង្កើតគណនីគ្រូ', 'Create Account')),
            ),
          ],
        );
      },
    );

    if (created == true) {
      await _loadLecturers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLanguage.tr(
              'បានបង្កើតគណនីគ្រូបង្រៀនចូល Database ដោយជោគជ័យ!',
              'Lecturer account created in database successfully!',
            )),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _openEditLecturerDialog(Map<String, dynamic> lec) async {
    final id = lec['id'] as int;
    final nameCtrl = TextEditingController(text: lec['name'] ?? '');
    final latinNameCtrl = TextEditingController(text: lec['latin_name'] ?? '');
    final emailCtrl = TextEditingController(text: lec['email'] ?? '');
    final passwordCtrl = TextEditingController();
    final existingDept = (lec['classroom'] ?? '').toString().trim();
    final deptOptions = ClassService.buildClassroomOptions(
      _lecturers.map((l) => (l['classroom'] ?? '').toString()),
    );
    final deptCtrl = TextEditingController(
      text: existingDept.isNotEmpty ? existingDept : ClassService.presetClassrooms.first,
    );
    final staffIdCtrl = TextEditingController(text: lec['staff_id'] ?? '');
    final phoneCtrl = TextEditingController(text: lec['phone'] ?? '');

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textCol = isDark ? Colors.white : AppColors.textPrimary;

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
              Text(
                AppLanguage.tr('កែសម្រួលគណនីគ្រូបង្រៀន', 'Edit Lecturer Account'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textCol),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppLanguage.tr(
                      'កែសម្រួលព័ត៌មានគ្រូ (ទុកប្រអប់ Password ទទេ ប្រសិនបើមិនចង់ប្តូរ Password ថ្មី)៖',
                      'Edit lecturer info (Leave password empty to keep current password):',
                    ),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ឈ្មោះជាអក្សរខ្មែរ *', 'Khmer Name *'),
                            hintText: 'ឧ. លោកគ្រូ ចាន់ ដារ៉ា',
                            prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: latinNameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ឈ្មោះជាអក្សរឡាតាំង', 'Latin Name'),
                            hintText: 'e.g. Chan Dara',
                            prefixIcon: const Icon(Icons.translate_rounded, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('អ៊ីមែល (Email)', 'Email Address'),
                            prefixIcon: const Icon(Icons.email_outlined, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: passwordCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('ពាក្យសម្ងាត់ថ្មី (Password)', 'New Password (Optional)'),
                            hintText: AppLanguage.tr('(មិនប្តូរទុកទទេ)', '(Keep current)'),
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  EditableComboField(
                    controller: deptCtrl,
                    labelText: AppLanguage.tr('បន្ទប់ទទួលបន្ទុក', 'Assigned Classroom'),
                    hintText: 'ឧ. 10A, 11B ឬវាយបញ្ចូលបន្ទប់ថ្មី',
                    prefixIcon: Icons.meeting_room_outlined,
                    suggestions: deptOptions,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: staffIdCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('អត្តលេខគ្រូ', 'Staff ID'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          decoration: InputDecoration(
                            labelText: AppLanguage.tr('លេខទូរស័ព្ទ', 'Phone Number'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppLanguage.tr(
                        'សូមបញ្ចូលឈ្មោះ និងអ៊ីមែលឱ្យបានត្រឹមត្រូវ!',
                        'Please fill in Name and Email!',
                      )),
                      backgroundColor: AppColors.error,
                    ),
                  );
                  return;
                }

                final deptVal = deptCtrl.text.trim();

                final result = await ClassService.updateLecturer(
                  id: id,
                  name: nameCtrl.text.trim(),
                  latinName: latinNameCtrl.text.trim().isNotEmpty ? latinNameCtrl.text.trim() : null,
                  email: emailCtrl.text.trim(),
                  password: passwordCtrl.text.isNotEmpty ? passwordCtrl.text : null,
                  classroom: deptVal.isNotEmpty ? deptVal : null,
                  staffId: staffIdCtrl.text.trim().isNotEmpty ? staffIdCtrl.text.trim() : null,
                  phone: phoneCtrl.text.trim().isNotEmpty ? phoneCtrl.text.trim() : null,
                );

                if (ctx.mounted) {
                  if (result['success'] == true) {
                    Navigator.pop(ctx, true);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(result['message'] as String),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                }
              },
              child: Text(AppLanguage.tr('រក្សាទុកការកែប្រែ', 'Save Changes')),
            ),
          ],
        );
      },
    );

    if (updated == true) {
      await _loadLecturers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLanguage.tr(
              'បានកែប្រែគណនីគ្រូបង្រៀនបានជោគជ័យ!',
              'Lecturer account updated successfully!',
            )),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteLecturer(Map<String, dynamic> lec) async {
    final id = lec['id'] as int;
    final name = lec['name'] ?? 'Lecturer #$id';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 28),
              const SizedBox(width: 10),
              Text(
                AppLanguage.tr('បញ្ជាក់ការលុបគណនីគ្រូ', 'Confirm Delete Lecturer'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Text(
            AppLanguage.tr(
              'តើអ្នកពិតជាចង់លុបគណនីគ្រូ "$name" នេះចេញពីប្រព័ន្ធមែនទេ?',
              'Are you sure you want to delete lecturer "$name" from the system?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(AppLanguage.tr('លុបគណនី', 'Delete Account')),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      final result = await ClassService.deleteLecturer(id);
      if (result['success'] == true) {
        await _loadLecturers();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLanguage.tr('បានលុបគណនីគ្រូដោយជោគជ័យ!', 'Lecturer deleted successfully!')),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] as String? ?? 'មិនអាចលុបបានទេ'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final isAdmin = _currentUser?.isAdmin == true;

    if (!isAdmin && !_isLoading) {
      return AdminScaffold(
        title: AppLanguage.tr('គ្មានសិទ្ធិ', 'Access Denied'),
        currentRoute: AppRoutes.lecturers,
        body: Center(
          child: Text(
            AppLanguage.tr(
              'ទំព័រនេះសម្រាប់តែអ្នកគ្រប់គ្រង (Admin) ប៉ុណ្ណោះ។ គ្រូមិនមានសិទ្ធិចូលទំព័រនេះឡើយ។',
              'This page is for Admins only. Lecturers cannot access this page.',
            ),
            style: const TextStyle(color: AppColors.error, fontSize: 15),
          ),
        ),
      );
    }

    return AdminScaffold(
      title: AppLanguage.tr('គ្រប់គ្រងគ្រូបង្រៀន', 'Lecturers Management'),
      currentRoute: AppRoutes.lecturers,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadLecturers,
              child: ListView(
                padding: EdgeInsets.all(MediaQuery.of(context).size.width < 768 ? 16 : 32),
                children: [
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
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isNarrow = constraints.maxWidth < 700;
                              final actionButtons = [
                                ElevatedButton.icon(
                                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                                  label: Text(AppLanguage.tr('+ បង្កើតគណនីគ្រូថ្មី', 'Add Lecturer')),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: _openCreateLecturerDialog,
                                ),
                                IconButton(
                                  tooltip: 'Refresh',
                                  icon: const Icon(Icons.refresh_rounded),
                                  onPressed: _loadLecturers,
                                ),
                              ];

                              if (isNarrow) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppLanguage.tr('បញ្ជីសាស្រ្តាចារ្យ និងគ្រូបង្រៀនទាំងអស់', 'All Lecturers in University'),
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textCol),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      AppLanguage.tr(
                                        'Admin ជាអ្នកបង្កើតគណនី (Email/Password) ឱ្យគ្រូដើម្បីប្រើប្រាស់ប្រព័ន្ធ',
                                        'Admin creates lecturer accounts with email & password for system access',
                                      ),
                                      style: TextStyle(fontSize: 12, color: subTextCol),
                                    ),
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: actionButtons,
                                    ),
                                  ],
                                );
                              }

                              return Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppLanguage.tr('បញ្ជីសាស្រ្តាចារ្យ និងគ្រូបង្រៀនទាំងអស់', 'All Lecturers in University'),
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textCol),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          AppLanguage.tr(
                                            'Admin ជាអ្នកបង្កើតគណនី (Email/Password) ឱ្យគ្រូដើម្បីប្រើប្រាស់ប្រព័ន្ធ',
                                            'Admin creates lecturer accounts with email & password for system access',
                                          ),
                                          style: TextStyle(fontSize: 12, color: subTextCol),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: actionButtons,
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const Divider(height: 1),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AdminSearchField(
                                width: 300,
                                controller: _searchCtrl,
                                hintText: AppLanguage.tr('ស្វែងរកឈ្មោះគ្រូ, អត្តលេខ, អ៊ីមែល...', 'Search teacher, ID, email...'),
                                onChanged: (val) {
                                  _searchQuery = val;
                                  _searchDebounce?.cancel();
                                  _searchDebounce = Timer(const Duration(milliseconds: 350), () {
                                    _loadLecturers(page: 1);
                                  });
                                },
                                onClear: () {
                                  _searchDebounce?.cancel();
                                  setState(() {
                                    _searchCtrl.clear();
                                    _searchQuery = '';
                                  });
                                  _loadLecturers(page: 1);
                                },
                              ),
                              SizedBox(
                                width: 220,
                                child: DropdownButtonFormField<String?>(
                                  isExpanded: true,
                                  initialValue: _filterClassroom,
                                  decoration: InputDecoration(
                                    labelText: AppLanguage.tr('បន្ទប់ទទួលបន្ទុក', 'Classroom'),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  ),
                                  items: [
                                    DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text(AppLanguage.tr('គ្រប់បន្ទប់', 'All Classrooms')),
                                    ),
                                    ...ClassService.buildClassroomOptions().map(
                                      (d) => DropdownMenuItem<String?>(value: d, child: Text(d, overflow: TextOverflow.ellipsis)),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    setState(() => _filterClassroom = val);
                                    _loadLecturers(page: 1);
                                  },
                                ),
                              ),
                              if (_filterClassroom != null || (_searchQuery != null && _searchQuery!.trim().isNotEmpty))
                                TextButton.icon(
                                  icon: const Icon(Icons.clear_rounded, size: 16),
                                  label: Text(AppLanguage.tr('សម្អាត', 'Clear')),
                                  onPressed: () {
                                    _searchDebounce?.cancel();
                                    setState(() {
                                      _searchCtrl.clear();
                                      _searchQuery = '';
                                      _filterClassroom = null;
                                    });
                                    _loadLecturers(page: 1);
                                  },
                                ),
                              if (_pageLoading)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),

                        if (_lecturers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(40),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.people_outline_rounded, size: 48, color: subTextCol),
                                  const SizedBox(height: 12),
                                  Text(
                                    AppLanguage.tr('មិនទាន់មានគណនីគ្រូបង្រៀននៅឡើយទេ', 'No lecturers found'),
                                    style: TextStyle(color: subTextCol, fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, tableConstraints) {
                              return ScrollConfiguration(
                                behavior: ScrollConfiguration.of(context).copyWith(
                                  dragDevices: {
                                    PointerDeviceKind.touch,
                                    PointerDeviceKind.mouse,
                                    PointerDeviceKind.trackpad,
                                    PointerDeviceKind.stylus,
                                  },
                                ),
                                child: Scrollbar(
                                  controller: _horizontalScrollCtrl,
                                  thumbVisibility: true,
                                  trackVisibility: true,
                                  child: SingleChildScrollView(
                                    controller: _horizontalScrollCtrl,
                                    scrollDirection: Axis.horizontal,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(minWidth: tableConstraints.maxWidth),
                                      child: DataTable(
                                        columnSpacing: 18,
                                        horizontalMargin: 12,
                                    headingRowColor: WidgetStateProperty.all(
                                      isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                                    ),
                                    columns: [
                                      DataColumn(label: Text(AppLanguage.tr('ID', 'ID'))),
                                      DataColumn(label: Text(AppLanguage.tr('អត្តលេខ', 'Staff ID'))),
                                      DataColumn(label: Text(AppLanguage.tr('ឈ្មោះគ្រូបង្រៀន', 'Lecturer Name'))),
                                      DataColumn(label: Text(AppLanguage.tr('អ៊ីមែល', 'Email'))),
                                      DataColumn(label: Text(AppLanguage.tr('បន្ទប់ទទួលបន្ទុក', 'Classroom'))),
                                      DataColumn(label: Text(AppLanguage.tr('លេខទូរស័ព្ទ', 'Phone'))),
                                      DataColumn(label: Text(AppLanguage.tr('មុខវិជ្ជាបង្រៀន', 'Subjects'))),
                                      DataColumn(label: Text(AppLanguage.tr('សកម្មភាព', 'Actions'))),
                                    ],
                                    rows: _lecturers.map((lec) {
                                      final id = lec['id'];
                                      final staffId = lec['staff_id'] ?? '-';
                                      final name = (lec['name'] ?? 'Teacher #$id').toString();
                                      final latinName = (lec['latin_name'] ?? '').toString();
                                      final email = lec['email'] ?? '-';
                                      final dept = lec['classroom'] ?? '-';
                                      final phone = lec['phone'] ?? '-';
                                      final classCount = lec['classes_count'] ?? 0;

                                      return DataRow(
                                        cells: [
                                          DataCell(Text('#$id')),
                                          DataCell(
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary.withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                staffId.toString(),
                                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                CircleAvatar(
                                                  radius: 14,
                                                  backgroundColor: AppColors.primary,
                                                  child: Text(
                                                    name.isNotEmpty ? name[0].toUpperCase() : 'L',
                                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(name, style: TextStyle(fontWeight: FontWeight.w600, color: textCol)),
                                                    if (latinName.isNotEmpty)
                                                      Text(latinName, style: TextStyle(fontSize: 11, color: subTextCol)),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          DataCell(Text(email)),
                                          DataCell(Text(dept)),
                                          DataCell(Text(phone)),
                                          DataCell(
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '$classCount ${AppLanguage.tr('ថ្នាក់', 'classes')}',
                                                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 12),
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  tooltip: AppLanguage.tr('កែសម្រួលគណនីគ្រូ', 'Edit Lecturer'),
                                                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                                  onPressed: () => _openEditLecturerDialog(lec),
                                                ),
                                                IconButton(
                                                  tooltip: AppLanguage.tr('លុបគណនីគ្រូ', 'Delete Lecturer'),
                                                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                                                  onPressed: () => _confirmDeleteLecturer(lec),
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
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppLanguage.tr('បង្ហាញក្នុង ១ ទំព័រ៖', 'Rows per page:'),
                                  style: TextStyle(fontSize: 13, color: subTextCol),
                                ),
                                const SizedBox(width: 8),
                                DropdownButton<int>(
                                  value: _rowsPerPage,
                                  underline: const SizedBox.shrink(),
                                  borderRadius: BorderRadius.circular(10),
                                  items: const [10, 30, 50, 100]
                                      .map((n) => DropdownMenuItem<int>(value: n, child: Text('$n')))
                                      .toList(),
                                  onChanged: _pageLoading
                                      ? null
                                      : (val) {
                                          if (val != null && val != _rowsPerPage) {
                                            setState(() => _perPage = val);
                                            _loadLecturers(page: 1);
                                          }
                                        },
                                ),
                              ],
                            ),
                            Text(
                              _total == 0
                                  ? '0–0 ${AppLanguage.tr('នៃ', 'of')} 0'
                                  : '$_from–$_to ${AppLanguage.tr('នៃ', 'of')} $_total',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: textCol),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: AppLanguage.tr('ទំព័រដំបូង', 'First page'),
                                  icon: const Icon(Icons.first_page_rounded),
                                  onPressed: (_page > 1 && !_pageLoading) ? () => _loadLecturers(page: 1) : null,
                                ),
                                IconButton(
                                  tooltip: AppLanguage.tr('ទំព័រមុន', 'Previous page'),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                  onPressed: (_page > 1 && !_pageLoading) ? () => _loadLecturers(page: _page - 1) : null,
                                ),
                                IconButton(
                                  tooltip: AppLanguage.tr('ទំព័របន្ទាប់', 'Next page'),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  onPressed: (_page < _totalPages && !_pageLoading) ? () => _loadLecturers(page: _page + 1) : null,
                                ),
                                IconButton(
                                  tooltip: AppLanguage.tr('ទំព័រចុងក្រោយ', 'Last page'),
                                  icon: const Icon(Icons.last_page_rounded),
                                  onPressed: (_page < _totalPages && !_pageLoading) ? () => _loadLecturers(page: _totalPages) : null,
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
