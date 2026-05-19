import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../firebase/firestore/collections.dart';
import '../../../shared/models/class_model.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/class_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../firebase/auth/firebase_auth_manager.dart';
import '../../../firebase/messaging/push_notification_service.dart';
import '../../../shared/widgets/celebration_overlay.dart';
import '../../../shared/widgets/no_internet_banner.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../data/home_repository.dart';
import '../../attendance/data/attendance_repository.dart';

/// Main Home Dashboard — shows registered classes and attendance classes
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<ClassModel> _registeredClasses = [];
  List<ClassModel> _attendanceClasses = [];
  /// Maps attendance class display_name → full request data map (contains request_status, attendance_request_id, etc.).
  Map<String, Map<String, dynamic>> _attendanceRequestDataMap = {};
  /// Maps attendance class display_name → recent attendance record (contains actual attendance_id).
  Map<String, Map<String, dynamic>> _recentAttendanceMap = {};
  bool _isLoading = true;
  bool _hasError = false;
  /// Tracks the classId + appointmentId currently being loaded to prevent double-taps.
  String? _loadingAttendanceKey;
  StreamSubscription<int>? _notificationCountSub;
  StreamSubscription? _notificationApprovalSub;
  bool _showCelebration = false;
  /// Tracks the last reload-provider value so we only reload on actual changes.
  int _lastReloadVersion = 0;

  /// Returns true if [remote] is a higher version than [local].
  /// Compares segments left-to-right (e.g. "1.2.0" > "1.1.9").
  bool _isVersionHigher(String remote, String local) {
    final rParts = remote.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final lParts = local.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final len = rParts.length > lParts.length ? rParts.length : lParts.length;
    for (int i = 0; i < len; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final l = i < lParts.length ? lParts[i] : 0;
      if (r > l) return true;
      if (r < l) return false;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _checkVersionAndLoad();
  }

  Future<void> _checkVersionAndLoad() async {
    // Version gate — block if Firebase has a newer required version
    try {
      final firebaseVersion = await FirestoreCollections.getAppVersion();

      if (firebaseVersion != null) {
        ref.read(appStateProvider.notifier).setFireBaseAppVersion(firebaseVersion);
        // Only block if remote version is HIGHER than local
        if (firebaseVersion != AppConstants.localAppVersion &&
            _isVersionHigher(firebaseVersion, AppConstants.localAppVersion)) {
          debugPrint('Version mismatch: local=${AppConstants.localAppVersion}, remote=$firebaseVersion');
          // PRD: sign out then show force update
          try {
            await ref.read(appStateProvider.notifier).reset();
            await FirebaseAuthManager.instance.signOut();
          } catch (_) {}
          if (mounted) {
            context.go(RouteNames.forceUpdate);
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('Version check failed: $e');
    }

    // ── User validity gate (PRD: check user is valid and exists) ──
    try {
      var currentUser = FirebaseAuthManager.instance.currentUser;

      // Auto-login self-heal: OGS session is valid (we're on Home with a
      // studentID) but Firebase has no session — happens when the original
      // sign-in failed because the Firebase password was stale. Mint a
      // custom token server-side so we can register the FCM token.
      if (currentUser == null) {
        final appState = ref.read(appStateProvider);
        if (appState.studentID > 0 && appState.studentMobile.isNotEmpty) {
          debugPrint(
            '[Auth] auto-login: no Firebase session, requesting custom token',
          );
          currentUser =
              await FirebaseAuthManager.instance.signInWithCustomTokenFromBackend(
            mobile: appState.studentMobile,
          );
        }
      }

      if (currentUser == null) {
        // Custom-token path also failed (backend down / not yet deployed).
        // Don't gate the app — log and move on.
        debugPrint('User validity: no Firebase Auth user (non-blocking)');
      } else {
        final invalid = await FirestoreCollections.isUserRecordInvalid(currentUser.uid);
        if (invalid) {
          debugPrint('User validity: Firestore record missing or all fields empty');
          try {
            await FirebaseAuthManager.instance.signOut();
            await ref.read(appStateProvider.notifier).reset();
          } catch (_) {}
          if (mounted) context.go(RouteNames.loginPage);
          return;
        }
        // Ensure this device's FCM token is registered for the logged-in
        // student (covers users who logged in before token sync was added).
        final appState = ref.read(appStateProvider);
        if (appState.studentID > 0) {
          PushNotificationService.instance.syncFcmTokenToFirestore(
            uid: currentUser.uid,
            studentId: appState.studentID,
            mobile: appState.studentMobile,
          );
        }
      }
    } catch (e) {
      debugPrint('User validity check error: $e');
      // Don't block the app on check failure
    }

    // Start real-time notification count listener
    _startNotificationCountStream();
    // Listen for "approved" attendance notifications → celebration + reload
    _startApprovalNotificationStream();

    await _loadData();
  }

  void _startNotificationCountStream() {
    final appState = ref.read(appStateProvider);
    _notificationCountSub?.cancel();
    _notificationCountSub = FirestoreCollections.unreadNotificationCountStream(
      appState.studentID,
    ).listen(
      (count) {
        if (mounted) {
          ref.read(appStateProvider.notifier).setNotificationCount(count);
        }
      },
      onError: (_) {},
    );
  }

  /// Listen to the latest unread notification. When a new notification
  /// arrives whose content contains "approved", trigger celebration + reload.
  void _startApprovalNotificationStream() {
    final appState = ref.read(appStateProvider);
    _notificationApprovalSub?.cancel();

    // Track already-seen document IDs so we only react to *new* ones.
    Set<String>? seenDocIds;

    _notificationApprovalSub = FirestoreCollections.notificationsStream(
      appState.studentID,
      limit: 5,
    ).listen(
      (snapshot) {
        if (!mounted) return;
        final currentIds = snapshot.docs.map((d) => d.id).toSet();

        if (seenDocIds == null) {
          // First snapshot — just record the baseline; don't celebrate.
          seenDocIds = currentIds;
          return;
        }

        // New docs that weren't in the previous snapshot
        final newDocIds = currentIds.difference(seenDocIds!);
        seenDocIds = currentIds;

        if (newDocIds.isEmpty) return;

        for (final doc in snapshot.docs) {
          if (!newDocIds.contains(doc.id)) continue;
          final data = doc.data();
          final content = (data['content'] ?? '').toString().toLowerCase();
          final title = (data['title'] ?? '').toString().toLowerCase();
          // Celebrate ONLY when the attendance is actually confirmed.
          // "Approved" in OGS still means "Approved - Pending Confirmation",
          // so it is NOT a moment to fire confetti.
          final isConfirmation =
              content.contains('confirmed') || title.contains('confirmed');
          final isApprovalOnly = (content.contains('approved') ||
                  title.contains('approved')) &&
              !isConfirmation;
          if (isConfirmation) {
            _triggerCelebration();
            _loadData();
            break; // one celebration per batch is enough
          } else if (isApprovalOnly) {
            // Refresh data so the card flips to "Pending Confirmation",
            // but do NOT celebrate yet.
            _loadData();
          }
        }
      },
      onError: (_) {},
    );
  }

  void _triggerCelebration() {
    if (!mounted || _showCelebration) return;
    setState(() => _showCelebration = true);
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final appState = ref.read(appStateProvider);
      final homeRepo = ref.read(homeRepositoryProvider);
      final attendanceRepo = ref.read(attendanceRepositoryProvider);

      final results = await Future.wait([
        homeRepo.getRegisteredClasses(studentId: appState.studentID),
        homeRepo.getAttendanceClasses(studentId: appState.studentID),
        attendanceRepo.getAttendanceRequestData(studentId: appState.studentID),
        homeRepo.getRecentAttendance(studentId: appState.studentID),
      ]);

      if (!mounted) return;

      debugPrint('[HomeScreen] reg success=${results[0].success}, data=${(results[0].data as List?)?.length}');
      debugPrint('[HomeScreen] att success=${results[1].success}, data=${(results[1].data as List?)?.length}');

      // Build display_name → full request data mapping from attendance request data
      final requestDataMap = <String, Map<String, dynamic>>{};
      final requestDataResult = results[2];
      if (requestDataResult.success && requestDataResult.data != null) {
        final requests = requestDataResult.data as List<Map<String, dynamic>>;
        for (final req in requests) {
          final displayName = req['display_name']?.toString() ?? '';
          final status = req['request_status']?.toString() ?? '';
          if (displayName.isNotEmpty && status.isNotEmpty) {
            // If multiple requests exist for the same class, prioritise:
            // Pending > Approved > others (so user always sees actionable state)
            final existing = requestDataMap[displayName];
            final existingStatus = existing?['request_status']?.toString() ?? '';
            if (existing == null || _statusPriority(status) > _statusPriority(existingStatus)) {
              requestDataMap[displayName] = req;
            }
          }
        }
      }

      // Build display_name → recent attendance record mapping (for actual attendance_id)
      final recentMap = <String, Map<String, dynamic>>{};
      final recentResult = results[3];
      if (recentResult.success && recentResult.data != null) {
        final recentList = recentResult.data as List<Map<String, dynamic>>;
        for (final rec in recentList) {
          final displayName = rec['display_name']?.toString() ?? '';
          if (displayName.isNotEmpty) {
            // Keep the most recent (first) entry per display_name
            recentMap.putIfAbsent(displayName, () => rec);
          }
        }
      }

      final attendanceList = (results[1].data as List<ClassModel>?) ?? [];
      attendanceList.sort((a, b) =>
          _effectiveAttendanceOrder(a)
              .compareTo(_effectiveAttendanceOrder(b)));

      setState(() {
        _registeredClasses = (results[0].data as List<ClassModel>?) ?? [];
        _attendanceClasses = attendanceList;
        _attendanceRequestDataMap = requestDataMap;
        _recentAttendanceMap = recentMap;
        _isLoading = false;
      });
    } catch (e, st) {
      debugPrint('[HomeScreen] ERROR loading data: $e');
      debugPrint('[HomeScreen] Stack: $st');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  /// Higher = more important to show on the card
  int _statusPriority(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 2;
      case 'approved':
      case 'accepted':
        return 1;
      default:
        return 0;
    }
  }

  /// Sort order for attendance classes considering both the class-level
  /// attendance status AND the student's today_request_status.
  /// Priority: active/pending/pending_confirmation first → upcoming → passed.
  int _effectiveAttendanceOrder(ClassModel cls) {
    final reqStatus = cls.todayRequestStatus?.toLowerCase() ?? '';
    // Any active request bumps the class to the top, even if passed/upcoming
    if (reqStatus == 'pending' ||
        reqStatus == 'approved - pending confirmation' ||
        reqStatus == 'approved' ||
        reqStatus == 'accepted' ||
        reqStatus == 'confirmed') {
      return 0;
    }
    switch (cls.attendanceStatus.toLowerCase()) {
      case 'active':
        return 0;
      case 'upcoming':
        return 1;
      case 'passed':
        return 2;
      default:
        return 0; // unknown statuses treated as active
    }
  }

  void _navigateToClassDetails(ClassModel cls) {
    final appState = ref.read(appStateProvider);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final hasAttendanceToday = _attendanceClasses.any(
      (ac) =>
          ac.classId == cls.classId &&
          ac.appointmentDate == today &&
          ac.attendanceStatus.toLowerCase() == 'active',
    );

    // Find matching attendance class for today to pass appointment data
    final attendanceMatch = hasAttendanceToday
        ? _attendanceClasses.firstWhere(
            (ac) =>
                ac.classId == cls.classId &&
                ac.appointmentDate == today &&
                ac.attendanceStatus.toLowerCase() == 'active',
            orElse: () => cls,
          )
        : null;

    context.push(RouteNames.classDetails, extra: {
      'classid': cls.classId,
      'subject': cls.effectiveDisplayName,
      'studentid': appState.studentID,
      'drname': cls.drName,
      'wallet': 0, // PRD: hardcoded 0
      'paymentType': cls.paymentType,
      'classFees': cls.classFees,
      'totalPaid': cls.totalPaid,
      'remaining': cls.remaining,
      'refundAmount': cls.refundAmount,
      'noGroups': cls.noGroups,
      'showAttendanceButton': hasAttendanceToday,
      if (attendanceMatch != null) ...{
        'tempSessionPrice': attendanceMatch.tempSessionPrice,
        'appointmentClassGroup': attendanceMatch.appointmentClassGroup,
        'appointmentGroupId': attendanceMatch.appointmentGroupId,
        'appointmentId': attendanceMatch.appointmentId,
        'startTime': attendanceMatch.startTime,
        'endTime': attendanceMatch.endTime,
        'appointmentRoom': attendanceMatch.appointmentRoom,
      },
    });
  }

  /// Attendance card tap — behaviour depends on request status:
  /// • Pending → inform user there's a pending request
  /// • Approved → open receipt page with request data
  /// • No request / other → original flow (check today, fetch wallet, navigate)
  Future<void> _handleAttendanceCardTap(ClassModel cls) async {
    // Prevent double-taps: generate a unique key for this class session
    final tapKey = '${cls.classId}_${cls.appointmentId}';
    if (_loadingAttendanceKey != null) return;
    setState(() => _loadingAttendanceKey = tapKey);

    try {
      await _handleAttendanceCardTapInner(cls);
    } finally {
      if (mounted) setState(() => _loadingAttendanceKey = null);
    }
  }

  Future<void> _handleAttendanceCardTapInner(ClassModel cls) async {
    // Use today_request_status from the attendance classes API (date-specific)
    final reqData = _attendanceRequestDataMap[cls.effectiveDisplayName];
    final status = cls.todayRequestStatus?.toLowerCase();

    // ── Passed: attendance window expired (only block if no approved/confirmed request) ──
    final isApproved = status == 'approved' || status == 'accepted' || status == 'confirmed' || status == 'approved - pending confirmation';
    if (cls.attendanceStatus.toLowerCase() == 'passed' && !isApproved) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('This class has passed the attendance window'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF757575),
          ),
        );
      }
      return;
    }

    // ── Upcoming: attendance window not yet open ──
    if (cls.attendanceStatus.toLowerCase() == 'upcoming') {
      if (mounted) {
        final timeInfo = cls.startTime.isNotEmpty ? ' at ${cls.startTime}' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Attendance opens$timeInfo — not available yet'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF0277BD),
          ),
        );
      }
      return;
    }

    // ── Pending: just inform ──
    if (status == 'pending') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('You already have a pending attendance request for this class'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.warning,
          ),
        );
      }
      return;
    }

    // ── Approved / Confirmed / Approved - Pending Confirmation: open receipt / transaction screen ──
    if (status == 'approved' || status == 'accepted' || status == 'confirmed' || status == 'approved - pending confirmation') {
      // Use recent attendance record (has actual attendance_id) if available
      final recentRec = _recentAttendanceMap[cls.effectiveDisplayName];

      // Determine receipt type and record id.
      // IMPORTANT: while the request is still in "Approved - Pending Confirmation",
      // always open the attendance_request receipt — the attendance row may exist
      // already (created on approval) but its own status is "Confirmed", which
      // misleads the user into thinking the attendance itself is confirmed.
      final isPendingConfirmation = status == 'approved - pending confirmation';
      final hasAttendance = recentRec?['attendance_id'] != null && recentRec?['attendance_id'] != 0;
      final useAttendanceReceipt = hasAttendance && !isPendingConfirmation;
      final receiptType = useAttendanceReceipt ? 'attendance' : 'attendance_request';
      final recordId = useAttendanceReceipt
          ? recentRec!['attendance_id'] as int
          : (reqData?['attendance_request_id'] as int? ?? 0);

      if (mounted) {
        context.push(RouteNames.universalReceipt, extra: {
          'receiptType': receiptType,
          'recordId': recordId,
        });
      }
      return;
    }

    // ── Default flow: no request or rejected ──
    final appState = ref.read(appStateProvider);

    // Double-check: re-fetch attendance classes from API and compare key data.
    // If time or price changed, reload the page and notify the user.
    try {
      final homeRepo = ref.read(homeRepositoryProvider);
      final freshResult = await homeRepo.getAttendanceClasses(
        studentId: appState.studentID,
      );
      if (freshResult.success && freshResult.data != null) {
        final freshClasses = freshResult.data as List<ClassModel>;
        final freshCls = freshClasses.cast<ClassModel?>().firstWhere(
          (c) => c!.classId == cls.classId && c.appointmentId == cls.appointmentId,
          orElse: () => null,
        );
        if (freshCls == null) {
          // Class no longer available
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('This session is no longer available. Page refreshed.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
            _loadData();
          }
          return;
        }
        // Compare key fields
        final hasChanges = freshCls.startTime != cls.startTime ||
            freshCls.endTime != cls.endTime ||
            freshCls.tempSessionPrice != cls.tempSessionPrice ||
            freshCls.classFees != cls.classFees ||
            freshCls.appointmentClassGroup != cls.appointmentClassGroup ||
            freshCls.appointmentRoom != cls.appointmentRoom ||
            freshCls.attendanceStatus != cls.attendanceStatus;
        if (hasChanges) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Session details have been updated. Page refreshed.'),
                behavior: SnackBarBehavior.floating,
                backgroundColor: AppColors.warning,
              ),
            );
            _loadData();
          }
          return;
        }
        // Use fresh data going forward
        cls = freshCls;
      }
    } catch (e) {
      debugPrint('[HomeScreen] Double-check fetch failed: $e — proceeding with cached data');
    }

    // Check fresh attendance_status from the re-fetched data
    if (cls.attendanceStatus.toLowerCase() == 'passed') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This class has passed the attendance window'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF757575),
          ),
        );
        _loadData();
      }
      return;
    }
    if (cls.attendanceStatus.toLowerCase() == 'upcoming') {
      if (mounted) {
        final timeInfo = cls.startTime.isNotEmpty ? ' at ${cls.startTime}' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Attendance opens$timeInfo — not available yet'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF0277BD),
          ),
        );
        _loadData();
      }
      return;
    }

    // Within time window — proceed
    {
      // Pre-fetch wallet balance
      try {
        final homeRepo = ref.read(homeRepositoryProvider);
        final balanceResult = await homeRepo.getWalletBalance(
          studentId: appState.studentID,
          classId: cls.classId,
        );
        final walletBalance = balanceResult.data ?? 0;
        // Record check attendance activity
        try {
          await FirestoreCollections.recordActivity(
            studentId: appState.studentID,
            studentName: appState.studentName,
            studentMobile: appState.studentMobile,
            activity: AppConstants.activityCheckAttendance,
            classId: cls.classId,
            subject: cls.effectiveDisplayName,
          );
        } catch (_) {}

        if (!mounted) return;
        context.push(RouteNames.attendanceRequest, extra: {
          'classId': cls.classId,
          'studentId': appState.studentID,
          'subject': cls.effectiveDisplayName,
          'drName': cls.drName,
          'wallet': walletBalance,
          'paymentType': cls.paymentType,
          'classFees': cls.effectiveSessionPrice,
          'classFeeTotal': cls.classFees,
          'classgroup': cls.appointmentClassGroup,
          'totalPaid': cls.totalPaid,
          'remaining': cls.remaining,
          'refundAmount': cls.refundAmount,
          'noGroups': cls.noGroups,
          'appointmentClassGroup': cls.appointmentClassGroup,
          'appointmentGroupId': cls.appointmentGroupId,
          'tempSessionPrice': cls.tempSessionPrice,
          'appointmentId': cls.appointmentId,
          'startTime': cls.startTime,
          'endTime': cls.endTime,
          'appointmentRoom': cls.appointmentRoom,
        });
      } catch (_) {
        // If wallet balance fetch fails, navigate to class details instead
        _navigateToClassDetails(cls);
      }
    }
  }

  @override
  void dispose() {
    _notificationCountSub?.cancel();
    _notificationApprovalSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);

    // Watch the reload provider — when another screen increments it, reload data.
    final reloadVersion = ref.watch(homeReloadProvider);
    if (reloadVersion != _lastReloadVersion) {
      _lastReloadVersion = reloadVersion;
      // Schedule reload after the current frame to avoid calling setState during build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadData();
      });
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                // No internet banner
                const NoInternetBanner(),

                // Custom app bar
                _buildAppBar(appState),

                // Content
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadData,
                    child: _isLoading
                        ? _buildSkeleton()
                        : _hasError
                            ? _buildError()
                            : _buildContent(),
                  ),
                ),
              ],
            ),
          ),

          // Celebration confetti overlay
          if (_showCelebration)
            Positioned.fill(
              child: CelebrationOverlay(
                onComplete: () {
                  if (mounted) setState(() => _showCelebration = false);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAppBar(dynamic appState) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, Color(0xFF163D6A)],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // OGS Logo
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.6),
                width: 1.5,
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/ogshub.jpg',
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Greeting
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Welcome back,',
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white60,
                  ),
                ),
                Text(
                  appState.studentName.isNotEmpty
                      ? appState.studentName
                      : 'Student',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Recent activity
          IconButton(
            icon: const Icon(Icons.timeline_rounded, size: 22),
            color: Colors.white70,
            onPressed: () => context.push(RouteNames.recentActivity),
            tooltip: 'Recent Activity',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),

          // Notification bell with badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined, size: 22),
                color: Colors.white70,
                onPressed: () {
                  context.push(RouteNames.notifications);
                },
                tooltip: 'Notifications',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              ),
              if (appState.notificationcount > 0)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    child: Text(
                      appState.notificationcount > 99
                          ? '99+'
                          : '${appState.notificationcount}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonLoader(itemCount: 1, itemHeight: 24),
          const SizedBox(height: 16),
          const SkeletonLoader(itemCount: 3, itemHeight: 200, isCard: true),
          const SizedBox(height: 32),
          const SkeletonLoader(itemCount: 1, itemHeight: 24),
          const SizedBox(height: 16),
          const SkeletonLoader(itemCount: 3, itemHeight: 200, isCard: true),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Something went wrong',
        subtitle: 'Pull down to retry',
        action: TextButton(
          onPressed: _loadData,
          child: const Text('Retry'),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const SizedBox(height: 8),

        // My Classes section
        _buildSectionHeader(
          'My Classes',
          Icons.school_rounded,
          count: _registeredClasses.length,
        ),
        const SizedBox(height: 12),
        _registeredClasses.isEmpty
            ? _buildEmptySectionCard('No registered classes yet')
            : SizedBox(
                height: 190,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _registeredClasses.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final cls = _registeredClasses[index];
                    return SizedBox(
                      width: 280,
                      child: ClassCard(
                        classData: cls,
                        onTap: () => _navigateToClassDetails(cls),
                      ),
                    ).animate().fadeIn(
                          delay: Duration(milliseconds: 100 * index),
                          duration: 400.ms,
                        );
                  },
                ),
              ),

        const SizedBox(height: 28),

        // Attendance Classes section — filter out rejected items
        ..._buildAttendanceClassesSection(),

        const SizedBox(height: 28),

        // Quick Access — Wallet Activity + Attendance Activity, then a
        // full-width Track Your Requests card below.
        _buildSectionHeader('Quick Access', Icons.dashboard_rounded),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildQuickAccessCard(
                icon: Icons.account_balance_wallet_rounded,
                label: 'Wallet Activity',
                onTap: () => context.push(RouteNames.walletActivity),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildQuickAccessCard(
                icon: Icons.event_available_rounded,
                label: 'Attendance Activity',
                onTap: () => context.push(RouteNames.attendanceActivity),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildWideTrackRequestsCard(),

        const SizedBox(height: 28),

        // ── Browse Instructors — prominent CTA ──
        GestureDetector(
          onTap: () => context.push(RouteNames.instructors),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, Color(0xFF1A3F6F)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.people_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Browse Instructors',
                        style: AppTextStyles.titleLarge.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Find instructors and explore their classes',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.accent,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ).animate().fadeIn(duration: 400.ms),

        SizedBox(height: 68 + MediaQuery.of(context).padding.bottom + 16),
      ],
    );
  }

  List<Widget> _buildAttendanceClassesSection() {
    return [
      _buildSectionHeader(
        'Attendance Classes',
        Icons.fact_check_rounded,
        count: _attendanceClasses.length,
      ),
      const SizedBox(height: 12),
      _attendanceClasses.isEmpty
          ? _buildEmptySectionCard('No attendance classes yet')
          : SizedBox(
              height: 285,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _attendanceClasses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final cls = _attendanceClasses[index];
                  // Use today_request_status from the attendance classes API
                  // (date-specific) instead of the global attendance request data
                  final status = cls.todayRequestStatus;
                  final statusLower = status?.toLowerCase();
                  // Only show badge for Pending / Approved / Confirmed; hide for Rejected and Approved - Attendance Deleted
                  final effectiveStatus =
                      (statusLower == 'approved - attendance deleted' || statusLower == 'rejected')
                          ? null
                          : status;
                  // If the student has an active request (pending/pending_confirmation/approved/confirmed),
                  // don't show 'passed' or 'upcoming' styling — let the request color take over
                  final hasActiveRequest = statusLower == 'approved' ||
                      statusLower == 'accepted' ||
                      statusLower == 'confirmed' ||
                      statusLower == 'pending' ||
                      statusLower == 'approved - pending confirmation';
                  final classStatus = cls.attendanceStatus.toLowerCase();
                  final effectiveCls = ((classStatus == 'passed' || classStatus == 'upcoming') && hasActiveRequest)
                      ? cls.copyWith(attendanceStatus: '')
                      : cls;
                  final isLoading = _loadingAttendanceKey == '${cls.classId}_${cls.appointmentId}';
                  return SizedBox(
                    width: 280,
                    child: IgnorePointer(
                      ignoring: isLoading,
                      child: ClassCard(
                        classData: effectiveCls,
                        attendanceStatus: effectiveStatus,
                        onTap: () => _handleAttendanceCardTap(cls),
                      ),
                    ),
                  )
                      .animate().fadeIn(
                        delay: Duration(milliseconds: 100 * index),
                        duration: 400.ms,
                      )
                      .animate(
                        target: isLoading ? 1.0 : 0.0,
                      )
                      .shimmer(
                        duration: 1200.ms,
                        color: Colors.white.withValues(alpha: 0.3),
                      )
                      .rotate(
                        begin: 0,
                        end: 0.01,
                        duration: 300.ms,
                        curve: Curves.easeInOut,
                      )
                      .then()
                      .rotate(
                        begin: 0,
                        end: -0.02,
                        duration: 300.ms,
                        curve: Curves.easeInOut,
                      )
                      .then()
                      .rotate(
                        begin: 0,
                        end: 0.01,
                        duration: 300.ms,
                        curve: Curves.easeInOut,
                      );
                },
              ),
            ),
    ];
  }

  Widget _buildSectionHeader(String title, IconData icon, {int count = 0}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 10),
        Text(title, style: AppTextStyles.titleLarge),
        const SizedBox(width: 8),
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptySectionCard(String message) {
    return Container(
      height: 160,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accent.withValues(alpha: 0.08),
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.07),
                ),
                child: Icon(
                  Icons.inbox_rounded,
                  size: 24,
                  color: AppColors.primary.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pull down to refresh',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textHint,
              fontSize: 11,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildWideTrackRequestsCard() {
    return GestureDetector(
      onTap: () => context.push(RouteNames.trackRequests),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.warning.withValues(alpha: 0.14),
              AppColors.warning.withValues(alpha: 0.05),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.warning.withValues(alpha: 0.25),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.fact_check_rounded,
                color: AppColors.warning,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Track Your Requests',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Attendance · Wallet top-ups · Payments',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.warning,
              size: 22,
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildQuickAccessCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: AppTextStyles.labelLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}
