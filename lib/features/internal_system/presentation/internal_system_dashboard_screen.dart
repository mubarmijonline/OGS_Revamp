import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../data/internal_system_repository.dart';

/// Internal system dashboard with a grid-menu layout.
/// Quick actions: Student Lookup, Confirm Attendance (shown inline).
/// Management: Classes, Registration, Attendance, Wallet, Payment (push routes).
class InternalSystemDashboardScreen extends ConsumerStatefulWidget {
  const InternalSystemDashboardScreen({super.key});

  @override
  ConsumerState<InternalSystemDashboardScreen> createState() =>
      _InternalSystemDashboardScreenState();
}

class _InternalSystemDashboardScreenState
    extends ConsumerState<InternalSystemDashboardScreen> {
  /// null = grid menu, 'student_lookup' or 'confirm_attendance' for inline pages
  String? _selectedSection;

  /// Key to access confirm-attendance child state for back-navigation handling.
  final _confirmAttendanceKey = GlobalKey<_ConfirmAttendancePageState>();

  /// Pending counts fetched from server
  int _regCount = 0;
  int _attCount = 0;
  int _walletCount = 0;
  int _paymentCount = 0;

  /// Auto-refresh timer for pending counts (every 60s)
  Timer? _pendingCountsTimer;

  @override
  void initState() {
    super.initState();
    _fetchPendingCounts();
    _pendingCountsTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _fetchPendingCounts(),
    );
  }

  @override
  void dispose() {
    _pendingCountsTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchPendingCounts() async {
    final code = ref.read(appStateProvider).internalCode;
    final repo = ref.read(internalSystemRepositoryProvider);
    final res = await repo.getPendingCounts(code: code);
    if (res.success && res.data != null && mounted) {
      setState(() {
        _regCount = (res.data!['reg_count'] as num?)?.toInt() ?? 0;
        _attCount = (res.data!['att_count'] as num?)?.toInt() ?? 0;
        _walletCount = (res.data!['wallet_count'] as num?)?.toInt() ?? 0;
        _paymentCount = (res.data!['payment_count'] as num?)?.toInt() ?? 0;
      });
    }
  }

  String get _sectionTitle {
    switch (_selectedSection) {
      case 'student_lookup':
        return 'Student Lookup';
      case 'confirm_attendance':
        return 'Confirm Attendance';
      default:
        return 'Internal System';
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
        elevation: 0,
        centerTitle: false,
        leading: _selectedSection != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  // If confirm-attendance child is in review mode, go back to scan view first.
                  if (_selectedSection == 'confirm_attendance') {
                    final childState = _confirmAttendanceKey.currentState;
                    if (childState != null && childState.handleBack()) return;
                  }
                  setState(() => _selectedSection = null);
                  _fetchPendingCounts();
                },
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_sectionTitle,
                style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
            Text(appState.internalUsername,
                style: AppTextStyles.bodySmall
                    .copyWith(color: Colors.white70, fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline_rounded),
            tooltip: 'Profile',
            onPressed: () => context.push(RouteNames.internalProfile),
          ),
        ],
      ),
      body: _selectedSection == null
          ? RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _fetchPendingCounts,
              child: _buildGridMenu(),
            )
          : _selectedSection == 'student_lookup'
              ? const _StudentLookupPage(key: ValueKey('student_lookup'))
              : _ConfirmAttendancePage(key: _confirmAttendanceKey),
    );
  }

  Widget _buildGridMenu() {
    return SingleChildScrollView(
      key: const ValueKey('grid_menu'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dashboard', style: AppTextStyles.headlineMedium),
          const SizedBox(height: 4),
          Text('Choose a section to manage',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 24),

          // ── Quick Actions ──
          Text('Quick Actions',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: AppColors.textSecondary, letterSpacing: 0.5)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DashTile(
                  icon: Icons.person_search_rounded,
                  label: 'Student\nLookup',
                  color: const Color(0xFF1565C0),
                  onTap: () =>
                      setState(() => _selectedSection = 'student_lookup'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DashTile(
                  icon: Icons.qr_code_scanner_rounded,
                  label: 'Confirm\nAttendance',
                  color: const Color(0xFFC9A84C),
                  onTap: () =>
                      setState(() => _selectedSection = 'confirm_attendance'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // ── Management ──
          Text('Management',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: AppColors.textSecondary, letterSpacing: 0.5)),
          const SizedBox(height: 12),

          // Row 1
          Row(
            children: [
              Expanded(
                child: _DashTile(
                  icon: Icons.school_rounded,
                  label: 'Classes',
                  color: const Color(0xFF00897B),
                  onTap: () => context.push(RouteNames.internalClasses),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DashTile(
                  icon: Icons.app_registration_rounded,
                  label: 'Registration\nRequests',
                  color: const Color(0xFFE65100),
                  badge: _regCount,
                  onTap: () async {
                    final result = await context.push<bool>(RouteNames.internalRegSubjects);
                    if (result == true && mounted) _fetchPendingCounts();
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Row 2
          Row(
            children: [
              Expanded(
                child: _DashTile(
                  icon: Icons.fact_check_rounded,
                  label: 'Attendance\nRequests',
                  color: const Color(0xFF2E7D32),
                  badge: _attCount,
                  onTap: () async {
                    final result = await context.push<bool>(RouteNames.internalAttSubjects);
                    if (result == true && mounted) _fetchPendingCounts();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DashTile(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Wallet\nRequests',
                  color: const Color(0xFF6A1B9A),
                  badge: _walletCount,
                  onTap: () async {
                    final result = await context.push<bool>(RouteNames.internalWalletSubjects);
                    if (result == true && mounted) _fetchPendingCounts();
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Row 3
          Row(
            children: [
              Expanded(
                child: _DashTile(
                  icon: Icons.payment_rounded,
                  label: 'Payment\nRequests',
                  color: const Color(0xFF283593),
                  badge: _paymentCount,
                  onTap: () async {
                    final result = await context.push<bool>(RouteNames.internalPaymentSubjects);
                    if (result == true && mounted) _fetchPendingCounts();
                  },
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(child: SizedBox()), // empty cell
            ],
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dashboard tile card
// ─────────────────────────────────────────────────────────────────────────────
class _DashTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int badge;

  const _DashTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shadowColor: AppColors.shadow,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding:
                  const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Center(
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, color: color, size: 26),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.textPrimary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (badge > 0)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAGE 1: Student Lookup
// ─────────────────────────────────────────────────────────────────────────────
class _StudentLookupPage extends ConsumerStatefulWidget {
  const _StudentLookupPage({super.key});

  @override
  ConsumerState<_StudentLookupPage> createState() => _StudentLookupPageState();
}

class _StudentLookupPageState extends ConsumerState<_StudentLookupPage> {
  final _manualIdCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  int? _studentId;
  List<dynamic>? _classes;
  String? _errorMessage;
  int? _expandedClassIndex;

  @override
  void dispose() {
    _manualIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleManualSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final studentId = int.tryParse(_manualIdCtrl.text.trim());
    if (studentId != null) {
      await _fetchStudentData(studentId);
    } else {
      setState(() {
        _errorMessage = 'Invalid student ID';
        _studentId = null;
        _classes = null;
      });
    }
  }

  Future<void> _scanStudentQR() async {
    final scannedValue = await Navigator.push<String>(
      context,
      MaterialPageRoute(
          builder: (_) => const _QRScannerPage(title: 'Scan Student QR')),
    );
    if (scannedValue != null && scannedValue.isNotEmpty && mounted) {
      final studentId = int.tryParse(scannedValue);
      if (studentId != null) {
        _manualIdCtrl.text = scannedValue;
        await _fetchStudentData(studentId);
      } else {
        setState(() {
          _errorMessage = 'Invalid student ID: $scannedValue';
          _studentId = null;
          _classes = null;
        });
      }
    }
  }

  Future<void> _fetchStudentData(int studentId) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _expandedClassIndex = null;
    });
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final appState = ref.read(appStateProvider);
      final result = await repo.getInternalStudentClasses(
        studentId: studentId,
        code: appState.internalCode,
        name: appState.internalUsername,
      );
      if (!mounted) return;
      if (result.success && result.data != null) {
        final data = result.data!;
        final classList = data['data'] as List? ?? [];
        setState(() {
          _studentId = studentId;
          _classes = classList;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _errorMessage = result.message ?? 'No data found';
          _studentId = null;
          _classes = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Error: $e';
          _studentId = null;
          _classes = null;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hero scan card
          _HeroScanCard(
            icon: Icons.qr_code_scanner_rounded,
            title: 'Scan Student QR',
            subtitle: 'Look up student by scanning their QR code',
            onTap: _isLoading ? null : _scanStudentQR,
            gradientColors: const [Color(0xFF0B2A4D), Color(0xFF1A4A7F)],
          ),

          const SizedBox(height: 20),

          // Divider with "or"
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('OR ENTER MANUALLY',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: AppColors.textSecondary, letterSpacing: 1)),
              ),
              const Expanded(child: Divider()),
            ],
          ),

          const SizedBox(height: 20),

          // Manual ID input
          Form(
            key: _formKey,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _manualIdCtrl,
                    label: 'Student ID',
                    hint: 'Enter student ID',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: SizedBox(
                    height: 50,
                    child: AppButton(
                      label: 'Search',
                      icon: Icons.search_rounded,
                      isExpanded: false,
                      onPressed: _isLoading ? null : _handleManualSubmit,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Loading
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            ),

          // Error
          if (_errorMessage != null)
            _StatusBanner(
              message: _errorMessage!,
              isError: true,
            ),

          // Student data results
          if (_studentId != null && _classes != null) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.school_rounded,
                            color: AppColors.primary, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Student #$_studentId',
                                style: AppTextStyles.titleMedium),
                            Text(
                              '${_classes!.length} registered class(es)',
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.successLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('Found',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.success)),
                      ),
                    ],
                  ),
                  if (_classes!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                    Text('Registered Classes',
                        style: AppTextStyles.labelLarge
                            .copyWith(color: AppColors.textSecondary)),
                    const SizedBox(height: 10),
                    ..._classes!.asMap().entries.map((entry) {
                      final c = entry.value as Map<String, dynamic>;
                      final isExpanded = _expandedClassIndex == entry.key;
                      final attendanceHistory = c['attendance_history'] as List? ?? [];
                      final walletTxns = c['wallet_transactions'] as List? ?? [];
                      final walletBalance = _parseNum(c['wallet_balance']);
                      final classFees = _parseNum(c['class_fees']);
                      final totalPaid = _parseNum(c['total_paid']);
                      final attendanceCount = _parseNum(c['attendance_count']);
                      final totalMoneyPaidAtt = _parseNum(c['total_money_paid_attendance']);
                      final isDisappeared = (c['is_disappeared'] ?? 0) == 1;
                      final mobileEnabled = (c['mobile_app_enabled'] ?? 0) == 1;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isExpanded
                                ? AppColors.primary.withValues(alpha: 0.3)
                                : AppColors.divider,
                            width: isExpanded ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            // Class header (tappable to expand)
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() {
                                _expandedClassIndex = isExpanded ? null : entry.key;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: AppColors.accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${entry.key + 1}',
                                          style: AppTextStyles.labelLarge
                                              .copyWith(color: AppColors.accent),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            c['display_name']?.toString() ??
                                                c['subject_name']?.toString() ??
                                                'Unknown',
                                            style: AppTextStyles.titleSmall,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            c['dr_name']?.toString() ?? 'N/A',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(color: AppColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Status badges
                                    if (isDisappeared)
                                      _MiniChip(label: 'Hidden', color: AppColors.error),
                                    if (!mobileEnabled)
                                      Padding(
                                        padding: EdgeInsets.only(left: isDisappeared ? 4 : 0),
                                        child: _MiniChip(label: 'App Off', color: AppColors.warning),
                                      ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      isExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Expanded details
                            if (isExpanded) ...[
                              const Divider(height: 1, indent: 14, endIndent: 14),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Summary stats row
                                    Row(
                                      children: [
                                        Expanded(child: _StatBox(
                                          label: 'Wallet',
                                          value: '$walletBalance',
                                          icon: Icons.account_balance_wallet_outlined,
                                          color: walletBalance >= 0
                                              ? AppColors.success
                                              : AppColors.error,
                                        )),
                                        const SizedBox(width: 8),
                                        Expanded(child: _StatBox(
                                          label: 'Fees',
                                          value: '$classFees',
                                          icon: Icons.monetization_on_outlined,
                                          color: AppColors.primary,
                                        )),
                                        const SizedBox(width: 8),
                                        Expanded(child: _StatBox(
                                          label: 'Paid',
                                          value: '$totalPaid',
                                          icon: Icons.payments_outlined,
                                          color: AppColors.accent,
                                        )),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(child: _StatBox(
                                          label: 'Sessions',
                                          value: '$attendanceCount',
                                          icon: Icons.event_available_outlined,
                                          color: const Color(0xFF1565C0),
                                        )),
                                        const SizedBox(width: 8),
                                        Expanded(child: _StatBox(
                                          label: 'Att. Paid',
                                          value: '$totalMoneyPaidAtt',
                                          icon: Icons.receipt_long_outlined,
                                          color: const Color(0xFF00897B),
                                        )),
                                        const SizedBox(width: 8),
                                        Expanded(child: _StatBox(
                                          label: 'Type',
                                          value: c['class_payment_type']?.toString() ?? 'N/A',
                                          icon: Icons.category_outlined,
                                          color: const Color(0xFF6A1B9A),
                                        )),
                                      ],
                                    ),

                                    // Attendance History
                                    if (attendanceHistory.isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      Text('Attendance History (${attendanceHistory.length})',
                                          style: AppTextStyles.labelLarge
                                              .copyWith(color: AppColors.textSecondary)),
                                      const SizedBox(height: 8),
                                      ...attendanceHistory.take(10).map((att) {
                                        final a = att as Map<String, dynamic>;
                                        final confirmed = a['confirmed'] == 1 || a['confirmed'] == true;
                                        return Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border(
                                              left: BorderSide(
                                                color: confirmed
                                                    ? AppColors.success
                                                    : AppColors.warning,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      a['date']?.toString() ?? '',
                                                      style: AppTextStyles.bodySmall.copyWith(
                                                          fontWeight: FontWeight.w600),
                                                    ),
                                                    if (a['time'] != null)
                                                      Text(a['time'].toString(),
                                                          style: AppTextStyles.bodySmall.copyWith(
                                                              color: AppColors.textSecondary,
                                                              fontSize: 11)),
                                                  ],
                                                ),
                                              ),
                                              if (a['session_price'] != null)
                                                Text(
                                                  '${_parseNum(a['session_price'])} EGP',
                                                  style: AppTextStyles.bodySmall.copyWith(
                                                      color: AppColors.primary,
                                                      fontWeight: FontWeight.w600),
                                                ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                confirmed
                                                    ? Icons.check_circle_rounded
                                                    : Icons.pending_rounded,
                                                size: 16,
                                                color: confirmed
                                                    ? AppColors.success
                                                    : AppColors.warning,
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                      if (attendanceHistory.length > 10)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            '+ ${attendanceHistory.length - 10} more',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(color: AppColors.textSecondary),
                                          ),
                                        ),
                                    ],

                                    // Wallet Transactions
                                    if (walletTxns.isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      Text('Wallet Transactions (${walletTxns.length})',
                                          style: AppTextStyles.labelLarge
                                              .copyWith(color: AppColors.textSecondary)),
                                      const SizedBox(height: 8),
                                      ...walletTxns.take(10).map((tx) {
                                        final t = tx as Map<String, dynamic>;
                                        final plus = _parseNum(t['plus']);
                                        final minus = _parseNum(t['minus']);
                                        final isCredit = plus > 0;
                                        return Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border(
                                              left: BorderSide(
                                                color: isCredit
                                                    ? AppColors.success
                                                    : AppColors.error,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      t['source']?.toString() ?? 'Unknown',
                                                      style: AppTextStyles.bodySmall.copyWith(
                                                          fontWeight: FontWeight.w600),
                                                    ),
                                                    if (t['transaction_date'] != null)
                                                      Text(t['transaction_date'].toString(),
                                                          style: AppTextStyles.bodySmall.copyWith(
                                                              color: AppColors.textSecondary,
                                                              fontSize: 11)),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                isCredit ? '+$plus' : '-$minus',
                                                style: AppTextStyles.titleSmall.copyWith(
                                                  color: isCredit
                                                      ? AppColors.success
                                                      : AppColors.error,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                      if (walletTxns.length > 10)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            '+ ${walletTxns.length - 10} more',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(color: AppColors.textSecondary),
                                          ),
                                        ),
                                    ],

                                    if (attendanceHistory.isEmpty && walletTxns.isEmpty) ...[
                                      const SizedBox(height: 12),
                                      Center(
                                        child: Text('No transactions',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(color: AppColors.textSecondary)),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                  if (_classes!.isEmpty) ...[
                    const SizedBox(height: 20),
                    Center(
                      child: Column(
                        children: [
                          Icon(Icons.class_outlined,
                              size: 40,
                              color: AppColors.textSecondary.withValues(alpha: 0.4)),
                          const SizedBox(height: 8),
                          Text('No registered classes',
                              style: AppTextStyles.bodyMedium
                                  .copyWith(color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAGE 2: Confirm Attendance (Validate → Review → Confirm)
// ─────────────────────────────────────────────────────────────────────────────
class _ConfirmAttendancePage extends ConsumerStatefulWidget {
  // ignore: prefer_const_constructors_in_immutables
  _ConfirmAttendancePage({super.key});

  @override
  ConsumerState<_ConfirmAttendancePage> createState() =>
      _ConfirmAttendancePageState();
}

class _ConfirmAttendancePageState
    extends ConsumerState<_ConfirmAttendancePage> {
  final _manualIdCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isConfirming = false;
  String? _errorMessage;

  // Validation result
  Map<String, dynamic>? _validationData;
  String? _currentRequestId;

  @override
  void dispose() {
    _manualIdCtrl.dispose();
    super.dispose();
  }

  // ─── QR Scan ─────────────────────────────────────────────
  Future<void> _scanAttendanceQR() async {
    final scannedValue = await Navigator.push<String>(
      context,
      MaterialPageRoute(
          builder: (_) => const _QRScannerPage(title: 'Scan Attendance QR')),
    );
    if (scannedValue != null && scannedValue.isNotEmpty && mounted) {
      _manualIdCtrl.text = scannedValue;
      await _validateAttendance(scannedValue);
    }
  }

  Future<void> _handleManualSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _validateAttendance(_manualIdCtrl.text.trim());
  }

  // ─── Step 1: Validate ────────────────────────────────────
  Future<void> _validateAttendance(String requestId) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _validationData = null;
      _currentRequestId = requestId;
    });
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final result = await repo.validateAttendance(requestId: requestId);
      if (!mounted) return;

      if (result.success && result.data != null) {
        debugPrint('═══════════════════════════════════════════════════');
        debugPrint('[ValidateAttendance] FULL RESPONSE DATA:');
        result.data!.forEach((key, value) {
          debugPrint('  [$key] = $value (${value.runtimeType})');
          if (value is Map) {
            value.forEach((k2, v2) {
              debugPrint('    [$key.$k2] = $v2 (${v2.runtimeType})');
            });
          }
        });
        debugPrint('═══════════════════════════════════════════════════');
        setState(() => _validationData = result.data);
      } else {
        final reason = result.reason ??
            result.data?['reason']?.toString() ??
            result.message ??
            'Validation failed';
        setState(() => _errorMessage = reason);
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── Step 2: Confirm ─────────────────────────────────────
  Future<void> _confirmAttendance() async {
    if (_currentRequestId == null) return;
    setState(() {
      _isConfirming = true;
      _errorMessage = null;
    });
    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(internalSystemRepositoryProvider);
      final result = await repo.confirmAttendance(
        requestId: _currentRequestId!,
        username: appState.internalUsername,
      );
      if (!mounted) return;

      final reason = result.reason ??
          result.data?['reason']?.toString() ??
          result.message ??
          '';

      if (result.success) {
        // Notify the student in real-time so their receipt page can celebrate
        try {
          final studentId = (_validationData?['student_id'] is num)
              ? (_validationData!['student_id'] as num).toInt()
              : int.tryParse(_validationData?['student_id']?.toString() ?? '');
          final subject = _validationData?['display_name']?.toString() ??
              _validationData?['subject']?.toString() ??
              '';
          if (studentId != null) {
            await FirebaseFirestore.instance.collection('notification').doc().set({
              'student_id': studentId,
              'class_id': _validationData?['class_id'],
              'subject': subject,
              'source': 'Attendance',
              'read': false,
              'title': 'Attendance Confirmed',
              'content': 'Your attendance for $subject has been confirmed.',
              'time': FieldValue.serverTimestamp(),
            });
          }
        } catch (_) {}

        _showResultSnackBar(
          reason.isNotEmpty ? reason : 'Attendance confirmed successfully',
          isError: false,
        );
        // Reset to scan/entry view
        setState(() {
          _validationData = null;
          _currentRequestId = null;
          _manualIdCtrl.clear();
        });
      } else {
        setState(() => _errorMessage =
            reason.isNotEmpty ? reason : 'Failed to confirm attendance');
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Error: $e');
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  void _showResultSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _resetToScanView() {
    setState(() {
      _validationData = null;
      _currentRequestId = null;
      _errorMessage = null;
    });
  }

  /// Called by parent AppBar back button. Returns true if handled (was in review mode).
  bool handleBack() {
    if (_validationData != null) {
      _resetToScanView();
      return true;
    }
    return false;
  }

  // ─── Build ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // If we have validation data, show the review page
    if (_validationData != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _resetToScanView();
        },
        child: _buildValidationReview(),
      );
    }
    // Otherwise show scan/entry view
    return _buildScanEntryView();
  }

  // ─── Scan / Entry View ───────────────────────────────────
  Widget _buildScanEntryView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HeroScanCard(
            icon: Icons.qr_code_scanner_rounded,
            title: 'Scan Attendance',
            subtitle: 'Scan the QR code from student\'s receipt',
            onTap: _isLoading ? null : _scanAttendanceQR,
            gradientColors: const [Color(0xFFC9A84C), Color(0xFFA88A30)],
            iconColor: Colors.white,
            large: true,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('OR ENTER MANUALLY',
                    style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary, letterSpacing: 1)),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Manual Entry', style: AppTextStyles.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Format: attendanceId__studentId',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _manualIdCtrl,
                    label: 'Request ID',
                    hint: 'e.g. 1234__567',
                    prefixIcon: const Icon(
                        Icons.confirmation_number_outlined,
                        size: 20),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Please enter a request ID';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Validate Attendance',
                    onPressed: _isLoading ? null : _handleManualSubmit,
                    isLoading: _isLoading,
                    variant: AppButtonVariant.primary,
                    isExpanded: true,
                  ),
                ],
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 20),
            _StatusBanner(message: _errorMessage!, isError: true),
          ],
        ],
      ),
    );
  }

  // ─── Validation Review Page ──────────────────────────────
  Widget _buildValidationReview() {
    final data = _validationData!;

    // Top-level identifiers
    final attendanceRequestId = data['attendance_request_id']?.toString() ?? '—';

    // Nested sections from new schema
    final request = data['request'] as Map<String, dynamic>? ?? {};
    final student = data['student'] as Map<String, dynamic>? ?? {};
    final classInfo = data['class_info'] as Map<String, dynamic>? ?? {};
    final registration = data['registration'] as Map<String, dynamic>? ?? {};
    final financial = data['financial'] as Map<String, dynamic>? ?? {};
    final paymentMethod = data['payment_method'] as Map<String, dynamic>? ?? {};
    final priceBreakdown = data['price_breakdown'] as Map<String, dynamic>? ?? {};
    final appointment = data['appointment'] as Map<String, dynamic>?;
    final today = data['today'] as Map<String, dynamic>? ?? {};
    final attendanceHistory = data['attendance_history'] as List? ?? [];
    final financeEntries = data['finance_entries'] as List? ?? [];

    final attendanceStatus = appointment?['attendance_status']?.toString();
    final attendanceCount = data['attendance_count'];
    final todayExists = today['attendance_exists'] == true;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Back button
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _isConfirming ? null : _resetToScanView,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Back'),
            ),
          ),
          const SizedBox(height: 8),

          // Today duplicate warning
          if (todayExists) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Attendance already recorded today (ID: ${today['attendance_id'] ?? '—'})',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Student Card
          _buildSectionCard(
            icon: Icons.person_rounded,
            title: 'Student Information',
            color: AppColors.primary,
            children: [
              _infoRow('Name', student['student_name']?.toString() ?? '—'),
              _infoRow('Student ID', student['student_id']?.toString() ?? '—'),
              _infoRow('Mobile', student['student_mobile']?.toString() ?? '—'),
              _infoRow('Parent Mobile', student['parent_mobile']?.toString() ?? '—'),
              _infoRow('School', student['school']?.toString() ?? '—'),
              _infoRow('Email', student['student_email']?.toString() ?? '—'),
            ],
          ),
          const SizedBox(height: 16),

          // Class Info Card
          _buildSectionCard(
            icon: Icons.class_rounded,
            title: 'Class Information',
            color: const Color(0xFF2196F3),
            children: [
              _infoRow('Subject', classInfo['display_name']?.toString() ?? classInfo['name_subject']?.toString() ?? '—'),
              _infoRow('Instructor', classInfo['instructor_name']?.toString() ?? classInfo['dr_name']?.toString() ?? '—'),
              _infoRow('Class Group', registration['class_group']?.toString() ?? request['class_group']?.toString() ?? '—'),
              _infoRow('Educational System', classInfo['educational_system']?.toString() ?? '—'),
              _infoRow('Payment Type', financial['payment_type']?.toString() ?? classInfo['payment_type']?.toString() ?? '—'),
              _infoRow('Course Fees', '${classInfo['budget'] ?? '—'} EGP'),
              if (attendanceCount != null)
                _infoRow('Attendance Count', '$attendanceCount'),
            ],
          ),
          const SizedBox(height: 16),

          // Request Details Card
          _buildSectionCard(
            icon: Icons.receipt_long_rounded,
            title: 'Request Details',
            color: const Color(0xFF9C27B0),
            children: [
              _infoRow('Request ID', attendanceRequestId),
              _infoRow('Request Date', request['request_date']?.toString() ?? '—'),
              _infoRow('Money Paid', '${request['money_paid'] ?? financial['this_request_payment'] ?? 0} EGP'),
              _infoRow('Added By', request['added_by']?.toString() ?? '—'),
              if (request['approved_by']?.toString().isNotEmpty == true)
                _infoRow('Approved By', request['approved_by'].toString()),
              if (request['approved_date']?.toString().isNotEmpty == true)
                _infoRow('Approved Date', request['approved_date'].toString()),
              if (request['notes']?.toString().isNotEmpty == true)
                _infoRow('Notes', request['notes'].toString()),
            ],
          ),
          const SizedBox(height: 16),

          // Financial Information
          _buildSectionCard(
            icon: Icons.account_balance_wallet_rounded,
            title: 'Financial Summary',
            color: AppColors.accent,
            children: [
              _financialRow('Class Fees', '${financial['class_fees'] ?? 0} EGP'),
              const SizedBox(height: 4),
              _financialRow('Total Paid', '${financial['total_paid'] ?? 0} EGP'),
              const SizedBox(height: 4),
              if ((financial['refund_amount'] ?? 0) != 0) ...[
                _financialRow('Refund', '${financial['refund_amount'] ?? 0} EGP'),
                const SizedBox(height: 4),
              ],
              _financialRow('Remaining', '${financial['remaining'] ?? 0} EGP'),
              const Divider(height: 16),
              _financialRow('Wallet Balance', '${financial['wallet_balance'] ?? 0} EGP'),
              const SizedBox(height: 4),
              _financialRow('This Request', '${financial['this_request_payment'] ?? 0} EGP'),
            ],
          ),
          const SizedBox(height: 16),

          // Price Breakdown (session-based detail)
          if (priceBreakdown.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.calculate_rounded,
              title: 'Price Breakdown',
              color: const Color(0xFF00897B),
              children: [
                if ((priceBreakdown['session_count'] ?? 0) > 0) ...[
                  _financialRow('Session Price', '${priceBreakdown['session_price'] ?? 0} EGP'),
                  const SizedBox(height: 4),
                  _financialRow('Session Count', '${priceBreakdown['session_count'] ?? 0}'),
                  const SizedBox(height: 4),
                  _financialRow('Session Total', '${priceBreakdown['session_total'] ?? 0} EGP'),
                  const SizedBox(height: 4),
                ],
                if ((priceBreakdown['mock_count'] ?? 0) > 0) ...[
                  _financialRow('Mock Price', '${priceBreakdown['mock_price'] ?? 0} EGP'),
                  const SizedBox(height: 4),
                  _financialRow('Mock Count', '${priceBreakdown['mock_count'] ?? 0}'),
                  const SizedBox(height: 4),
                  _financialRow('Mock Total', '${priceBreakdown['mock_total'] ?? 0} EGP'),
                  const SizedBox(height: 4),
                ],
                if ((priceBreakdown['record_count'] ?? 0) > 0) ...[
                  _financialRow('Record Price', '${priceBreakdown['record_price'] ?? 0} EGP'),
                  const SizedBox(height: 4),
                  _financialRow('Record Count', '${priceBreakdown['record_count'] ?? 0}'),
                  const SizedBox(height: 4),
                  _financialRow('Record Total', '${priceBreakdown['record_total'] ?? 0} EGP'),
                ],
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Payment Method
          if (paymentMethod.isNotEmpty)
            _buildSectionCard(
              icon: Icons.payment_rounded,
              title: 'Payment Method',
              color: const Color(0xFF5C6BC0),
              children: [
                _infoRow('Method', paymentMethod['payment_name']?.toString() ?? '—'),
                _infoRow('Type', paymentMethod['payment_type']?.toString() ?? '—'),
                _infoRow('Currency', paymentMethod['currency']?.toString() ?? 'EGP'),
              ],
            ),
          if (paymentMethod.isNotEmpty) const SizedBox(height: 16),

          // Appointment Card
          if (appointment != null) ...[
            _buildSectionCard(
              icon: Icons.schedule_rounded,
              title: 'Appointment',
              color: attendanceStatus == 'active'
                  ? AppColors.success
                  : attendanceStatus == 'upcoming'
                      ? AppColors.accent
                      : AppColors.error,
              children: [
                _infoRow('Date', appointment['appointment_date']?.toString() ?? '—'),
                _infoRow('Time', '${appointment['start_time'] ?? '—'} – ${appointment['end_time'] ?? '—'}'),
                _infoRow('Room', appointment['room']?.toString() ?? '—'),
                _infoRow('Group', appointment['class_group']?.toString() ?? '—'),
                _infoRow('Status', attendanceStatus ?? '—'),
                if (appointment['temp_session_price'] != null)
                  _infoRow('Temp Price', '${appointment['temp_session_price']} EGP'),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Finance Entries
          if (financeEntries.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.account_balance_rounded,
              title: 'Finance Entries',
              color: const Color(0xFF6D4C41),
              children: [
                for (final entry in financeEntries) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        (entry as Map)['finance_approval_flag'] == true
                            ? Icons.check_circle_outline
                            : Icons.pending_outlined,
                        size: 16,
                        color: entry['finance_approval_flag'] == true
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry['title']?.toString() ?? '—',
                              style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${entry['plus'] ?? 0} EGP in • ${entry['minus'] ?? 0} EGP out  —  ${entry['payment_method'] ?? ''} (${entry['approval_status'] ?? ''})',
                              style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Attendance History (last few)
          if (attendanceHistory.isNotEmpty) ...[
            _buildSectionCard(
              icon: Icons.history_rounded,
              title: 'Recent Attendance (${attendanceHistory.length})',
              color: const Color(0xFF546E7A),
              children: [
                for (final h in attendanceHistory.take(5)) ...[
                  Row(
                    children: [
                      Icon(
                        (h as Map)['confirmed'] == 1 ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 14,
                        color: h['confirmed'] == 1 ? AppColors.success : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${h['date'] ?? '—'}  ${h['time'] ?? ''}',
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                      Text(
                        '${h['actual_money_paid'] ?? 0} EGP',
                        style: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Status Badge
          if (attendanceStatus != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: attendanceStatus == 'active'
                    ? AppColors.success.withValues(alpha: 0.1)
                    : attendanceStatus == 'upcoming'
                        ? AppColors.accent.withValues(alpha: 0.1)
                        : AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: attendanceStatus == 'active'
                      ? AppColors.success.withValues(alpha: 0.3)
                      : attendanceStatus == 'upcoming'
                          ? AppColors.accent.withValues(alpha: 0.3)
                          : AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    attendanceStatus == 'active'
                        ? Icons.check_circle_rounded
                        : attendanceStatus == 'upcoming'
                            ? Icons.access_time_rounded
                            : Icons.history_rounded,
                    color: attendanceStatus == 'active'
                        ? AppColors.success
                        : attendanceStatus == 'upcoming'
                            ? AppColors.accent
                            : AppColors.error,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      attendanceStatus == 'active'
                          ? 'Within attendance window — ready to confirm'
                          : attendanceStatus == 'upcoming'
                              ? 'Appointment has not started yet'
                              : 'Attendance window has passed',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: attendanceStatus == 'active'
                            ? AppColors.success
                            : attendanceStatus == 'upcoming'
                                ? AppColors.accent
                                : AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            _StatusBanner(message: _errorMessage!, isError: true),
          ],

          const SizedBox(height: 24),

          // Confirm Button
          AppButton(
            label: 'Confirm Attendance',
            onPressed: _isConfirming ? null : _confirmAttendance,
            isLoading: _isConfirming,
            variant: AppButtonVariant.primary,
            isExpanded: true,
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─── Helpers ─────────────────────────────────────────────
  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required Color color,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: AppTextStyles.titleSmall
                      .copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          // Body
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _financialRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          Text(
            value,
            style: AppTextStyles.titleSmall
                .copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared: Hero scan card — prominent action card at top of pages
// ─────────────────────────────────────────────────────────────────────────────
class _HeroScanCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final List<Color> gradientColors;
  final Color iconColor;
  final bool large;

  const _HeroScanCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.gradientColors,
    this.iconColor = Colors.white,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(large ? 28 : 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Container(
                width: large ? 72 : 60,
                height: large ? 72 : 60,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: large ? 36 : 30),
              ),
              SizedBox(height: large ? 16 : 12),
              Text(
                title,
                style: AppTextStyles.titleLarge.copyWith(
                  color: Colors.white,
                  fontSize: large ? 22 : 18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: AppTextStyles.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: large ? 16 : 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.camera_alt_rounded,
                        color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Text('Tap to Scan',
                        style: AppTextStyles.labelLarge
                            .copyWith(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helper: parse numeric values that may be int, double, or String
// ─────────────────────────────────────────────────────────────────────────────
int _parseNum(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is double) return value.toInt();
  return int.tryParse(value.toString()) ?? 0;
}

// ─────────────────────────────────────────────────────────────────────────────
// Mini chip for status badges (Hidden, App Off)
// ─────────────────────────────────────────────────────────────────────────────
class _MiniChip extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: AppTextStyles.labelSmall
              .copyWith(color: color, fontSize: 9, fontWeight: FontWeight.w600)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stat box for class summary numbers
// ─────────────────────────────────────────────────────────────────────────────
class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Text(value,
              style: AppTextStyles.titleSmall
                  .copyWith(color: color, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary, fontSize: 10)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared: Status banner for success/error results
// ─────────────────────────────────────────────────────────────────────────────
class _StatusBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _StatusBanner({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isError ? AppColors.errorLight : AppColors.successLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isError ? AppColors.error : AppColors.success,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (isError ? AppColors.error : AppColors.success)
                  .withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isError ? Icons.error_outline : Icons.check_circle_rounded,
              color: isError ? AppColors.error : AppColors.success,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(
                color: isError ? AppColors.error : AppColors.success,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// QR Scanner Page — full-screen camera scanner
// ─────────────────────────────────────────────────────────────────────────────
class _QRScannerPage extends StatefulWidget {
  final String title;
  const _QRScannerPage({required this.title});

  @override
  State<_QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<_QRScannerPage> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
  );
  bool _hasScanned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on_rounded),
            onPressed: () => _controller.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch_rounded),
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              if (_hasScanned) return;
              final barcode = capture.barcodes.firstOrNull;
              if (barcode?.rawValue != null) {
                _hasScanned = true;
                HapticFeedback.mediumImpact();
                Navigator.pop(context, barcode!.rawValue);
              }
            },
          ),
          // Overlay with scan area indicator
          Center(
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.accent, width: 3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          // Bottom instruction
          Positioned(
            bottom: 60,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  'Align the QR code within the frame',
                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
