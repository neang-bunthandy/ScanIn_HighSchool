// Web Admin & Lecturer screen for viewing and approving/rejecting student leave requests.
import 'package:flutter/material.dart';
import '../core/api_config.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/leave_request_model.dart';
import '../services/leave_request_service.dart';
import 'admin_scaffold.dart';

class AdminLeaveRequestsScreen extends StatefulWidget {
  const AdminLeaveRequestsScreen({super.key});

  @override
  State<AdminLeaveRequestsScreen> createState() => _AdminLeaveRequestsScreenState();
}

class _AdminLeaveRequestsScreenState extends State<AdminLeaveRequestsScreen> {
  List<LeaveRequestModel> _items = [];
  String _selectedStatus = 'pending';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final statusParam = _selectedStatus == 'all' ? null : _selectedStatus;
    final list = await LeaveRequestService.getLeaveRequests(status: statusParam);
    if (!mounted) return;
    setState(() {
      _items = list;
      _isLoading = false;
    });
  }

  Future<void> _review(LeaveRequestModel item, String decision) async {
    final noteController = TextEditingController();
    final isApprove = decision == 'approved';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isApprove
              ? AppLanguage.tr('អនុញ្ញាតសំណើសុំច្បាប់?', 'Approve Leave Request?')
              : AppLanguage.tr('បដិសេធសំណើសុំច្បាប់?', 'Reject Leave Request?'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${item.studentName} • ${item.className} (${item.leaveDate})'),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: InputDecoration(
                labelText: AppLanguage.tr('កំណត់ចំណាំ (ស្រេចចិត្ត)', 'Review Note (Optional)'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLanguage.tr('បោះបង់', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isApprove ? AppColors.primary : AppColors.error,
            ),
            child: Text(
              isApprove ? AppLanguage.tr('អនុញ្ញាត', 'Approve') : AppLanguage.tr('បដិសេធ', 'Reject'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      noteController.dispose();
      return;
    }

    final res = await LeaveRequestService.reviewLeaveRequest(
      id: item.id,
      status: decision,
      reviewNote: noteController.text,
    );
    noteController.dispose();

    if (!mounted) return;
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ?? ''),
        backgroundColor: ok ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (ok) {
      await _loadData();
    }
  }

  void _previewAttachment(String url) {
    final fullUrl = ApiConfig.resolveImageUrl(url) ?? url;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(AppLanguage.tr('ឯកសារភ្ជាប់', 'Attachment')),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 500, maxWidth: 600),
              child: InteractiveViewer(
                child: Image.network(
                  fullUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Icon(Icons.broken_image_outlined, size: 48),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
      label = AppLanguage.tr('រង់ចាំពិនិត្យ', 'Pending');
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: AppLanguage.tr('សំណើសុំច្បាប់សិស្ស', 'Student Leave Requests'),
      currentRoute: AppRoutes.leaveRequests,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildFilterChip('pending', AppLanguage.tr('រង់ចាំពិនិត្យ', 'Pending')),
                  _buildFilterChip('approved', AppLanguage.tr('បានអនុញ្ញាត', 'Approved')),
                  _buildFilterChip('rejected', AppLanguage.tr('បានបដិសេធ', 'Rejected')),
                  _buildFilterChip('all', AppLanguage.tr('ទាំងអស់', 'All')),
                  IconButton(
                    onPressed: _loadData,
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: AppLanguage.tr('ផ្ទុកឡើងវិញ', 'Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _items.isEmpty
                        ? Center(
                            child: Text(
                              AppLanguage.tr('មិនមានសំណើសុំច្បាប់ទេ', 'No leave requests found'),
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _items.length,
                            separatorBuilder: (_, _) => const Divider(height: 20),
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              item.studentName,
                                              style: const TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            if (item.studentCode != null && item.studentCode!.isNotEmpty) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                '(${item.studentCode})',
                                                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                              ),
                                            ],
                                            const SizedBox(width: 10),
                                            _buildStatusBadge(item.status),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${item.className} • ${AppLanguage.tr('ថ្ងៃឈប់', 'Date')}: ${item.leaveDate}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${AppLanguage.tr('មូលហេតុ', 'Reason')}: ${item.reason}',
                                          style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
                                        ),
                                        if (item.reviewNote != null && item.reviewNote!.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            '${AppLanguage.tr('ចំណាំអ្នកពិនិត្យ', 'Review note')}: ${item.reviewNote}',
                                            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                                          ),
                                        ],
                                        if (item.attachmentUrl != null && item.attachmentUrl!.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          TextButton.icon(
                                            onPressed: () => _previewAttachment(item.attachmentUrl!),
                                            icon: const Icon(Icons.image_outlined, size: 18),
                                            label: Text(AppLanguage.tr('មើលរូបឯកសារភ្ជាប់', 'View Attachment')),
                                            style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (item.status == 'pending') ...[
                                    const SizedBox(width: 12),
                                    ElevatedButton.icon(
                                      onPressed: () => _review(item, 'approved'),
                                      icon: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
                                      label: Text(
                                        AppLanguage.tr('អនុញ្ញាត', 'Approve'),
                                        style: const TextStyle(color: Colors.white),
                                      ),
                                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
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
                                  ],
                                ],
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final selected = _selectedStatus == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primary.withValues(alpha: 0.16),
      onSelected: (_) {
        setState(() => _selectedStatus = value);
        _loadData();
      },
    );
  }
}
