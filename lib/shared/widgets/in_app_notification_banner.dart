import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/route_names.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../firebase/messaging/push_notification_service.dart';

/// Hosts a top-anchored animated banner that surfaces FCM foreground messages
/// while the app is in the foreground. Stack this above the app content in
/// `MaterialApp.builder`.
class InAppNotificationHost extends StatefulWidget {
  final Widget child;
  const InAppNotificationHost({super.key, required this.child});

  @override
  State<InAppNotificationHost> createState() => _InAppNotificationHostState();
}

class _InAppNotificationHostState extends State<InAppNotificationHost> {
  StreamSubscription<RemoteMessage>? _sub;
  RemoteMessage? _current;
  Timer? _autoDismiss;

  @override
  void initState() {
    super.initState();
    _sub = PushNotificationService.instance.onForegroundMessage
        .listen(_onMessage);
  }

  void _onMessage(RemoteMessage message) {
    final notification = message.notification;
    final dataTitle = message.data['title']?.toString();
    final dataBody = message.data['body']?.toString();
    if (notification == null && dataTitle == null && dataBody == null) return;

    HapticFeedback.lightImpact();
    setState(() => _current = message);
    _autoDismiss?.cancel();
    _autoDismiss = Timer(const Duration(seconds: 5), _dismiss);
  }

  void _dismiss() {
    if (!mounted) return;
    setState(() => _current = null);
  }

  void _onTap() {
    final msg = _current;
    _dismiss();
    if (msg == null) return;
    final route = msg.data['initialPageName']?.toString();
    if (route != null && route.isNotEmpty) {
      try {
        context.push(route);
      } catch (_) {
        context.push(RouteNames.notifications);
      }
    } else {
      context.push(RouteNames.notifications);
    }
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final msg = _current;
    final notification = msg?.notification;
    final title = notification?.title ??
        msg?.data['title']?.toString() ??
        'OGS Center';
    final body = notification?.body ?? msg?.data['body']?.toString() ?? '';

    return Stack(
      children: [
        widget.child,
        AnimatedPositioned(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          top: msg == null
              ? -200
              : MediaQuery.of(context).padding.top + 8,
          left: 12,
          right: 12,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: msg == null ? 0 : 1,
            child: _BannerCard(
              title: title,
              body: body,
              onTap: _onTap,
              onClose: _dismiss,
            ),
          ),
        ),
      ],
    );
  }
}

class _BannerCard extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onTap;
  final VoidCallback onClose;
  const _BannerCard({
    required this.title,
    required this.body,
    required this.onTap,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primaryDark, AppColors.primary],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: AppColors.accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                splashRadius: 18,
                icon: Icon(
                  Icons.close_rounded,
                  color: Colors.white.withValues(alpha: 0.7),
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
