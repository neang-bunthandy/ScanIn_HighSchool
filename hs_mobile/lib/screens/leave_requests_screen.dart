// Mobile screen for Students to submit/track leave requests and Lecturers to review them.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_config.dart';
import '../core/app_colors.dart';
import '../core/app_datetime.dart';
import '../core/app_language.dart';
import '../models/class_model.dart';
import '../models/leave_request_model.dart';
import '../services/class_service.dart';
import '../services/leave_request_service.dart';

class LeaveRequestsScreen extends StatefulWidget {
  final bool isLecturer;

  const LeaveRequestsScreen({super.key, this.isLecturer = false});

  @override
  State<LeaveRequestsScreen> createState() => _LeaveRequestsScreenState();
}

class _LeaveRequestsScreenState extends State<LeaveRequestsScreen> {
  List<LeaveRequestModel> _items = [];
  List<ClassModel> _classes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final items = await LeaveRequestService.getLeaveRequests();
    List<ClassModel> classes = [];
    if (!widget.isLecturer) {
      classes = await ClassService.getStudentClasses();
    }
    if (!mounted) return;
    setState(() {
      _items = items;
      _classes = classes;
      _isLoading = false;
    });
  }

  Future<void> _openCreateDialog() async {
    if (_classes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLanguage.tr('មិនទាន់មានថ្នាក់រៀនទេ', 'No classes available')),
        ),
      );
      return;
    }

    int? selectedClassId = _classes.first.id;
    DateTime selectedDate = DateTime.now();
    final reasonController = TextEditingController();
    File? pickedImage;
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLanguage.tr('ដាក់ពាក្យសុំច្បាប់ថ្មី', 'New Leave Request'),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<int>(
                      initialValue: selectedClassId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: AppLanguage.tr('ជ្រើសរើសមុខវិជ្ជា/ថ្នាក់', 'Select Class'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: _classes.map((c) {
                        return DropdownMenuItem<int>(
                          value: c.id,
                          child: Text(c.subjectName, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (v) => setSheetState(() => selectedClassId = v),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 7)),
                          lastDate: DateTime.now().add(const Duration(days: 60)),
                        );
                        if (picked != null) {
                          setSheetState(() => selectedDate = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: AppLanguage.tr('ថ្ងៃសុំឈប់សម្រាក', 'Leave Date'),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                        ),
                        child: Text(AppDateTime.formatDateYmd(selectedDate)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: AppLanguage.tr('មូលហេតុសុំច្បាប់', 'Reason'),
                        hintText: AppLanguage.tr('ឧ. ឈឺគ្រុនក្ដៅ / មានធុរៈគ្រួសារ', 'e.g. Sick / Family matter'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final xfile = await picker.pickImage(
                              source: ImageSource.gallery,
                              imageQuality: 75,
                            );
                            if (xfile != null) {
                              setSheetState(() => pickedImage = File(xfile.path));
                            }
                          },
                          icon: const Icon(Icons.attach_file_rounded, size: 18),
                          label: Text(
                            pickedImage == null
                                ? AppLanguage.tr('ភ្ជាប់រូបឯកសារ (ស្រេចចិត្ត)', 'Attach Photo (Optional)')
                                : AppLanguage.tr('បានជ្រើសរើសរូបភាព ✓', 'Photo Selected ✓'),
                          ),
                        ),
                        if (pickedImage != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () => setSheetState(() => pickedImage = null),
                            icon: const Icon(Icons.close, color: AppColors.error),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: submitting
                            ? null
                            : () async {
                                if (selectedClassId == null || reasonController.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(AppLanguage.tr('សូមបញ្ចូលមូលហេតុសុំច្បាប់', 'Please enter a reason')),
                                      backgroundColor: AppColors.error,
                                    ),
                                  );
                                  return;
                                }
                                setSheetState(() => submitting = true);
                                final res = await LeaveRequestService.submitLeaveRequest(
                                  classId: selectedClassId!,
                                  leaveDate: AppDateTime.formatDateYmd(selectedDate),
                                  reason: reasonController.text,
                                  attachment: pickedImage,
                                );
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                if (!mounted) return;
                                final ok = res['success'] == true;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(res['message']?.toString() ?? ''),
                                    backgroundColor: ok ? AppColors.primary : AppColors.error,
                                  ),
                                );
                                if (ok) {
                                  await _loadData();
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(
                                AppLanguage.tr('ផ្ញើសំណើសុំច្បាប់', 'Submit Leave Request'),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    reasonController.dispose();
  }

  Future<void> _review(LeaveRequestModel item, String decision) async {
    final res = await LeaveRequestService.reviewLeaveRequest(
      id: item.id,
      status: decision,
    );
    if (!mounted) return;
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ?? ''),
        backgroundColor: ok ? AppColors.primary : AppColors.error,
      ),
    );
    if (ok) {
      await _loadData();
    }
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String label;
    if (status == 'approved') {
      color = AppColors.success;
      label = AppLanguage.tr('អនុញ្ញាត', 'Approved');
    } else if (status == 'rejected') {
      color = AppColors.error;
      label = AppLanguage.tr('បដិសេធ', 'Rejected');
    } else {
      color = const Color(0xFFD97706);
      label = AppLanguage.tr('រង់ចាំ', 'Pending');
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text(
          AppLanguage.tr('សំណើសុំច្បាប់', 'Leave Requests'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: widget.isLecturer
          ? null
          : FloatingActionButton.extended(
              onPressed: _openCreateDialog,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(AppLanguage.tr('សុំច្បាប់', 'Request Leave')),
            ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? ListView(
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.28),
                      Icon(Icons.event_note_outlined, size: 64, color: subTextCol),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          AppLanguage.tr('មិនទាន់មានសំណើសុំច្បាប់ទេ', 'No leave requests yet'),
                          style: TextStyle(color: subTextCol, fontSize: 15),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: isDark ? const Color(0xFF334155) : AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.isLecturer ? item.studentName : item.className,
                                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: textCol),
                                  ),
                                ),
                                _buildStatusBadge(item.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.isLecturer
                                  ? '${item.className} • ${item.leaveDate}'
                                  : '${AppLanguage.tr('ថ្ងៃឈប់', 'Date')}: ${item.leaveDate}',
                              style: TextStyle(fontSize: 12.5, color: subTextCol, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 8),
                            Text(item.reason, style: TextStyle(fontSize: 14, color: textCol)),
                            if (item.attachmentUrl != null && item.attachmentUrl!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(
                                  ApiConfig.resolveImageUrl(item.attachmentUrl!) ?? item.attachmentUrl!,
                                  height: 140,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                ),
                              ),
                            ],
                            if (item.reviewNote != null && item.reviewNote!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                '${AppLanguage.tr('ចំណាំ', 'Note')}: ${item.reviewNote}',
                                style: TextStyle(fontSize: 12.5, color: subTextCol),
                              ),
                            ],
                            if (widget.isLecturer && item.status == 'pending') ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _review(item, 'approved'),
                                      icon: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
                                      label: Text(
                                        AppLanguage.tr('អនុញ្ញាត', 'Approve'),
                                        style: const TextStyle(color: Colors.white),
                                      ),
                                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _review(item, 'rejected'),
                                      icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.error),
                                      label: Text(
                                        AppLanguage.tr('បដិសេធ', 'Reject'),
                                        style: const TextStyle(color: AppColors.error),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: AppColors.error),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
