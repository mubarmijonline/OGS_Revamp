import 'package:barcode_widget/barcode_widget.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/auth/firebase_auth_manager.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../../auth/data/auth_repository.dart';
import '../data/profile_repository.dart';

/// Profile tab — polished profile card, info tiles, settings, account actions
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isLoading = false;

  // ─── Actions ────────────────────────────────────────────────

  Future<void> _handleLogout() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Log Out',
      message: 'Are you sure you want to log out?',
      confirmLabel: 'Log Out',
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final appState = ref.read(appStateProvider);

      try {
        await FirestoreCollections.recordActivity(
          studentId: appState.studentID,
          studentName: appState.studentName,
          studentMobile: appState.studentMobile,
          activity: AppConstants.activityLogout,
        ).timeout(const Duration(seconds: 3));
      } catch (_) {}

      await ref.read(appStateProvider.notifier).setLogginFlag(false);
      await FirebaseAuthManager.instance.signOut();
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        context.go(RouteNames.loginPage);
      }
    }
  }

  Future<void> _handleDeleteAccount() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Account',
      message:
          'This action cannot be undone. All your data will be permanently deleted.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );

    if (confirmed != true) return;

    final password = await _showConfirmPasswordDialog();
    if (password == null || password.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final appState = ref.read(appStateProvider);

      final user = FirebaseAuthManager.instance.currentUser;
      if (user == null) {
        if (mounted) context.go(RouteNames.loginPage);
        ref.read(appStateProvider.notifier).reset();
        return;
      }

      try {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        await user.reauthenticateWithCredential(credential);
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Wrong Password'),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      await FirebaseAuthManager.instance.deleteUser();

      final authRepo = ref.read(authRepositoryProvider);
      authRepo.deleteStudentAccount(mobile: appState.studentMobile);

      try {
        await FirestoreCollections.recordActivity(
          studentId: appState.studentID,
          studentName: appState.studentName,
          studentMobile: appState.studentMobile,
          activity: AppConstants.activityDeleteAccount,
        ).timeout(const Duration(seconds: 3));
      } catch (_) {}

      if (mounted) {
        context.go(RouteNames.loginPage);
      }

      ref.read(appStateProvider.notifier).reset();
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete account. Please try again.'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<String?> _showConfirmPasswordDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.shield_outlined,
                  color: AppColors.error, size: 20),
            ),
            const SizedBox(width: 12),
            Text('Confirm Password', style: AppTextStyles.titleLarge),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your password to confirm account deletion.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: controller,
              label: 'Password',
              hint: 'Enter your password',
              obscureText: true,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(null),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                          color: AppColors.divider.withValues(alpha: 0.5)),
                    ),
                  ),
                  child: Text('Cancel',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: AppColors.textSecondary)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextButton(
                  onPressed: () {
                    final text = controller.text.trim();
                    Navigator.of(ctx).pop(text);
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: AppColors.error,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text('Delete',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return result;
  }

  String _formatMobile(String mobile) {
    final digits = mobile.startsWith('0') ? mobile.substring(1) : mobile;
    return '+20$digits';
  }

  void _showChangePasswordSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChangePasswordSheet(ref: ref),
    );
  }

  void _showPhoneEditDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.info_outline_rounded,
                  color: AppColors.info, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Edit Mobile', style: AppTextStyles.titleLarge),
            ),
          ],
        ),
        content: Text(
          'To edit your mobile number, kindly contact the administrator.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: TextButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text('OK',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.primary)),
          ),
        ],
      ),
    );
  }

  // ─── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final topPad = MediaQuery.of(context).padding.top;

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              // ── Profile Header ──
              _buildProfileHeader(appState, topPad),

              // ── Body ──
              Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 68 + MediaQuery.of(context).padding.bottom + 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Overlapping stats row
                    Transform.translate(
                      offset: const Offset(0, -28),
                      child: _buildStatsRow(appState),
                    ),

                    // Student QR Code
                    if (appState.studentID != 0) ...[
                      _buildSectionLabel('Student QR Code'),
                      const SizedBox(height: 10),
                      _buildQrCard(appState),
                      const SizedBox(height: 28),
                    ],

                    // Personal Information
                    _buildSectionLabel('Personal Information'),
                    const SizedBox(height: 10),
                    _buildPersonalInfoCard(appState),
                    const SizedBox(height: 28),

                    // Account Settings
                    _buildSectionLabel('Account Settings'),
                    const SizedBox(height: 10),
                    _buildAccountSettingsCard(appState),
                    const SizedBox(height: 28),

                    // More Settings (expandable)
                    _buildMoreSettingsCard(),
                    const SizedBox(height: 32),

                    // Version
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'OGS Center v${AppConstants.localAppVersion}',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textHint,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ).animate().fadeIn(delay: 500.ms),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Profile Header ─────────────────────────────────────────

  Widget _buildProfileHeader(dynamic appState, double topPad) {
    final initials =
        '${appState.firstletter.isNotEmpty ? appState.firstletter : 'O'}'
        '${appState.lastletter.isNotEmpty ? appState.lastletter : 'G'}';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, topPad + 20, 24, 56),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0A2540),
            Color(0xFF153E6B),
            Color(0xFF1B4D7F),
          ],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        children: [
          // Avatar with glow
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.accent,
                    AppColors.accent.withValues(alpha: 0.8),
                  ],
                ),
              ),
              child: Center(
                child: Text(
                  initials.toUpperCase(),
                  style: AppTextStyles.displayLarge.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 32,
                  ),
                ),
              ),
            ),
          )
              .animate()
              .scale(
                begin: const Offset(0.7, 0.7),
                end: const Offset(1.0, 1.0),
                duration: 500.ms,
                curve: Curves.elasticOut,
              )
              .fadeIn(duration: 300.ms),

          const SizedBox(height: 16),

          // Name
          Text(
            appState.studentName.isNotEmpty
                ? appState.studentName
                : 'Student',
            style: AppTextStyles.headlineMedium.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 24,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ).animate().fadeIn(delay: 150.ms),

          const SizedBox(height: 6),

          // Educational system badge
          if (appState.educationalsystem.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.15),
                ),
              ),
              child: Text(
                appState.educationalsystem,
                style: AppTextStyles.labelMedium.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                  letterSpacing: 0.3,
                ),
              ),
            ).animate().fadeIn(delay: 250.ms, duration: 300.ms),
        ],
      ),
    );
  }

  // ─── Stats Row (overlapping header) ──────────────────────

  Widget _buildStatsRow(dynamic appState) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildStatItem(
            icon: Icons.badge_outlined,
            label: 'ID',
            value: '${appState.studentID}',
          ),
          _buildStatDivider(),
          _buildStatItem(
            icon: Icons.phone_android_rounded,
            label: 'Mobile',
            value: appState.studentMobile.isNotEmpty
                ? _formatMobile(appState.studentMobile)
                : '—',
          ),
          _buildStatDivider(),
          _buildStatItem(
            icon: Icons.school_outlined,
            label: 'System',
            value: appState.educationalsystem.isNotEmpty
                ? appState.educationalsystem
                : '—',
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms);
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    bool isSmall = false,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.accent),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textHint,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontSize: isSmall ? 10 : 12,
              ),
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatDivider() {
    return Container(
      height: 40,
      width: 1,
      color: AppColors.divider.withValues(alpha: 0.4),
    );
  }

  // ─── Section Label ───────────────────────────────────────────

  Widget _buildSectionLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textHint,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ─── Personal Information Card ──────────────────────────────

  Widget _buildPersonalInfoCard(dynamic appState) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildProfileInfoTile(
            icon: Icons.person_outline_rounded,
            label: 'Full Name',
            value: appState.studentName.isNotEmpty
                ? appState.studentName
                : '—',
            isFirst: true,
          ),
          _buildTileDivider(),
          _buildProfileInfoTile(
            icon: Icons.phone_outlined,
            label: 'Mobile Number',
            value: appState.studentMobile.isNotEmpty
                ? _formatMobile(appState.studentMobile)
                : '—',
            trailing: Icon(
              Icons.edit_outlined,
              size: 16,
              color: AppColors.textHint.withValues(alpha: 0.6),
            ),
            onTap: _showPhoneEditDialog,
          ),
          _buildTileDivider(),
          _buildProfileInfoTile(
            icon: Icons.email_outlined,
            label: 'Email Address',
            value: appState.email.isNotEmpty ? appState.email : '—',
          ),
          _buildTileDivider(),
          _buildProfileInfoTile(
            icon: Icons.school_outlined,
            label: 'Educational System',
            value: appState.educationalsystem.isNotEmpty
                ? appState.educationalsystem
                : '—',
            isLast: true,
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildQrCard(dynamic appState) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.divider.withValues(alpha: 0.3),
                ),
              ),
              child: BarcodeWidget(
                data: '${appState.studentID}',
                barcode: Barcode.qrCode(),
                width: 160,
                height: 160,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'ID: ${appState.studentID}',
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Scan to identify student',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textHint,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 250.ms);
  }

  Widget _buildProfileInfoTile({
    required IconData icon,
    required String label,
    required String value,
    Widget? trailing,
    VoidCallback? onTap,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(18) : Radius.zero,
          bottom: isLast ? const Radius.circular(18) : Radius.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textHint,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTileDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 60),
      child: Divider(
        height: 1,
        thickness: 0.5,
        color: AppColors.divider.withValues(alpha: 0.4),
      ),
    );
  }

  // ─── Account Settings Card ──────────────────────────────────

  Widget _buildAccountSettingsCard(dynamic appState) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildActionTile(
            icon: Icons.lock_outline_rounded,
            iconBg: AppColors.accent.withValues(alpha: 0.1),
            iconColor: AppColors.accent,
            title: 'Change Password',
            subtitle: 'Update your account password',
            onTap: _showChangePasswordSheet,
            isFirst: true,
          ),
          if (appState.studentParentFlag) ...[
            _buildTileDivider(),
            _buildActionTile(
              icon: Icons.swap_horiz_rounded,
              iconBg: AppColors.info.withValues(alpha: 0.1),
              iconColor: AppColors.info,
              title: 'Switch Student',
              subtitle: 'Choose a different student',
              onTap: () => context.push(RouteNames.chooseStudent),
            ),
          ],
          _buildTileDivider(),
          _buildActionTile(
            icon: Icons.logout_rounded,
            iconBg: AppColors.warning.withValues(alpha: 0.1),
            iconColor: AppColors.warning,
            title: 'Log Out',
            subtitle: 'Sign out of your account',
            onTap: _handleLogout,
            isLast: true,
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms);
  }

  // ─── More Settings Card (Expandable) ───────────────────────

  Widget _buildMoreSettingsCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          childrenPadding: EdgeInsets.zero,
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          leading: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.textHint.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.settings_outlined,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
          title: Text(
            'More Settings',
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            'Delete account',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textHint,
            ),
          ),
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppColors.divider.withValues(alpha: 0.4),
                    width: 0.5,
                  ),
                ),
              ),
              child: Column(
                children: [
                  _buildActionTile(
                    icon: Icons.delete_outline_rounded,
                    iconBg: AppColors.error.withValues(alpha: 0.08),
                    iconColor: AppColors.error,
                    title: 'Delete Account',
                    subtitle: 'Permanently remove your account',
                    onTap: _handleDeleteAccount,
                    titleColor: AppColors.error,
                    isFirst: true,
                    isLast: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 400.ms);
  }

  // ─── Action Tile ────────────────────────────────────────────

  Widget _buildActionTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? titleColor,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(18) : Radius.zero,
          bottom: isLast ? const Radius.circular(18) : Radius.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: titleColor ?? AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textHint.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// ─── Change Password Sheet ───────────────────────────────────
// ═══════════════════════════════════════════════════════════════

class _ChangePasswordSheet extends StatefulWidget {
  final WidgetRef ref;

  const _ChangePasswordSheet({required this.ref});

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isLoading = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passwords do not match'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final profileRepo = widget.ref.read(profileRepositoryProvider);
      final appState = widget.ref.read(appStateProvider);

      final result = await profileRepo.changePassword(
        mobile: appState.studentMobile,
        password: _passwordController.text.trim(),
      );

      if (!mounted) return;

      if (result.success) {
        try {
          await FirestoreCollections.recordActivity(
            studentId: appState.studentID,
            studentName: appState.studentName,
            studentMobile: appState.studentMobile,
            activity: AppConstants.activityChangePassword,
          );
        } catch (_) {}

        widget.ref.read(appStateProvider.notifier).reset();

        Navigator.of(context).pop();

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            context.go(RouteNames.loginPage);

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Password Changed, try to login.'),
                backgroundColor: AppColors.success,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Something Went Wrong'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('An error occurred'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomPadding + 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.textSecondary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),

          // Header icon + title
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_outline_rounded,
                color: AppColors.accent, size: 28),
          ),
          const SizedBox(height: 16),
          Text('Change Password', style: AppTextStyles.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Enter your new password below',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),

          Form(
            key: _formKey,
            child: Column(
              children: [
                AppTextField(
                  controller: _passwordController,
                  label: 'New Password',
                  hint: 'Enter new password',
                  obscureText: true,
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  validator: (v) =>
                      v != null && v.length >= 6 ? null : 'Min 6 characters',
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _confirmController,
                  label: 'Confirm Password',
                  hint: 'Re-enter password',
                  obscureText: true,
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  validator: (v) {
                    if (v != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          AppButton(
            label: 'Update Password',
            onPressed: _submit,
            isLoading: _isLoading,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            child: Text(
              'Cancel',
              style: AppTextStyles.labelLarge.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
