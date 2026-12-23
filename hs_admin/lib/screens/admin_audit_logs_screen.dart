// Web Admin screen for viewing who modified student attendance statuses (Audit Logs).
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../core/app_routes.dart';
import '../models/attendance_audit_log_model.dart';
import '../services/audit_log_service.dart';
import 'admin_scaffold.dart';

class AdminAuditLogsScreen extends StatefulWidget {
  const AdminAuditLogsScreen({super.key});

  @override
  State<AdminAuditLogsScreen> createState() => _AdminAuditLogsScreenState();
}

class _AdminAuditLogsScreenState extends State<AdminAuditLogsScreen> {
  List<AttendanceAuditLogModel> _logs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final items = await AuditLogService.getAuditLogs();
    if (!mounted) return;
    setState(() {
      _logs = items;
      _isLoading = false;
    });
  }

  String _statusText(String? status) {
    if (status == null || status.isEmpty) {
      return AppLanguage.tr('មិនទាន់ស្កេន', 'None');
    }
    if (status == 'present') return AppLanguage.tr('វត្តមាន', 'Present');
    if (status == 'late') return AppLanguage.tr('យឺត', 'Late');
    if (status == 'excused') return AppLanguage.tr('មានច្បាប់', 'Excused');
    if (status == 'absent') return AppLanguage.tr('អវត្តមាន', 'Absent');
    if (status == 'reset') return AppLanguage.tr('កំណត់ឡើងវិញ', 'Reset');
    return status;
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: AppLanguage.tr('ប្រវត្តិកែវត្តមាន', 'Attendance Audit Logs'),
      currentRoute: AppRoutes.auditLogs,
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
              Row(
                children: [
                  const Icon(Icons.fact_check_outlined, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    AppLanguage.tr('កំណត់ត្រាការកែប្រែវត្តមានដោយគ្រូ / Admin', 'Manual Attendance Change History'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: AppLanguage.tr('ផ្ទុកឡើងវិញ', 'Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _logs.isEmpty
                        ? Center(
                            child: Text(
                              AppLanguage.tr('មិនទាន់មានប្រវត្តិកែប្រែវត្តមានទេ', 'No audit logs yet'),
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _logs.length,
                            separatorBuilder: (_, _) => const Divider(height: 18),
                            itemBuilder: (context, index) {
                              final log = _logs[index];
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${log.studentName}${log.studentCode.isNotEmpty ? ' (${log.studentCode})' : ''} • ${log.className}',
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${_statusText(log.oldStatus)} ➔ ${_statusText(log.newStatus)}',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                        if (log.note != null && log.note!.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            '${AppLanguage.tr('ចំណាំ', 'Note')}: ${log.note}',
                                            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        log.changedByName,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _formatDate(log.createdAt),
                                        style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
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
}
