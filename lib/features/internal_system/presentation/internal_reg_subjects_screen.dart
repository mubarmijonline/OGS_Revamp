import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/internal_system_repository.dart';

/// Subject selection page shown before Registration Requests.
/// Groups requests by subject, shows pending count, and supports search.
class InternalRegSubjectsScreen extends ConsumerStatefulWidget {
  const InternalRegSubjectsScreen({super.key});

  @override
  ConsumerState<InternalRegSubjectsScreen> createState() =>
      _InternalRegSubjectsScreenState();
}

class _InternalRegSubjectsScreenState
    extends ConsumerState<InternalRegSubjectsScreen> {
  bool _isLoading = false;
  String? _error;
  List<_SubjectGroup> _groups = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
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
      final result = await repo.getRegistrationRequests(code: code);
      if (!mounted) return;
      if (result.success && result.data != null) {
        final requests = result.data!
            .map((e) =>
                e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
            .toList();
        setState(() => _groups = _groupBySubject(requests));
      } else {
        setState(() => _error = result.message ?? 'Failed to load');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<_SubjectGroup> _groupBySubject(List<Map<String, dynamic>> requests) {
    final map = <int, _SubjectGroup>{};
    for (var i = 0; i < requests.length; i++) {
      final req = requests[i];
      final classId = req.safeGetInt('class_id');
      // Skip records with no valid class_id
      if (classId == 0) continue;
      // Prefer name_subject or subject over display_name (which sometimes holds student name)
      final displayName =
          (req['name_subject']?.toString().isNotEmpty == true
              ? req['name_subject'].toString()
              : null) ??
          (req['display_name']?.toString().isNotEmpty == true
              ? req['display_name'].toString()
              : null) ??
          req['subject']?.toString() ??
          '';
      final instructorName = req['instructor_name']?.toString() ?? '';
      final eduSystem = req['educational_system']?.toString() ?? '';
      final isPending = _isPending(req);

      final requestDate = req['request_date']?.toString() ?? '';

      if (!map.containsKey(classId)) {
        map[classId] = _SubjectGroup(
          classId: classId,
          displayName: displayName,
          instructorName: instructorName,
          educationalSystem: eduSystem,
          latestRequestDate: requestDate,
        );
      }
      // Track latest request_date (compare strings — works for consistent formats)
      if (requestDate.compareTo(map[classId]!.latestRequestDate) > 0) {
        map[classId]!.latestRequestDate = requestDate;
      }
      map[classId]!.total++;
      if (isPending) map[classId]!.pending++;
    }

    final groups = map.values.toList();
    // Sort: pending-first, then by latest request_date DESC
    groups.sort((a, b) {
      // Primary: subjects with pending requests first
      final aPending = a.pending > 0 ? 1 : 0;
      final bPending = b.pending > 0 ? 1 : 0;
      if (aPending != bPending) return bPending.compareTo(aPending);
      // Secondary: more pending requests first
      if (a.pending != b.pending) return b.pending.compareTo(a.pending);
      // Tertiary: latest request_date DESC
      return b.latestRequestDate.compareTo(a.latestRequestDate);
    });
    return groups;
  }

  bool _isPending(Map<String, dynamic> req) {
    final approved = req['approved_flag'];
    final canceled = req['canceled_flag'];
    if (canceled == true || canceled == 1) return false;
    if (approved == true || approved == 1) return false;
    if (approved == false || approved == 0) return false;
    return true;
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
          title: Text('Registration — Subjects',
              style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
          actions: [
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'View all requests',
              onPressed: () async {
                final result = await context.push<bool>(RouteNames.internalRegRequests);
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
                    _buildSearch(),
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

  Widget _buildSearch() {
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
      if (eduSystems.length > 1) ...[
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
      ],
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
              RouteNames.internalRegRequests,
              extra: group.classId,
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
                // Subject icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.class_rounded,
                      color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 14),
                // Info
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
                      const SizedBox(height: 4),
                      Text('${group.total} total requests',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textHint)),
                    ],
                  ),
                ),
                // Pending badge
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
  int total = 0;
  int pending = 0;
  String latestRequestDate;

  _SubjectGroup({
    required this.classId,
    required this.displayName,
    required this.instructorName,
    this.educationalSystem = '',
    this.latestRequestDate = '',
  });
}
