import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/internal_system_repository.dart';

/// Internal — Attendance Requests
/// Filter by date + subject, then approve/reject each request.
class InternalAttRequestsScreen extends ConsumerStatefulWidget {
  final int? classId;
  final String? initialDate;
  final String? subjectName;
  const InternalAttRequestsScreen({super.key, this.classId, this.initialDate, this.subjectName});

  @override
  ConsumerState<InternalAttRequestsScreen> createState() =>
      _InternalAttRequestsScreenState();
}

class _InternalAttRequestsScreenState
    extends ConsumerState<InternalAttRequestsScreen> {
  // Filters
  String _date = 'ALL DATES';
  int? _classId;
  List<Map<String, dynamic>> _subjects = [];

  // Data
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
    if (widget.initialDate != null) {
      _date = widget.initialDate!;
    }
    if (widget.classId != null) {
      _statusFilter = 'Pending';
    }
    _loadSubjects();
  }

  Future<void> _loadSubjects() async {
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final code = ref.read(appStateProvider).internalCode;
      final res = await repo.getAttendanceSubjects(date: _date, code: code);
      if (!mounted) return;
      if (res.success && res.data != null) {
        setState(() {
          _subjects = res.data!
              .map((e) =>
                  e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
              .toList();
          _classId = widget.classId;
        });
      }
    } catch (_) {}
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
      final res = await repo.getAttendanceRequests(
        date: _date,
        classId: _classId != null ? _classId.toString() : 'ALL_SUBJECTS',
        code: code,
      );
      if (!mounted) return;
      if (res.success && res.data != null) {
        setState(() {
          _requests = res.data!
              .map((e) =>
                  e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
              .toList();
        });
      } else {
        setState(() => _error = res.message ?? 'Failed to load');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null) {
      final formatted =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() => _date = formatted);
      _loadSubjects();
    }
  }

  void _clearDate() {
    setState(() => _date = 'ALL DATES');
    _loadSubjects();
  }

  Future<void> _openDetail(Map<String, dynamic> req) async {
    final result = await context.push<bool>(
      RouteNames.internalAttRequestDetail,
      extra: req,
    );
    if (result == true && mounted) {
      _actionTaken = true;
      _loadRequests();
    }
  }

  String _statusLabel(Map<String, dynamic> req) {
    final flag = req['approved_flag'] ?? req['flag'];
    if (flag == 1 || flag == true) return 'Approved';
    if (flag == 0 || flag == false) return 'Rejected';
    return 'Pending';
  }

  /// Sort subjects dropdown: subjects with more pending requests first.
  List<DropdownMenuItem<int>> _sortedSubjectItems() {
    final valid = _subjects
        .where((s) => int.tryParse(s['class_id']?.toString() ?? '') != null)
        .toList();
    valid.sort((a, b) {
      final apc = int.tryParse(a['pending_count']?.toString() ?? '') ?? 0;
      final bpc = int.tryParse(b['pending_count']?.toString() ?? '') ?? 0;
      return bpc.compareTo(apc);
    });
    return valid
        .map((s) {
          final cid = int.tryParse(s['class_id']!.toString())!;
          final pc = int.tryParse(s['pending_count']?.toString() ?? '') ?? 0;
          return DropdownMenuItem<int>(
            value: cid,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s['display_name']?.toString().isNotEmpty == true
                        ? s['display_name'].toString()
                        : s['name_subject']?.toString().isNotEmpty == true
                            ? s['name_subject'].toString()
                            : s['subject']?.toString() ?? s.toString(),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (pc > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.pendingText.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.pending_actions_rounded, size: 12, color: AppColors.pendingText),
                        const SizedBox(width: 3),
                        Text('$pc', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.pendingText)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        })
        .toList();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Approved':
        return AppColors.approvedText;
      case 'Rejected':
        return AppColors.rejectedText;
      default:
        return AppColors.pendingText;
    }
  }

  @override
  Widget build(BuildContext context) {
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
          title: Text(widget.subjectName ?? 'Attendance Requests',
              style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
        ),
        body: Column(
          children: [
            _buildFilters(),
            const Divider(height: 1),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildFilters() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        children: [
          // Search bar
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
          // Date + subject row
          Row(
            children: [
              ActionChip(
                avatar: Icon(Icons.calendar_today, size: 16, color: AppColors.textPrimary),
                label: Text(_date, style: AppTextStyles.labelSmall.copyWith(color: AppColors.textPrimary)),
                onPressed: _pickDate,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              if (_date != 'ALL DATES') ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: _clearDate,
                  child:
                      const Icon(Icons.close, size: 16, color: AppColors.error),
                ),
              ],
              if (widget.classId == null) ...[                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _classId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      hintText: 'All subjects',
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      filled: true,
                      fillColor: AppColors.background,
                    ),
                    items: [
                      const DropdownMenuItem<int>(
                          value: null, child: Text('All subjects')),
                      ..._sortedSubjectItems(),
                    ],
                    onChanged: (val) {
                      setState(() => _classId = val);
                      _loadRequests();
                    },
                  ),
                ),
              ],
            ],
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
          // Status chips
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

  Widget _buildBody() {
    if (_isLoading && _requests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _requests.isEmpty) return _buildError();

    final filtered = _filteredRequests;
    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: filtered.isEmpty
          ? _emptyList()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (_, i) => _card(filtered[i], i),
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
          child: Text('No attendance requests',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
        ),
      ]);

  Widget _card(Map<String, dynamic> req, int index) {
    final id = req.safeGetInt('attendance_request_id');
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
            _infoRow(Icons.class_rounded, req['display_name']?.toString() ?? ''),
            if ((req['money_paid'] ?? 0) != 0)
              _infoRow(
                  Icons.money_rounded, '${req['money_paid']} EGP'),
            if ((req['session_price'] ?? 0) != 0)
              _infoRow(Icons.receipt_long_rounded,
                  'Session: ${req['session_price']} EGP'),
            if ((req['request_date'] ?? '').toString().isNotEmpty)
              _infoRow(
                  Icons.schedule_rounded, req['request_date'].toString()),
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
