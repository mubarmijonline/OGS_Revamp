import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/notification_item.dart';
import '../../../shared/widgets/skeleton_loader.dart';

/// Notifications screen — Firestore stream, grouped by date, mark-as-read on dispose
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  StreamSubscription? _subscription;
  List<NotificationModel> _notifications = [];
  bool _isLoading = true;
  final Set<String> _loadedDocIds = {};

  @override
  void initState() {
    super.initState();
    _listenToNotifications();
  }

  void _listenToNotifications() {
    final appState = ref.read(appStateProvider);
    final stream = FirestoreCollections.notificationsStream(
      appState.studentID,
      limit: 30,
    );

    _subscription = stream.listen(
      (snapshot) {
        if (!mounted) return;
        final docIds = <String>{};
        final models = <NotificationModel>[];
        for (final doc in snapshot.docs) {
          docIds.add(doc.id);
          models.add(NotificationModel.fromFirestore(doc));
        }

        // Deduplicate notifications with the same title + content
        // that arrived within a short window (5 minutes).
        // Keeps the earliest one and tracks all doc IDs for mark-as-read.
        final deduped = <NotificationModel>[];
        final seen = <String>{};
        for (final n in models) {
          // Build a dedup key from title + content + time rounded to 5-min window
          final windowMinutes = n.time.millisecondsSinceEpoch ~/ (5 * 60 * 1000);
          final key = '${n.title}|${n.content}|$windowMinutes';
          if (!seen.contains(key)) {
            seen.add(key);
            deduped.add(n);
          }
        }

        setState(() {
          _loadedDocIds.addAll(docIds);
          _notifications = deduped;
          _isLoading = false;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  Future<void> _markAllAsRead() async {
    if (_loadedDocIds.isEmpty) return;

    try {
      await FirestoreCollections.markNotificationsAsRead(_loadedDocIds.toList());
      ref.read(appStateProvider.notifier).resetNotificationCount();
    } catch (_) {
      // Silent fail
    }
  }

  @override
  void dispose() {
    _markAllAsRead();
    _subscription?.cancel();
    super.dispose();
  }

  Map<String, List<NotificationModel>> _groupedByDate() {
    final Map<String, List<NotificationModel>> groups = {};
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final yesterday =
        DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 1)));

    for (final notification in _notifications) {
      final dateKey = DateFormat('yyyy-MM-dd').format(notification.time);
      String label;
      if (dateKey == today) {
        label = 'Today';
      } else if (dateKey == yesterday) {
        label = 'Yesterday';
      } else {
        label = DateFormat('MMM d, yyyy').format(notification.time);
      }

      groups.putIfAbsent(label, () => []).add(notification);
    }

    return groups;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        centerTitle: true,
      ),
      body: _isLoading
          ? _buildSkeleton()
          : _notifications.isEmpty
              ? const Center(
                  child: EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'No Notifications',
                    subtitle: 'You\'re all caught up!',
                  ),
                )
              : _buildGroupedList(),
    );
  }

  Widget _buildSkeleton() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => const SkeletonLoader(
        itemCount: 1,
        itemHeight: 80,
      ),
    );
  }

  Widget _buildGroupedList() {
    final groups = _groupedByDate();

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: groups.length,
      itemBuilder: (context, groupIndex) {
        final label = groups.keys.elementAt(groupIndex);
        final items = groups[label]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                label,
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ...items.asMap().entries.map((entry) {
              final index = entry.key;
              final notification = entry.value;
              return NotificationItem(
                notification: notification,
                index: index,
              );
            }),
          ],
        ).animate().fadeIn(
              delay: Duration(milliseconds: 100 * groupIndex),
              duration: 300.ms,
            );
      },
    );
  }
}
