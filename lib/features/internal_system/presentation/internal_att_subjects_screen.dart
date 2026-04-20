import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/internal_system_repository.dart';

/// Subject selection page shown before Attendance Requests.
/// Groups requests by subject, shows pending count, and supports search.
class InternalAttSubjectsScreen extends ConsumerStatefulWidget {
  const InternalAttSubjectsScreen({super.key});

  @override
  ConsumerState<InternalAttSubjectsScreen> createState() =>
      _InternalAttSubjectsScreenState();
}

class _InternalAttSubjectsScreenState
    extends ConsumerState<InternalAttSubjectsScreen> {
  bool _isLoading = false;
  String? _error;
  List<_SubjectGroup> _groups = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _date = 'ALL DATES';
  String _eduFilter = 'All';
  bool _actionTaken = false;

  List<String> get _eduSystems {
    final systems = _groups
        .map((g) => g.educationalSystem)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    systems.sort();
    return systems;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final code = ref.read(appStateProvider).internalCode;

      // 1. Get subjects from dedicated endpoint
      final subjectsResult =
          await repo.getAttendanceSubjects(date: _date, code: code);

      if (!mounted) return;

      if (subjectsResult.success && subjectsResult.data != null) {
        final subjects = subjectsResult.data!
            .map((e) =>
                e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
            .toList();

        setState(() => _groups = _buildGroups(subjects));
      } else {
        setState(() => _error = subjectsResult.message ?? 'Failed to load');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Try multiple date formats to parse a date string into DateTime.
  DateTime? _tryParseDate(String dateStr) {
    if (dateStr.isEmpty) return null;
    final iso = DateTime.tryParse(dateStr);
    if (iso != null) return iso;
    for (final fmt in [
      'yyyy-MM-dd HH:mm:ss',
      'yyyy-MM-dd HH:mm',
      'yyyy-MM-dd',
      'dd MMM yyyy hh:mm a',
      'E, d MMM h:mm a',
      'E, d MMM hh:mm a',
      'd MMM yyyy h:mm a',
    ]) {
      try {
        return DateFormat(fmt).parse(dateStr);
      } catch (_) {}
    }
    return null;
  }

  List<_SubjectGroup> _buildGroups(
    List<Map<String, dynamic>> subjects,
  ) {
    // Build groups from subjects list
    final groups = <_SubjectGroup>[];
    for (final s in subjects) {
      final classId =
          int.tryParse(s['class_id']?.toString() ?? '') ?? 0;
      if (classId == 0) continue;
      final displayName =
          s['display_name']?.toString().isNotEmpty == true
              ? s['display_name'].toString()
              : s['name_subject']?.toString().isNotEmpty == true
                  ? s['name_subject'].toString()
                  : s['subject']?.toString() ?? '';

      final pending =
          int.tryParse(s['pending_count']?.toString() ?? '') ?? 0;
      final latestRaw = s['latest_request_date']?.toString() ?? '';
      final totalRequests =
          int.tryParse(s['total_requests']?.toString() ?? '') ?? 0;

      final g = _SubjectGroup(
        classId: classId,
        displayName: displayName,
        instructorName: s['instructor_name']?.toString() ?? '',
        educationalSystem: s['educational_system']?.toString() ?? '',
        latestRequestDate: latestRaw,
        latestRequestDateTime: _tryParseDate(latestRaw),
        totalRequests: totalRequests,
      );
      g.pending = pending;
      groups.add(g);
    }

    groups.sort((a, b) {
      // Subjects with pending requests first
      final aPending = a.pending > 0 ? 1 : 0;
      final bPending = b.pending > 0 ? 1 : 0;
      if (aPending != bPending) return bPending.compareTo(aPending);
      // Then by pending count descending
      if (a.pending != b.pending) return b.pending.compareTo(a.pending);
      // Then by latest request date descending
      final aDt = a.latestRequestDateTime;
      final bDt = b.latestRequestDateTime;
      if (aDt != null && bDt != null) return bDt.compareTo(aDt);
      if (aDt != null) return -1;
      if (bDt != null) return 1;
      return 0;
    });
    return groups;
  }

  List<_SubjectGroup> get _filtered {
    return _groups.where((g) {
      if (_eduFilter != 'All' && g.educationalSystem != _eduFilter) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!g.displayName.toLowerCase().contains(q) &&
            !g.instructorName.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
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
      _load();
    }
  }

  void _clearDate() {
    setState(() => _date = 'ALL DATES');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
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
          title: Text('Attendance — Subjects',
              style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
          actions: [
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'View all requests',
              onPressed: () async {
                final result = await context.push<bool>(
                  RouteNames.internalAttRequests,
                  extra: {'date': _date},
                );
                if (result == true && mounted) {
                  _actionTaken = true;
                  _load();
                }
              },
            ),
          ],
        ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : Column(
                  children: [
                    _buildDateAndSearch(),
                    const Divider(height: 1),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: filtered.isEmpty
                            ? _buildEmpty()
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) =>
                                    _subjectCard(filtered[i]),
                              ),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget _buildDateAndSearch() {
    final eduSystems = _eduSystems;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search subjects...',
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
                  child: const Icon(Icons.close,
                      size: 16, color: AppColors.error),
                ),
              ],
            ],
          ),          if (eduSystems.length > 1) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', ...eduSystems].map((s) {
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
          ],        ],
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
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry')),
          ]),
        ),
      );

  Widget _buildEmpty() => ListView(children: [
        SizedBox(height: MediaQuery.of(context).size.height * .3),
        Center(
          child: Text('No subjects found',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
        ),
      ]);

  Widget _subjectCard(_SubjectGroup group) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: AppColors.shadow,
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            final result = await context.push<bool>(
              RouteNames.internalAttRequests,
              extra: {'classId': group.classId, 'date': _date, 'subjectName': group.displayName},
            );
            if (result == true && mounted) {
              _actionTaken = true;
              _load();
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.fact_check_rounded,
                      color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.displayName,
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w600,
                          )),
                      if (group.instructorName.isNotEmpty)
                        Text(group.instructorName,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                if (group.pending > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.pendingText.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.pending_actions_rounded,
                            size: 14, color: AppColors.pendingText),
                        const SizedBox(width: 4),
                        Text(
                          '${group.pending}',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.pendingText,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded,
                    color: AppColors.textHint, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectGroup {
  final int classId;
  final String displayName;
  final String instructorName;
  final String educationalSystem;
  int pending = 0;
  String latestRequestDate;
  DateTime? latestRequestDateTime;
  final int totalRequests;

  _SubjectGroup({
    required this.classId,
    required this.displayName,
    required this.instructorName,
    this.educationalSystem = '',
    this.latestRequestDate = '',
    this.latestRequestDateTime,
    this.totalRequests = 0,
  });
}
