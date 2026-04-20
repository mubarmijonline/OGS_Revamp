import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../data/internal_system_repository.dart';

/// Internal user profile screen — shows user info and handles FCM registration
/// Totally isolated from the student/parent profile
class InternalProfileScreen extends ConsumerStatefulWidget {
  const InternalProfileScreen({super.key});

  @override
  ConsumerState<InternalProfileScreen> createState() =>
      _InternalProfileScreenState();
}

class _InternalProfileScreenState extends ConsumerState<InternalProfileScreen> {
  bool _isRegisteringFcm = false;
  String? _fcmStatus;

  @override
  void initState() {
    super.initState();
    _registerFcmToken();
  }

  Future<void> _registerFcmToken() async {
    setState(() {
      _isRegisteringFcm = true;
      _fcmStatus = null;
    });

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || !mounted) {
        setState(() {
          _isRegisteringFcm = false;
          _fcmStatus = 'Could not obtain FCM token';
        });
        return;
      }

      final appState = ref.read(appStateProvider);
      // Skip re-registering if token hasn't changed
      if (appState.internalFcmToken == token) {
        setState(() {
          _isRegisteringFcm = false;
          _fcmStatus = 'FCM token registered';
        });
        return;
      }

      final repo = ref.read(internalSystemRepositoryProvider);
      final result = await repo.registerFcmToken(
        username: appState.internalUsername,
        fcmToken: token,
        deviceType: Platform.isIOS ? 'iOS' : 'Android',
      );

      if (!mounted) return;

      // Persist token locally regardless of server response
      await ref.read(appStateProvider.notifier).setInternalFcmToken(token);

      setState(() {
        _isRegisteringFcm = false;
        _fcmStatus = result.success
            ? 'FCM token registered'
            : 'FCM registered locally (server sync pending)';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRegisteringFcm = false;
          _fcmStatus = 'FCM registration error';
        });
      }
    }

    // Listen for token refreshes
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      if (!mounted) return;
      final appState = ref.read(appStateProvider);
      final repo = ref.read(internalSystemRepositoryProvider);
      await repo.registerFcmToken(
        username: appState.internalUsername,
        fcmToken: newToken,
        deviceType: Platform.isIOS ? 'iOS' : 'Android',
      );
      await ref.read(appStateProvider.notifier).setInternalFcmToken(newToken);
    });
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Logout', style: AppTextStyles.titleLarge),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Logout', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final appState = ref.read(appStateProvider);

      // Unregister FCM token from backend so admin stops receiving notifications
      try {
        if (appState.internalFcmToken.isNotEmpty) {
          final repo = ref.read(internalSystemRepositoryProvider);
          await repo.unregisterFcmToken(
            username: appState.internalUsername,
            fcmToken: appState.internalFcmToken,
          ).timeout(const Duration(seconds: 5));
        }
      } catch (_) {
        debugPrint('[Logout] FCM unregister from backend failed (non-blocking)');
      }

      // Delete the FCM token from Firebase so the device stops receiving pushes
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (_) {
        debugPrint('[Logout] FCM deleteToken failed (non-blocking)');
      }

      await ref.read(appStateProvider.notifier).reset();
      if (mounted) context.go(RouteNames.loginPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text('Profile',
            style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Avatar and name header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      appState.internalUsername.isNotEmpty
                          ? appState.internalUsername[0].toUpperCase()
                          : 'U',
                      style: AppTextStyles.displayLarge
                          .copyWith(color: Colors.white, fontSize: 32),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    appState.internalUsername,
                    style: AppTextStyles.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      appState.internalAdminFlag == 1 ? 'Admin' : 'Staff',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: AppColors.accent),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Info rows
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.person_rounded,
                    label: 'Username',
                    value: appState.internalUsername,
                  ),
                  const Divider(height: 1, indent: 56),
                  _InfoRow(
                    icon: Icons.admin_panel_settings_rounded,
                    label: 'Admin',
                    value: appState.internalAdminFlag == 1 ? 'Yes' : 'No',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Roles
            if (appState.internalRoles.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadow,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.security_rounded,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 8),
                        Text('Roles',
                            style: AppTextStyles.titleSmall
                                .copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: appState.internalRoles.map((role) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Text(
                            role,
                            style: AppTextStyles.labelLarge
                                .copyWith(color: AppColors.primary),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 20),

            // FCM Status
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.notifications_active_rounded,
                          color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Text('Push Notifications',
                          style: AppTextStyles.titleSmall
                              .copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_isRegisteringFcm)
                    const Row(
                      children: [
                        SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 12),
                        Text('Registering FCM token...'),
                      ],
                    )
                  else ...[
                    Row(
                      children: [
                        Icon(
                          _fcmStatus?.contains('registered') == true
                              ? Icons.check_circle_rounded
                              : Icons.warning_amber_rounded,
                          color: _fcmStatus?.contains('registered') == true
                              ? AppColors.success
                              : AppColors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _fcmStatus ?? 'Unknown',
                            style: AppTextStyles.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Notifications are registered separately from the student app.',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    if (appState.internalFcmToken.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.key_rounded,
                              color: AppColors.textSecondary, size: 16),
                          const SizedBox(width: 8),
                          Text('FCM Token',
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.textSecondary)),
                          const Spacer(),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(
                                  text: appState.internalFcmToken));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('FCM token copied to clipboard'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.copy_rounded,
                                    color: AppColors.accent, size: 16),
                                SizedBox(width: 4),
                                Text('Copy',
                                    style: TextStyle(
                                        color: AppColors.accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color:
                                  AppColors.primary.withValues(alpha: 0.12)),
                        ),
                        child: SelectableText(
                          appState.internalFcmToken,
                          style: AppTextStyles.bodySmall.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    AppButton(
                      label: 'Re-register Token',
                      onPressed: _registerFcmToken,
                      variant: AppButtonVariant.secondary,
                      isExpanded: true,
                      icon: Icons.refresh_rounded,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Logout button
            AppButton(
              label: 'Logout',
              onPressed: _handleLogout,
              variant: AppButtonVariant.destructive,
              isExpanded: true,
              icon: Icons.logout_rounded,
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(value, style: AppTextStyles.titleSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
