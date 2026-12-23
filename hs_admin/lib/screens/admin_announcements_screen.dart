// Master Admin & Sub-Admin screen for sending real-time FCM push announcements and viewing history.
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/announcement_model.dart';
import '../services/announcement_service.dart';
import '../services/class_service.dart';
import 'admin_scaffold.dart';

class AdminAnnouncementsScreen extends StatefulWidget {
  const AdminAnnouncementsScreen({super.key});

  @override
  State<AdminAnnouncementsScreen> createState() => _AdminAnnouncementsScreenState();
}

class _AdminAnnouncementsScreenState extends State<AdminAnnouncementsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();

  String _targetRole = 'all';
  String? _selectedClassroom;
  int? _selectedGradeLevel;
  int? _selectedClassId;
  bool _sendToParentTelegram = false;

  List<String> _classrooms = [];
  List<Map<String, dynamic>> _classes = [];
  List<AnnouncementModel> _announcements = [];
  bool _isLoading = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      AnnouncementService.getAnnouncements(),
      AnnouncementService.getClassrooms(),
      AnnouncementService.getClasses(),
    ]);
    if (!mounted) return;
    setState(() {
      _announcements = results[0] as List<AnnouncementModel>;
      _classrooms = results[1] as List<String>;
      _classes = results[2] as List<Map<String, dynamic>>;
      _isLoading = false;
    });
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate() || _isSending) return;
    setState(() => _isSending = true);

    final res = await AnnouncementService.sendAnnouncement(
      title: _titleController.text,
      body: _bodyController.text,
      targetRole: _targetRole,
      targetClassroom: _selectedClassId == null ? _selectedClassroom : null,
      targetGradeLevel: _selectedClassId == null ? _selectedGradeLevel : null,
      targetClassId: _selectedClassId,
      sendToParentTelegram: _sendToParentTelegram,
    );

    if (!mounted) return;
    setState(() => _isSending = false);

    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ?? ''),
        backgroundColor: ok ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (ok) {
      _titleController.clear();
      _bodyController.clear();
      setState(() {
        _targetRole = 'all';
        _selectedClassroom = null;
        _selectedGradeLevel = null;
        _selectedClassId = null;
        _sendToParentTelegram = false;
      });
      await _loadData();
    }
  }

  Future<void> _deleteAnnouncement(AnnouncementModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLanguage.tr('លុបសេចក្ដីជូនដំណឹង?', 'Delete Announcement?')),
        content: Text(
          AppLanguage.tr(
            'តើអ្នកប្រាកដថាចង់លុប "${item.title}" មែនទេ?',
            'Are you sure you want to delete "${item.title}"?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(AppLanguage.tr('លុប', 'Delete'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final ok = await AnnouncementService.deleteAnnouncement(item.id);
    if (!mounted) return;
    if (ok) {
      await _loadData();
    }
  }

  String _targetLabel(AnnouncementModel a) {
    String roleLabel;
    if (a.targetRole == 'student') {
      roleLabel = AppLanguage.tr('សិស្ស', 'Students');
    } else if (a.targetRole == 'lecturer') {
      roleLabel = AppLanguage.tr('គ្រូបង្រៀន', 'Lecturers');
    } else {
      roleLabel = AppLanguage.tr('ទាំងអស់គ្នា', 'All Users');
    }
    final parts = <String>[roleLabel];
    if (a.targetClassName != null && a.targetClassName!.isNotEmpty) {
      parts.add('${AppLanguage.tr('ថ្នាក់', 'Class')}: ${a.targetClassName!}');
    }
    if (a.targetClassroom != null && a.targetClassroom!.isNotEmpty) {
      parts.add('${AppLanguage.tr('បន្ទប់', 'Room')} ${a.targetClassroom!}');
    }
    if (a.targetGradeLevel != null) {
      parts.add(ClassService.gradeLevelLabel(a.targetGradeLevel));
    }
    if (a.sendToParentTelegram) {
      parts.add('Telegram អាណាព្យាបាល');
    }
    return parts.join(' • ');
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: AppLanguage.tr('សេចក្ដីជូនដំណឹង', 'Announcements & Push'),
      currentRoute: AppRoutes.announcements,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;
          final composeCard = _buildComposeCard();
          final historyCard = _buildHistoryCard();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: composeCard),
                      const SizedBox(width: 20),
                      Expanded(flex: 6, child: historyCard),
                    ],
                  )
                : Column(
                    children: [
                      composeCard,
                      const SizedBox(height: 20),
                      historyCard,
                    ],
                  ),
          );
        },
      ),
    );
  }

  List<Map<String, dynamic>> _getFilteredClasses() {
    final List<Map<String, dynamic>> result = [];
    for (final c in _classes) {
      if (_selectedClassroom != null && _selectedClassroom!.isNotEmpty) {
        final classRoom = (c['classroom'] ?? '').toString().trim();
        if (classRoom != _selectedClassroom!.trim()) {
          continue;
        }
      }
      if (_targetRole != 'lecturer' && _selectedGradeLevel != null) {
        final classGrade = c['grade_level'] is int
            ? c['grade_level'] as int
            : int.tryParse('${c['grade_level']}');
        if (classGrade != _selectedGradeLevel) {
          continue;
        }
      }
      result.add(c);
    }
    return result;
  }

  void _syncSelectedClassWithFilters() {
    if (_selectedClassId == null) return;
    final filtered = _getFilteredClasses();
    bool found = false;
    for (final c in filtered) {
      final id = c['id'] is int ? c['id'] as int : int.tryParse('${c['id']}');
      if (id == _selectedClassId) {
        found = true;
        break;
      }
    }
    if (!found) {
      _selectedClassId = null;
    }
  }

  Widget _buildComposeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.campaign_rounded, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLanguage.tr('ផ្ញើសេចក្ដីជូនដំណឹងថ្មី', 'Send New Announcement'),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      Text(
                        AppLanguage.tr(
                          'លោត Push Notification ភ្លាមៗលើទូរស័ព្ទសិស្ស/គ្រូ និងរក្សាទុកក្នុង Inbox',
                          'Sends instant FCM Push Notification & saves to In-App Inbox',
                        ),
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: AppLanguage.tr('ចំណងជើង', 'Title'),
                hintText: AppLanguage.tr('ឧ. ជូនដំណឹងឈប់សម្រាក / ប្ដូរបន្ទប់រៀន', 'e.g. Holiday Notice'),
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? AppLanguage.tr('សូមបញ្ចូលចំណងជើង', 'Please enter a title')
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _bodyController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: AppLanguage.tr('ខ្លឹមសារសេចក្ដីជូនដំណឹង', 'Message Body'),
                hintText: AppLanguage.tr('សរសេរព័ត៌មានលម្អិតនៅទីនេះ...', 'Write announcement details...'),
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? AppLanguage.tr('សូមបញ្ចូលខ្លឹមសារ', 'Please enter a message')
                  : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _targetRole,
              decoration: InputDecoration(
                labelText: AppLanguage.tr('ផ្ញើទៅកាន់', 'Target Audience'),
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: [
                DropdownMenuItem(value: 'all', child: Text(AppLanguage.tr('សិស្ស និង គ្រូបង្រៀនទាំងអស់', 'All Students & Lecturers'))),
                DropdownMenuItem(value: 'student', child: Text(AppLanguage.tr('សិស្សប៉ុណ្ណោះ', 'Students Only'))),
                DropdownMenuItem(value: 'lecturer', child: Text(AppLanguage.tr('គ្រូបង្រៀនប៉ុណ្ណោះ', 'Lecturers Only'))),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _targetRole = v;
                    if (_targetRole == 'lecturer') {
                      _selectedGradeLevel = null;
                    }
                    _syncSelectedClassWithFilters();
                  });
                }
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String?>(
              initialValue: _selectedClassroom,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: AppLanguage.tr('បន្ទប់រៀន', 'Classroom'),
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(AppLanguage.tr('គ្រប់បន្ទប់ទាំងអស់', 'All Classrooms')),
                ),
                ..._classrooms.map((d) => DropdownMenuItem<String?>(value: d, child: Text(d))),
              ],
              onChanged: (v) {
                setState(() {
                  _selectedClassroom = v;
                  _syncSelectedClassWithFilters();
                });
              },
            ),
            if (_targetRole != 'lecturer') ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<int?>(
                key: ValueKey('ann_gl_$_selectedGradeLevel'),
                initialValue: _selectedGradeLevel,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppLanguage.tr('កម្រិតថ្នាក់', 'Grade Level'),
                  filled: true,
                  fillColor: AppColors.inputBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(AppLanguage.tr('គ្រប់កម្រិតថ្នាក់ទាំងអស់', 'All Grades')),
                  ),
                  for (final y in ClassService.gradeLevels)
                    DropdownMenuItem<int?>(value: y, child: Text(ClassService.gradeLevelLabel(y))),
                ],
                onChanged: (v) {
                  setState(() {
                    _selectedGradeLevel = v;
                    _syncSelectedClassWithFilters();
                  });
                },
              ),
            ],
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              key: ValueKey('ann_cls_${_selectedClassroom}_${_selectedGradeLevel}_$_selectedClassId'),
              initialValue: _selectedClassId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: AppLanguage.tr('មុខវិជ្ជាជាក់លាក់', 'Specific Subject'),
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(AppLanguage.tr('មិនរើសមុខវិជ្ជាជាក់លាក់', 'All Subjects')),
                ),
                ..._getFilteredClasses().map((c) {
                  final id = c['id'] is int ? c['id'] as int : int.tryParse('${c['id']}');
                  final name = (c['subject_name'] ?? '').toString();
                  final room = (c['classroom'] ?? '').toString();
                  final grade = c['grade_level'];
                  final shiftRaw = c['shift']?.toString();
                  final shiftNorm = ClassService.normalizeShift(shiftRaw);
                  final List<String> metaParts = [];
                  if (room.isNotEmpty) metaParts.add(room);
                  if (grade != null) metaParts.add('ថ្នាក់ទី $grade');
                  if (shiftNorm != null) metaParts.add(ClassService.shiftLabel(shiftNorm));
                  final meta = metaParts.join(' • ');
                  return DropdownMenuItem<int?>(
                    value: id,
                    child: Text(
                      meta.isNotEmpty ? '$name ($meta)' : name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }),
              ],
              onChanged: (v) => setState(() => _selectedClassId = v),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                AppLanguage.tr('ផ្ញើជូនអាណាព្យាបាលតាម Telegram', 'Notify Parents via Telegram'),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                AppLanguage.tr(
                  'បាញ់សារចូល Telegram អាណាព្យាបាលដែលបានភ្ជាប់ Bot',
                  'Sends message to linked parents on Telegram Bot',
                ),
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
              value: _sendToParentTelegram,
              activeThumbColor: AppColors.primary,
              onChanged: (v) => setState(() => _sendToParentTelegram = v),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: _isSending ? null : _send,
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.white),
                label: Text(
                  _isSending
                      ? AppLanguage.tr('កំពុងផ្ញើ...', 'Sending...')
                      : AppLanguage.tr('ផ្ញើសេចក្ដីជូនដំណឹងឥឡូវ', 'Send Announcement Now'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_rounded, color: AppColors.textPrimary),
              const SizedBox(width: 8),
              Text(
                AppLanguage.tr('ប្រវត្តិសេចក្ដីជូនដំណឹង', 'Sent Announcements'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const Spacer(),
              IconButton(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: AppLanguage.tr('ផ្ទុកឡើងវិញ', 'Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_announcements.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  AppLanguage.tr('មិនទាន់មានសេចក្ដីជូនដំណឹងនៅឡើយទេ', 'No announcements yet'),
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _announcements.length,
              separatorBuilder: (_, _) => const Divider(height: 20),
              itemBuilder: (context, index) {
                final a = _announcements[index];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            a.title,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Push: ${a.sentCount}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: () => _deleteAnnouncement(a),
                          icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.error),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(4),
                          tooltip: AppLanguage.tr('លុប', 'Delete'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(a.body, style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Text(
                          _targetLabel(a),
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          '• ${a.senderName} • ${_formatDate(a.createdAt)}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
