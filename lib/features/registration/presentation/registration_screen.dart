import 'dart:async';

import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:intl/intl.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/class_model.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/class_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../core/constants/app_constants.dart';
import '../../../firebase/firestore/collections.dart';
import '../../classes/data/classes_repository.dart';
import '../data/registration_repository.dart';

/// Registration screen — 2 tabs: Browse (search + filter) + Your Requests (status + cancel)
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() =>
      _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();

  // Browse tab
  List<ClassModel> _openedClasses = [];
  bool _loadingBrowse = true;

  // Center / Online toggle for Browse tab
  bool _showOnlineClasses = false;

  // Requests tab
  List<ClassModel> _requestClasses = [];
  bool _loadingRequests = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    _loadBrowse();
    _loadRequests();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final search = _searchController.text.trim();
    if (_tabController.index == 0) {
      _loadBrowse(search: search);
    } else {
      _loadRequests(search: search);
    }
  }

  Future<void> _loadBrowse({String search = ''}) async {
    if (!mounted) return;
    setState(() => _loadingBrowse = true);

    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(registrationRepositoryProvider);

      final effectiveSearch = search.trim().isEmpty ? 'EMPTY' : search.trim();
      final result = await repo.getOpenedRegistrations(
        educationalSystem: appState.educationalsystem,
        search: effectiveSearch,
        studentId: appState.studentID,
      );

      debugPrint('[RegScreen] browse success=${result.success}, count=${result.data?.length}, msg=${result.message}');

      if (mounted) {
        setState(() {
          _openedClasses = result.data ?? [];
          _loadingBrowse = false;
        });
      }
    } catch (e, st) {
      debugPrint('[RegScreen] browse ERROR: $e\n$st');
      if (mounted) setState(() => _loadingBrowse = false);
    }
  }

  Future<void> _loadRequests({String search = ''}) async {
    if (!mounted) return;
    setState(() => _loadingRequests = true);

    try {
      final appState = ref.read(appStateProvider);
      final repo = ref.read(registrationRepositoryProvider);

      final effectiveSearch = search.trim().isEmpty ? 'EMPTY' : search.trim();
      final result = await repo.getRequestStatus(
        educationalSystem: appState.educationalsystem,
        search: effectiveSearch,
        studentId: appState.studentID,
      );

      debugPrint('[RegScreen] requests success=${result.success}, count=${result.data?.length}, msg=${result.message}');

      if (mounted) {
        setState(() {
          _requestClasses = result.data ?? [];
          _loadingRequests = false;
        });
      }
    } catch (e, st) {
      debugPrint('[RegScreen] requests ERROR: $e\n$st');
      if (mounted) setState(() => _loadingRequests = false);
    }
  }

  void _onSearchChanged(String value) {
    EasyDebounce.debounce(
      'registration-search',
      const Duration(milliseconds: 400),
      () {
        final search = value.trim().isEmpty ? 'EMPTY' : value.trim();
        if (_tabController.index == 0) {
          _loadBrowse(search: search);
        } else {
          _loadRequests(search: search);
        }
      },
    );
  }

  /// Show bottom sheet with class details, group dropdown, and "Proceed" button
  void _showRegistrationBottomSheet(ClassModel cls) async {
    String? selectedGroup;
    List<String> groups = [];

    // Load class groups from API
    try {
      final classesRepo = ref.read(classesRepositoryProvider);
      final result = await classesRepo.getClassGroup(classId: cls.classId);
      if (result.success && result.data != null) {
        groups = (result.data as List)
            .map((e) => e['class_group']?.toString() ?? '')
            .where((g) => g.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    if (groups.isNotEmpty) selectedGroup = groups.first;

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final bottomPadding = MediaQuery.of(ctx).padding.bottom;
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.75,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    24,
                    24,
                    24,
                    bottomInset + bottomPadding + 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Scrollable content area
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cls.effectiveDisplayName,
                                style: AppTextStyles.titleLarge
                                    .copyWith(color: AppColors.primary)),
                            const SizedBox(height: 4),
                            Text('Dr. ${cls.drName}',
                                style: AppTextStyles.bodyMedium
                                    .copyWith(color: AppColors.textSecondary)),
                            const SizedBox(height: 12),
                            // Payment type badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: cls.paymentType.toLowerCase() == 'session'
                                    ? AppColors.info.withValues(alpha: 0.1)
                                    : AppColors.accent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Payment Per: ${cls.paymentType.isNotEmpty ? cls.paymentType[0].toUpperCase() + cls.paymentType.substring(1) : 'N/A'}',
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: cls.paymentType.toLowerCase() == 'session'
                                      ? AppColors.info
                                      : AppColors.accentDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('Fees: ${cls.budget} EGP  |  Min: ${cls.minClassFees} EGP',
                                style: AppTextStyles.bodyMedium),
                            if (cls.details.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.textHint.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Details',
                                        style: AppTextStyles.labelSmall.copyWith(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        )),
                                    const SizedBox(height: 4),
                                    Text(cls.details,
                                        style: AppTextStyles.bodySmall.copyWith(
                                          color: AppColors.textPrimary,
                                        )),
                                  ],
                                ),
                              ),
                            ],
                            if (cls.extraDetails.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(cls.extraDetails,
                                  style: AppTextStyles.bodySmall
                                      .copyWith(color: AppColors.textSecondary)),
                            ],
                            if (groups.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                value: selectedGroup,
                                decoration: InputDecoration(
                                  labelText: 'Class Group',
                                  prefixIcon: const Icon(Icons.group_outlined),
                                  filled: true,
                                  fillColor: AppColors.surface,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: AppColors.textHint),
                                  ),
                                ),
                                items: groups
                                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                                    .toList(),
                                onChanged: (val) {
                                  setSheetState(() => selectedGroup = val);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Button always visible at bottom
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          // Navigate with classGroup set
                          final updatedCls = cls.copyWith(
                            classGroup: selectedGroup ?? '',
                          );
                          context.push(RouteNames.registerationRequest,
                              extra: updatedCls);
                        },
                        child: const Text('Proceed to Register'),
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
  }

  Future<void> _cancelRequest(ClassModel cls) async {
    // PRD: use pendingRegisterationId, not classId
    final pendingId = cls.pendingRegisterationId;

    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Cancel Request',
      message: 'Are you sure you want to cancel this registration request?',
      confirmLabel: 'Cancel Request',
      isDestructive: true,
    );

    if (confirmed != true) return;

    try {
      final repo = ref.read(registrationRepositoryProvider);
      final result = await repo.cancelRequest(
        pendingRegistrationId: pendingId,
      );

      if (mounted) {
        if (result.success) {
          // Track cancel registration activity
          try {
            final appState = ref.read(appStateProvider);
            await FirestoreCollections.recordActivity(
              studentId: appState.studentID,
              studentName: appState.studentName,
              studentMobile: appState.studentMobile,
              activity: AppConstants.activityCancelRegistration,
              classId: cls.classId,
              subject: cls.effectiveDisplayName,
              details: result.message ?? 'Cancelled',
            );
          } catch (_) {}

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Request cancelled successfully'),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
          _loadRequests();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.message ?? 'Failed to cancel'),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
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
    }
  }

  @override
  void dispose() {
    EasyDebounce.cancel('registration-search');
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Registration'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: AppTextStyles.labelLarge.copyWith(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
          unselectedLabelStyle: AppTextStyles.labelLarge.copyWith(
            fontWeight: FontWeight.w400,
            color: Colors.white60,
          ),
          tabs: const [
            Tab(text: 'Browse'),
            Tab(text: 'Your Requests'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt_rounded),
            tooltip: 'Attendance Requests',
            onPressed: () => context.push(RouteNames.attendanceRequestList),
          ),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: 'Search classes...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.surface,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildBrowseTab(),
                _buildRequestsTab(),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  /// Filter classes into Center or Online based on display name
  List<ClassModel> get _filteredBrowseClasses {
    return _openedClasses.where((cls) {
      final name = cls.effectiveDisplayName.toLowerCase();
      final isOnline = name.contains('online');
      return _showOnlineClasses ? isOnline : !isOnline;
    }).toList();
  }

  Widget _buildBrowseTab() {
    if (_loadingBrowse) return _buildSkeleton();
    if (_openedClasses.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadBrowse(search: _searchController.text.trim()),
        color: AppColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Center(
              child: EmptyState(
                icon: Icons.school_outlined,
                title: 'No Classes Available',
                subtitle: 'Pull down to refresh',
              ),
            ),
          ],
        ),
      );
    }

    final filtered = _filteredBrowseClasses;

    return RefreshIndicator(
      onRefresh: () => _loadBrowse(search: _searchController.text.trim()),
      color: AppColors.primary,
      child: Column(
        children: [
          // Center / Online toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showOnlineClasses = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_showOnlineClasses
                            ? AppColors.primary
                            : AppColors.surface,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(12),
                        ),
                        border: Border.all(
                          color: !_showOnlineClasses
                              ? AppColors.primary
                              : AppColors.divider,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.location_city_rounded,
                            size: 18,
                            color: !_showOnlineClasses
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Center',
                            style: AppTextStyles.labelLarge.copyWith(
                              color: !_showOnlineClasses
                                  ? Colors.white
                                  : AppColors.textSecondary,
                              fontWeight: !_showOnlineClasses
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showOnlineClasses = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _showOnlineClasses
                            ? AppColors.primary
                            : AppColors.surface,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(12),
                        ),
                        border: Border.all(
                          color: _showOnlineClasses
                              ? AppColors.primary
                              : AppColors.divider,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.wifi_rounded,
                            size: 18,
                            color: _showOnlineClasses
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Online',
                            style: AppTextStyles.labelLarge.copyWith(
                              color: _showOnlineClasses
                                  ? Colors.white
                                  : AppColors.textSecondary,
                              fontWeight: _showOnlineClasses
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 120),
                      Center(
                        child: EmptyState(
                          icon: _showOnlineClasses
                              ? Icons.wifi_off_rounded
                              : Icons.location_off_rounded,
                          title: _showOnlineClasses
                              ? 'No Online Classes'
                              : 'No Center Classes',
                          subtitle: 'Try the other category or pull down to refresh',
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 68 + MediaQuery.of(context).padding.bottom + 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final cls = filtered[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ClassCard(
                          classData: cls,
                          onTap: () => _showRegistrationBottomSheet(cls),
                        ),
                      ).animate().fadeIn(
                            delay: Duration(milliseconds: 80 * index),
                            duration: 300.ms,
                          );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsTab() {
    if (_loadingRequests) return _buildSkeleton();
    if (_requestClasses.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadRequests(search: _searchController.text.trim()),
        color: AppColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Center(
              child: EmptyState(
                icon: Icons.assignment_outlined,
                title: 'No Requests',
                subtitle: 'Pull down to refresh',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadRequests(search: _searchController.text.trim()),
      color: AppColors.primary,
      child: ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(16, 16, 16, 68 + MediaQuery.of(context).padding.bottom + 16),
        itemCount: _requestClasses.length,
        itemBuilder: (context, index) {
          final cls = _requestClasses[index];
          return _buildRequestCard(cls, index);
        },
      ),
    );
  }

  Widget _buildRequestCard(ClassModel cls, int index) {
    final status = cls.requestStatus ?? '';
    final isPending =
        status.toLowerCase() == 'pending' || status.toLowerCase() == 'new';

    // Format request date per PRD: "E, d MMM h:mm a"
    String formattedReqDate = cls.requestDate;
    try {
      if (cls.requestDate.isNotEmpty) {
        final parsed = DateTime.parse(cls.requestDate);
        formattedReqDate = DateFormat('E, d MMM h:mm a').format(parsed);
      }
    } catch (_) {}

    String formattedApprovedDate = cls.approvedDate;
    try {
      if (cls.approvedDate.isNotEmpty &&
          status.toLowerCase() != 'pending' &&
          status.toLowerCase() != 'canceled') {
        final parsed = DateTime.parse(cls.approvedDate);
        formattedApprovedDate = DateFormat('E, d MMM h:mm a').format(parsed);
      }
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cls.effectiveDisplayName,
                      style: AppTextStyles.titleLarge.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cls.drName,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge.fromStatus(status),
            ],
          ),
          const SizedBox(height: 8),
          // PRD fields: pending_registeration_id, transaction_amount, request_date
          if (cls.pendingRegisterationId > 0)
            _buildDetailRow('Request #', '${cls.pendingRegisterationId}'),
          if (cls.transactionAmount > 0)
            _buildDetailRow('Amount', '${cls.transactionAmount} EGP'),
          if (formattedReqDate.isNotEmpty)
            _buildDetailRow('Requested', formattedReqDate),
          if (formattedApprovedDate.isNotEmpty &&
              status.toLowerCase() != 'pending' &&
              status.toLowerCase() != 'canceled')
            _buildDetailRow('Response Time', formattedApprovedDate),
          if (isPending) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () => _cancelRequest(cls),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('Cancel Request'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                ),
              ),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 80 * index),
          duration: 300.ms,
        );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value,
                style: AppTextStyles.bodySmall
                    .copyWith(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: SkeletonLoader(
        itemCount: 5,
        itemHeight: 140,
        isCard: true,
      ),
    );
  }
}
