// Parent Web Portal dashboard showing children's hourly attendance, monthly summary, and leave submission.
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../../services/class_service.dart';
import '../../services/parent_portal_service.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _children = [];
  String _parentPhone = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final phone = await ParentPortalService.getPhone() ?? '';
    final res = await ParentPortalService.getChildren();
    if (!mounted) return;
    if (res == null) {
      Navigator.pushReplacementNamed(context, AppRoutes.parentLogin);
      return;
    }
    setState(() {
      _parentPhone = phone;
      final rawList = res['data'] ?? res['children'] ?? [];
      _children = List<Map<String, dynamic>>.from(rawList as List);
      _isLoading = false;
    });
  }

  Future<void> _openSubmitLeaveDialog(Map<String, dynamic> child) async {
    final studentId = (child['id'] as num).toInt();
    final classes = List<Map<String, dynamic>>.from(
      (child['today_schedule'] ?? child['classes'] ?? []) as List,
    );
    if (classes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('មិនទាន់មានមុខវិជ្ជាសម្រាប់ស្នើសុំច្បាប់ទេ'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    int selectedClassId = ((classes.first['class_id'] ?? classes.first['id']) as num).toInt();
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final reasonCtrl = TextEditingController();
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('ដាក់ពាក្យសុំច្បាប់ជំនួស ${child['name'] ?? ''}'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedClassId,
                  decoration: InputDecoration(
                    labelText: 'មុខវិជ្ជា',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: classes
                      .map((c) => DropdownMenuItem<int>(
                            value: ((c['class_id'] ?? c['id']) as num).toInt(),
                            child: Text('${c['subject_name'] ?? ''} (${c['time'] ?? ''})'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedClassId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dateCtrl,
                  decoration: InputDecoration(
                    labelText: 'កាលបរិច្ឆេទឈប់ (YYYY-MM-DD)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'មូលហេតុសុំច្បាប់',
                    hintText: 'ឧ. ឈឺគ្រុនក្ដៅ ឬមានធុរៈគ្រួសារ',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('បោះបង់'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: isSaving
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().isEmpty) return;
                      setDlg(() => isSaving = true);
                      final res = await ParentPortalService.submitLeave(
                        studentId: studentId,
                        classId: selectedClassId,
                        leaveDate: dateCtrl.text.trim(),
                        reason: reasonCtrl.text.trim(),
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
                    },
              child: const Text('ផ្ញើសំណើសុំច្បាប់'),
            ),
          ],
        ),
      ),
    );
    dateCtrl.dispose();
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ផ្ទាំងអាណាព្យាបាល', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if (_parentPhone.isNotEmpty)
              Text('លេខទូរស័ព្ទ: $_parentPhone', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ផ្ទុកឡើងវិញ',
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          TextButton.icon(
            onPressed: () async {
              await ParentPortalService.logout();
              if (!context.mounted) return;
              Navigator.pushReplacementNamed(context, AppRoutes.parentLogin);
            },
            icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 18),
            label: const Text('ចាកចេញ', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _children.isEmpty
              ? const Center(child: Text('មិនទាន់មានទិន្នន័យសិស្សភ្ជាប់នឹងលេខនេះទេ'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _children.length,
                  itemBuilder: (_, idx) {
                    final child = _children[idx];
                    final summary = Map<String, dynamic>.from(child['monthly_summary'] as Map? ?? {});
                    final todaySchedule = List<Map<String, dynamic>>.from(child['today_schedule'] as List? ?? []);
                    final logs = List<Map<String, dynamic>>.from(child['recent_attendances'] as List? ?? []);
                    final grade = (child['grade_level'] as num?)?.toInt();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (child['name'] ?? '').toString(),
                                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${ClassService.gradeLevelLabel(grade)} · បន្ទប់ ${child['classroom'] ?? '-'} · ${ClassService.shiftLabel(child['shift']?.toString())}',
                                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () => _openSubmitLeaveDialog(child),
                                icon: const Icon(Icons.event_note_rounded, size: 16, color: Colors.white),
                                label: const Text('សុំច្បាប់ជំនួសកូន', style: TextStyle(color: Colors.white)),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _pill('មករៀន: ${summary['present'] ?? 0}', const Color(0xFF16A34A)),
                              _pill('មកយឺត: ${summary['late'] ?? 0}', const Color(0xFFD97706)),
                              _pill('អវត្តមាន: ${summary['absent'] ?? 0}', const Color(0xFFDC2626)),
                              _pill('មានច្បាប់: ${summary['excused'] ?? 0}', const Color(0xFF2563EB)),
                            ],
                          ),
                          const Divider(height: 24),
                          const Text(
                            'កាលវិភាគថ្ងៃនេះ៖',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 6),
                          if (todaySchedule.isEmpty)
                            const Text('មិនមានមុខវិជ្ជាថ្ងៃនេះទេ', style: TextStyle(color: AppColors.textSecondary))
                          else
                            ...todaySchedule.map((item) {
                              final st = (item['status'] ?? 'pending').toString();
                              String stText = 'មិនទាន់ស្កេន';
                              Color stCol = AppColors.textSecondary;
                              if (st == 'present') {
                                stText = 'មករៀន';
                                stCol = const Color(0xFF16A34A);
                              } else if (st == 'late') {
                                stText = 'មកយឺត';
                                stCol = const Color(0xFFD97706);
                              } else if (st == 'absent') {
                                stText = 'អវត្តមាន';
                                stCol = const Color(0xFFDC2626);
                              } else if (st == 'excused') {
                                stText = 'មានច្បាប់';
                                stCol = const Color(0xFF2563EB);
                              }
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${item['subject_name'] ?? ''} (${item['time'] ?? ''})'),
                                subtitle: Text('បន្ទប់ ${item['room'] ?? '-'}'),
                                trailing: Text(stText, style: TextStyle(color: stCol, fontWeight: FontWeight.bold)),
                              );
                            }),
                          const Divider(height: 24),
                          const Text(
                            'កំណត់ត្រាវត្តមានតាមម៉ោងសិក្សាថ្មីៗ៖',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          if (logs.isEmpty)
                            const Text('មិនទាន់មានកំណត់ត្រាវត្តមានថ្មីៗទេ', style: TextStyle(color: AppColors.textSecondary))
                          else
                            ...logs.take(10).map((log) {
                              final st = (log['status'] ?? '').toString();
                              String stText = 'មករៀន';
                              Color stCol = const Color(0xFF16A34A);
                              if (st == 'late') {
                                stText = 'មកយឺត';
                                stCol = const Color(0xFFD97706);
                              } else if (st == 'absent') {
                                stText = 'អវត្តមាន';
                                stCol = const Color(0xFFDC2626);
                              } else if (st == 'excused') {
                                stText = 'មានច្បាប់';
                                stCol = const Color(0xFF2563EB);
                              }
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${log['subject_name'] ?? ''} (${log['time'] ?? ''})'),
                                subtitle: Text('ថ្ងៃទី ${log['date'] ?? ''}'),
                                trailing: Text(stText, style: TextStyle(color: stCol, fontWeight: FontWeight.bold)),
                              );
                            }),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12.5)),
    );
  }
}
