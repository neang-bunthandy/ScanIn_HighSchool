// In-App Announcements Inbox screen for Students and Lecturers (Android & iOS).
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_language.dart';
import '../models/announcement_model.dart';
import '../services/announcement_service.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  List<AnnouncementModel> _items = [];
  int _unreadCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final res = await AnnouncementService.getAnnouncements();
    if (!mounted) return;
    setState(() {
      _items = res.items;
      _unreadCount = res.unreadCount;
      _isLoading = false;
    });
  }

  Future<void> _markAsRead(AnnouncementModel item) async {
    if (item.isRead) return;
    setState(() {
      _items = _items
          .map((e) => e.id == item.id ? e.copyWith(isRead: true) : e)
          .toList();
      _unreadCount = _items.where((e) => !e.isRead).length;
    });
    await AnnouncementService.markRead(item.id);
  }

  Future<void> _markAllAsRead() async {
    if (_unreadCount == 0) return;
    setState(() {
      _items = _items.map((e) => e.copyWith(isRead: true)).toList();
      _unreadCount = 0;
    });
    await AnnouncementService.markAllRead();
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.textPrimary;
    final subTextCol = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {},
      child: Scaffold(
        backgroundColor: bgCol,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          title: Text(
            AppLanguage.tr('សេចក្ដីជូនដំណឹង', 'Announcements'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_unreadCount > 0)
              TextButton.icon(
                onPressed: _markAllAsRead,
                icon: const Icon(Icons.done_all_rounded, color: Colors.white, size: 18),
                label: Text(
                  AppLanguage.tr('អានទាំងអស់', 'Mark all'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.28),
                        Icon(Icons.notifications_none_rounded, size: 64, color: subTextCol),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            AppLanguage.tr(
                              'មិនទាន់មានសេចក្ដីជូនដំណឹងពីសាលាទេ',
                              'No announcements from administration yet',
                            ),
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
                        return InkWell(
                          onTap: () => _markAsRead(item),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: item.isRead
                                  ? cardBg
                                  : AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.06),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: item.isRead
                                    ? (isDark ? const Color(0xFF334155) : AppColors.border)
                                    : AppColors.primary.withValues(alpha: 0.45),
                                width: item.isRead ? 1 : 1.4,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.campaign_rounded,
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.bold,
                                              color: textCol,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            [
                                              item.senderName,
                                              if (item.targetClassName != null && item.targetClassName!.isNotEmpty)
                                                item.targetClassName!,
                                              _formatDate(item.createdAt),
                                            ].join(' • '),
                                            style: TextStyle(fontSize: 12, color: subTextCol),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!item.isRead)
                                      Container(
                                        width: 10,
                                        height: 10,
                                        margin: const EdgeInsets.only(top: 4),
                                        decoration: const BoxDecoration(
                                          color: AppColors.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  item.body,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: textCol,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ),
    );
  }
}
