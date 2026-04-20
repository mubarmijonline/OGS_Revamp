import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/internal_system_repository.dart';

/// Internal — Registration Requests
/// View all registration requests; approve/reject with center/instructor share.
class InternalRegRequestsScreen extends ConsumerStatefulWidget {
  final int? classId;
  const InternalRegRequestsScreen({super.key, this.classId});

  @override
  ConsumerState<InternalRegRequestsScreen> createState() =>
      _InternalRegRequestsScreenState();
}

class _InternalRegRequestsScreenState
    extends ConsumerState<InternalRegRequestsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _requests = [];
  String? _error;

  bool _actionTaken = false;

  // Filters
  String _statusFilter = 'All';
  String _eduFilter = 'All';
  String _paymentTypeFilter = 'All';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  List<String> get _eduSystems {
    final systems = _requests
        .map((r) => r['educational_system']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    systems.sort();
    return systems;
  }

  List<String> get _paymentTypes {
    final types = _requests
        .map((r) => r['payment_type']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    types.sort();
    return types;
  }

  List<Map<String, dynamic>> get _filteredRequests {
    final filtered = _requests.where((req) {
      if (_statusFilter != 'All' && _statusLabel(req) != _statusFilter) return false;
      if (_eduFilter != 'All' && (req['educational_system']?.toString() ?? '') != _eduFilter) return false;
      if (_paymentTypeFilter != 'All' && (req['payment_type']?.toString() ?? '') != _paymentTypeFilter) return false;
      if (widget.classId != null && req.safeGetInt('class_id') != widget.classId) return false;
      if (_searchQuery.isNotEmpty) {
        final name = (req['student_name'] ?? '').toString().toLowerCase();
        final subject = (req['display_name'] ?? '').toString().toLowerCase();
        final q = _searchQuery.toLowerCase();
        if (!name.contains(q) && !subject.contains(q)) return false;
      }
      return true;
    }).toList();
    // Pending first, then request_date DESC
    filtered.sort((a, b) {
      final aP = _statusLabel(a) == 'Pending' ? 0 : 1;
      final bP = _statusLabel(b) == 'Pending' ? 0 : 1;
      if (aP != bP) return aP.compareTo(bP);
      final aDate = (a['request_date'] ?? '').toString();
      final bDate = (b['request_date'] ?? '').toString();
      return bDate.compareTo(aDate);
    });
    return filtered;
  }

  @override
  void initState() {
    super.initState();
    // When entering from subjects screen, auto-select Pending filter
    if (widget.classId != null) {
      _statusFilter = 'Pending';
    }
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final code = ref.read(appStateProvider).internalCode;
      final result = await repo.getRegistrationRequests(code: code);
      if (!mounted) return;
      if (result.success && result.data != null) {
        setState(() {
          _requests = result.data!
              .map((e) =>
                  e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
              .toList();
        });
      } else {
        setState(() => _error = result.message ?? 'Failed to load');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openDetail(Map<String, dynamic> req) async {
    final result = await context.push<bool>(
      RouteNames.internalRegRequestDetail,
      extra: req,
    );
    if (result == true && mounted) {
      _actionTaken = true;
      _loadRequests();
    }
  }

  String _statusLabel(Map<String, dynamic> req) {
    final approved = req['approved_flag'];
    final canceled = req['canceled_flag'];
    if (canceled == true || canceled == 1) return 'Canceled';
    if (approved == true || approved == 1) return 'Approved';
    if (approved == false || approved == 0) return 'Rejected';
    return 'Pending';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Approved':
        return AppColors.approvedText;
      case 'Rejected':
        return AppColors.rejectedText;
      case 'Canceled':
        return AppColors.cancelledText;
      default:
        return AppColors.pendingText;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRequests;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_actionTaken);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          title: Text('Registration Requests',
              style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
        ),
      body: _isLoading && _requests.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _requests.isEmpty
              ? _buildError()
              : Column(
                  children: [
                    _buildFilterBar(),
                    const Divider(height: 1),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _loadRequests,
                        child: filtered.isEmpty
                            ? _emptyList()
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) => _card(filtered[i], i),
                              ),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search by student or subject...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
              filled: true,
              fillColor: AppColors.background,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
          const SizedBox(height: 8),
          // Educational system filter
          if (_eduSystems.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All', ..._eduSystems].map((s) {
                    final selected = _eduFilter == s;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: selected ? null : Icon(Icons.school_outlined, size: 16, color: AppColors.textSecondary),
                        label: Text(s),
                        selected: selected,
                        onSelected: (_) => setState(() => _eduFilter = s),
                        selectedColor: AppColors.accent.withValues(alpha: 0.18),
                        checkmarkColor: AppColors.accent,
                        labelStyle: TextStyle(
                          color: selected ? AppColors.accent : AppColors.textPrimary,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          // Payment type filter
          if (_paymentTypes.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All', ..._paymentTypes].map((s) {
                    final selected = _paymentTypeFilter == s;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: selected ? null : Icon(Icons.payment_rounded, size: 16, color: AppColors.textSecondary),
                        label: Text(s),
                        selected: selected,
                        onSelected: (_) => setState(() => _paymentTypeFilter = s),
                        selectedColor: AppColors.primary.withValues(alpha: 0.15),
                        checkmarkColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: selected ? AppColors.primary : AppColors.textPrimary,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'Pending', 'Approved', 'Rejected'].map((s) {
                final selected = _statusFilter == s;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(s),
                    selected: selected,
                    onSelected: (_) => setState(() => _statusFilter = s),
                    selectedColor: AppColors.primary.withValues(alpha: 0.15),
                    checkmarkColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: selected ? AppColors.primary : AppColors.textPrimary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
                onPressed: _loadRequests,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry')),
          ]),
        ),
      );

  Widget _emptyList() => ListView(children: [
        SizedBox(height: MediaQuery.of(context).size.height * .3),
        Center(
          child: Text('No registration requests',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
        ),
      ]);

  Widget _card(Map<String, dynamic> req, int index) {
    final id = req.safeGetInt('pending_registeration_id');
    final status = _statusLabel(req);
    final sColor = _statusColor(status);

    return GestureDetector(
      onTap: () => _openDetail(req),
      child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border(left: BorderSide(color: sColor, width: 4)),
        boxShadow: [
          BoxShadow(
              color: AppColors.shadow,
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: sColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(status,
                    style: AppTextStyles.labelSmall
                        .copyWith(color: sColor, fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              Text('#$id',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textHint)),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded,
                  size: 20, color: AppColors.textHint),
            ]),
            const SizedBox(height: 10),
            // Student name — prominent
            if ((req['student_name'] ?? '').toString().isNotEmpty)
              Row(children: [
                Icon(Icons.person_rounded, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    req['student_name'].toString(),
                    style: AppTextStyles.titleMedium
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
            const SizedBox(height: 4),
            _infoRow(Icons.class_rounded,
                req['display_name']?.toString() ?? req['subject']?.toString() ?? ''),
            if ((req['instructor_name'] ?? '').toString().isNotEmpty)
              _infoRow(Icons.school_outlined, req['instructor_name'].toString()),
            if ((req['transaction_amount'] ?? 0) != 0)
              _infoRow(Icons.money_rounded,
                  '${req['transaction_amount']} EGP'),
            if ((req['request_date'] ?? '').toString().isNotEmpty)
              _infoRow(Icons.schedule_rounded, req['request_date'].toString()),
          ],
        ),
      ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Icon(icon, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary)),
        ),
      ]),
    );
  }
}
