import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../data/instructor_repository.dart';

/// Instructor listing screen — shows all instructors with expandable subjects
/// and filters for educational system, subject, payment type, and price.
class InstructorListScreen extends ConsumerStatefulWidget {
  const InstructorListScreen({super.key});

  @override
  ConsumerState<InstructorListScreen> createState() =>
      _InstructorListScreenState();
}

class _InstructorListScreenState extends ConsumerState<InstructorListScreen> {
  // ─── Data ───────────────────────────────────────────────────
  List<Map<String, dynamic>> _instructors = [];
  Map<int, List<Map<String, dynamic>>> _allClasses = {};
  final Set<int> _expandedIds = {};
  bool _isLoading = true;
  bool _isLoadingClasses = false;
  bool _hasError = false;
  final _searchController = TextEditingController();

  // ─── Filter state ───────────────────────────────────────────
  String _selectedEduSystem = 'All';
  String _selectedSubject = 'All';
  String _selectedPaymentType = 'All';
  double _maxPrice = double.infinity;

  // ─── Computed helpers ───────────────────────────────────────

  bool get _hasAnyFilter =>
      _selectedEduSystem != 'All' ||
      _selectedSubject != 'All' ||
      _selectedPaymentType != 'All' ||
      _maxPrice < double.infinity;

  int get _activeFilterCount {
    int c = 0;
    if (_selectedEduSystem != 'All') c++;
    if (_selectedSubject != 'All') c++;
    if (_selectedPaymentType != 'All') c++;
    if (_maxPrice < double.infinity) c++;
    return c;
  }

  List<Map<String, dynamic>> get _allClassesFlat =>
      _allClasses.values.expand((v) => v).toList();

  List<String> get _availableEduSystems {
    return _allClassesFlat
        .map((c) => c['educational_system']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> get _availableSubjects {
    // Filter subjects based on the currently selected educational system
    final classes = _selectedEduSystem == 'All'
        ? _allClassesFlat
        : _allClassesFlat.where((c) {
            final sys = c['educational_system']?.toString() ?? '';
            return sys.toLowerCase() == _selectedEduSystem.toLowerCase();
          }).toList();
    return classes.map((c) {
      final dn = c['display_name']?.toString() ?? '';
      final ns = c['name_subject']?.toString() ?? '';
      return dn.isNotEmpty ? dn : ns;
    }).where((s) => s.isNotEmpty).toSet().toList()
      ..sort();
  }

  List<String> get _availablePaymentTypes {
    return _allClassesFlat
        .map((c) => c['payment_type']?.toString() ?? '')
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  double get _globalMaxPrice {
    double mx = 0;
    for (final c in _allClassesFlat) {
      final raw = c['class_fees'];
      final v = raw is num
          ? raw.toDouble()
          : double.tryParse(raw?.toString() ?? '0') ?? 0;
      if (v > mx) mx = v;
    }
    return mx == 0 ? 1000 : mx;
  }

  int _extractId(Map<String, dynamic> instructor) {
    final id = instructor['instructor_id'];
    return id is int ? id : int.tryParse(id?.toString() ?? '0') ?? 0;
  }

  /// Apply filters to one instructor's classes
  List<Map<String, dynamic>> _filteredClassesFor(int instructorId) {
    final classes = _allClasses[instructorId] ?? [];
    if (!_hasAnyFilter) return classes;
    return classes.where((cls) {
      if (_selectedEduSystem != 'All') {
        final sys = cls['educational_system']?.toString() ?? '';
        if (sys.toLowerCase() != _selectedEduSystem.toLowerCase()) {
          return false;
        }
      }
      if (_selectedSubject != 'All') {
        final dn = cls['display_name']?.toString() ?? '';
        final ns = cls['name_subject']?.toString() ?? '';
        final subj = dn.isNotEmpty ? dn : ns;
        if (subj.toLowerCase() != _selectedSubject.toLowerCase()) {
          return false;
        }
      }
      if (_selectedPaymentType != 'All') {
        final pt = cls['payment_type']?.toString() ?? '';
        if (pt.toLowerCase() != _selectedPaymentType.toLowerCase()) {
          return false;
        }
      }
      if (_maxPrice < double.infinity) {
        final raw = cls['class_fees'];
        final fees = raw is num
            ? raw.toDouble()
            : double.tryParse(raw?.toString() ?? '0') ?? 0;
        if (fees > _maxPrice) return false;
      }
      return true;
    }).toList();
  }

  /// Group an instructor's filtered classes by subject
  Map<String, List<Map<String, dynamic>>> _groupedSubjectsFor(
      int instructorId) {
    final classes = _filteredClassesFor(instructorId);
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final cls in classes) {
      final dn = cls['display_name']?.toString() ?? '';
      final ns = cls['name_subject']?.toString() ?? '';
      final subj = dn.isNotEmpty ? dn : (ns.isNotEmpty ? ns : 'Other');
      groups.putIfAbsent(subj, () => []).add(cls);
    }
    return groups;
  }

  /// Total filtered class count across all instructors
  int get _totalFilteredClasses {
    int total = 0;
    for (final id in _allClasses.keys) {
      total += _filteredClassesFor(id).length;
    }
    return total;
  }

  /// Instructors after search + filter
  List<Map<String, dynamic>> get _displayedInstructors {
    final query = _searchController.text.trim().toLowerCase();
    return _instructors.where((i) {
      final name = (i['instructor_name']?.toString() ?? '').toLowerCase();
      final id = _extractId(i);

      // Text search – match instructor name or subject names
      if (query.isNotEmpty) {
        bool matchesName = name.contains(query);
        bool matchesSubject = false;
        if (_allClasses.containsKey(id)) {
          matchesSubject = (_allClasses[id] ?? []).any((c) {
            final dn = (c['display_name']?.toString() ?? '').toLowerCase();
            final ns = (c['name_subject']?.toString() ?? '').toLowerCase();
            return dn.contains(query) || ns.contains(query);
          });
        }
        if (!matchesName && !matchesSubject) return false;
      }

      // Filter check: only show instructors with matching classes
      if (_hasAnyFilter && !_isLoadingClasses && _allClasses.isNotEmpty) {
        return _filteredClassesFor(id).isNotEmpty;
      }

      return true;
    }).toList();
  }

  // ─── Lifecycle ──────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    // Default edu-system filter to the student's own system
    final studentEdu = ref.read(appStateProvider).educationalsystem;
    if (studentEdu.isNotEmpty) {
      _selectedEduSystem = studentEdu;
    }
    _loadData();
    _searchController.addListener(() => setState(() {}));
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
      _allClasses = {};
      _expandedIds.clear();
    });

    try {
      final repo = ref.read(instructorRepositoryProvider);
      final studentId = ref.read(appStateProvider).studentID;
      final result = await repo.getInstructorsWithClasses(
        studentId: studentId,
      );

      if (mounted) {
        final instructors = result.data ?? [];
        final classesMap = <int, List<Map<String, dynamic>>>{};

        for (final instructor in instructors) {
          final id = _extractId(instructor);
          final rawClasses = instructor['classes'];
          final classes = rawClasses is List
              ? rawClasses
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList()
              : <Map<String, dynamic>>[];
          classesMap[id] = classes;
        }

        setState(() {
          _instructors = instructors;
          _allClasses = classesMap;
          _isLoading = false;
          _isLoadingClasses = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingClasses = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ─── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        edgeOffset: 120,
        onRefresh: _loadData,
        child: CustomScrollView(
          slivers: [
            _buildAppBar(),

            // Search
            if (!_isLoading && !_hasError && _instructors.isNotEmpty)
              SliverToBoxAdapter(child: _buildSearchBar()),

            // Filters
            if (!_isLoading &&
                !_hasError &&
                _instructors.isNotEmpty &&
                !_isLoadingClasses &&
                _allClasses.isNotEmpty)
              SliverToBoxAdapter(child: _buildFilterBar()),

            // Loading classes indicator
            if (!_isLoading && !_hasError && _isLoadingClasses)
              SliverToBoxAdapter(child: _buildLoadingClassesIndicator()),

            // Content
            _buildContent(),
          ],
        ),
      ),
    );
  }

  // ─── App Bar ────────────────────────────────────────────────

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 120,
      pinned: true,
      backgroundColor: AppColors.primary,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/homePage');
          }
        },
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary, Color(0xFF1A3F6F)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 44, 24, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Icon(Icons.people_alt_rounded,
                      color: Colors.white70, size: 24),
                  const SizedBox(width: 10),
                  Text(
                    'Instructors',
                    style: AppTextStyles.headlineMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (!_isLoading && _instructors.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_displayedInstructors.length}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Search Bar ─────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search instructors or subjects…',
          hintStyle:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textHint),
          prefixIcon: const Icon(Icons.search_rounded,
              color: AppColors.textSecondary),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded,
                      color: AppColors.textSecondary, size: 20),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          filled: true,
          fillColor: AppColors.surface,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
                BorderSide(color: AppColors.primary.withValues(alpha: 0.1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
                BorderSide(color: AppColors.primary.withValues(alpha: 0.1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
                const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  // ─── Loading Classes Indicator ──────────────────────────────

  Widget _buildLoadingClassesIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Loading subjects…',
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  // ─── Content ────────────────────────────────────────────────

  Widget _buildContent() {
    if (_isLoading) {
      return const SliverFillRemaining(
        child: SkeletonLoader(
          itemCount: 6,
          itemHeight: 80,
          padding: EdgeInsets.all(16),
        ),
      );
    }
    if (_hasError) {
      return SliverFillRemaining(
        child: Center(
          child: EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Failed to load',
            subtitle: 'Pull down to retry',
            action: AppButton(label: 'Retry', onPressed: _loadData),
          ),
        ),
      );
    }
    if (_instructors.isEmpty) {
      return const SliverFillRemaining(
        child: Center(
          child: EmptyState(
            icon: Icons.person_search_outlined,
            title: 'No Instructors',
            subtitle: 'No instructors available at the moment',
          ),
        ),
      );
    }

    final displayed = _displayedInstructors;
    if (displayed.isEmpty) {
      return const SliverFillRemaining(
        child: Center(
          child: EmptyState(
            icon: Icons.filter_alt_off_rounded,
            title: 'No Results',
            subtitle: 'No instructors match your search or filters',
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 68 + MediaQuery.of(context).padding.bottom + 16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) =>
              _buildInstructorCard(displayed[index], index),
          childCount: displayed.length,
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  FILTER BAR
  // ═══════════════════════════════════════════════════════════

  Widget _buildFilterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Row(
            children: [
              const Icon(Icons.filter_list_rounded,
                  color: AppColors.primary, size: 20),
              const SizedBox(width: 6),
              Text(
                'Filters',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              if (_activeFilterCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$_activeFilterCount',
                    style: AppTextStyles.bodySmall.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '$_totalFilteredClasses classes',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),

          // Quick chip row
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(
                  label: _selectedEduSystem == 'All'
                      ? 'All Systems'
                      : _selectedEduSystem,
                  icon: Icons.school_outlined,
                  isActive: _selectedEduSystem != 'All',
                  onTap: _showEduSystemPicker,
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: _selectedSubject == 'All'
                      ? 'All Subjects'
                      : _selectedSubject,
                  icon: Icons.menu_book_rounded,
                  isActive: _selectedSubject != 'All',
                  onTap: _showSubjectPicker,
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: _selectedPaymentType == 'All'
                      ? 'All Types'
                      : _selectedPaymentType[0].toUpperCase() +
                          _selectedPaymentType.substring(1),
                  icon: Icons.payment_rounded,
                  isActive: _selectedPaymentType != 'All',
                  onTap: _showPaymentTypePicker,
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: _maxPrice < double.infinity
                      ? '≤ ${_maxPrice.toInt()} EGP'
                      : 'Any Price',
                  icon: Icons.monetization_on_outlined,
                  isActive: _maxPrice < double.infinity,
                  onTap: _showPriceFilterSheet,
                ),
                if (_hasAnyFilter) ...[
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.clear_all_rounded,
                        size: 16, color: AppColors.error),
                    label: Text(
                      'Clear All',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: AppColors.errorLight,
                    side: BorderSide(
                        color: AppColors.error.withValues(alpha: 0.3)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    onPressed: () {
                      setState(() {
                        _selectedEduSystem = 'All';
                        _selectedSubject = 'All';
                        _selectedPaymentType = 'All';
                        _maxPrice = double.infinity;
                      });
                    },
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 4),
          const Divider(height: 1),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary.withValues(alpha: 0.1)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isActive ? AppColors.primary : AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14,
                color:
                    isActive ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color:
                    isActive ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down_rounded,
                size: 16,
                color: isActive ? AppColors.primary : AppColors.textHint),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildExpandedFilters() {
    return [
      const SizedBox(height: 16),
      // Educational System
      Text(
        'Educational System',
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _selectableChip(
            label: 'All',
            selected: _selectedEduSystem == 'All',
            onTap: () => setState(() => _selectedEduSystem = 'All'),
          ),
          ..._availableEduSystems.map((sys) => _selectableChip(
                label: sys,
                selected:
                    _selectedEduSystem.toLowerCase() == sys.toLowerCase(),
                onTap: () => setState(() => _selectedEduSystem = sys),
              )),
        ],
      ),

      const SizedBox(height: 14),
      // Subject
      Text(
        'Subject',
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _selectableChip(
            label: 'All',
            selected: _selectedSubject == 'All',
            onTap: () => setState(() => _selectedSubject = 'All'),
          ),
          ..._availableSubjects.map((subj) => _selectableChip(
                label: subj,
                selected:
                    _selectedSubject.toLowerCase() == subj.toLowerCase(),
                onTap: () => setState(() => _selectedSubject = subj),
              )),
        ],
      ),

      const SizedBox(height: 14),
      // Payment Type
      Text(
        'Payment Type',
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _selectableChip(
            label: 'All',
            selected: _selectedPaymentType == 'All',
            onTap: () => setState(() => _selectedPaymentType = 'All'),
          ),
          ..._availablePaymentTypes.map((pt) => _selectableChip(
                label: pt[0].toUpperCase() + pt.substring(1),
                selected:
                    _selectedPaymentType.toLowerCase() == pt.toLowerCase(),
                onTap: () => setState(() => _selectedPaymentType = pt),
              )),
        ],
      ),

      const SizedBox(height: 14),
      // Price slider
      Row(
        children: [
          Text(
            'Max Price',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const Spacer(),
          Text(
            _maxPrice >= _globalMaxPrice || _maxPrice == double.infinity
                ? 'Any'
                : '${_maxPrice.toInt()} EGP',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: AppColors.primary,
          inactiveTrackColor: AppColors.primary.withValues(alpha: 0.15),
          thumbColor: AppColors.primary,
          overlayColor: AppColors.primary.withValues(alpha: 0.1),
          trackHeight: 3,
        ),
        child: Slider(
          value: _maxPrice >= _globalMaxPrice || _maxPrice == double.infinity
              ? _globalMaxPrice
              : _maxPrice,
          min: 0,
          max: _globalMaxPrice,
          divisions: (_globalMaxPrice / 50).ceil().clamp(1, 100),
          onChanged: (val) {
            setState(() {
              _maxPrice = val >= _globalMaxPrice ? double.infinity : val;
            });
          },
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('0 EGP',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textHint, fontSize: 11)),
          Text('${_globalMaxPrice.toInt()} EGP',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textHint, fontSize: 11)),
        ],
      ),
    ];
  }

  Widget _selectableChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  FILTER PICKERS (Bottom Sheets)
  // ═══════════════════════════════════════════════════════════

  void _showEduSystemPicker() {
    final systems = ['All', ..._availableEduSystems];
    final studentEdu = ref.read(appStateProvider).educationalsystem;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Educational System',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Divider(height: 1),
              ...systems.map((sys) {
                final isSelected = sys == 'All'
                    ? _selectedEduSystem == 'All'
                    : _selectedEduSystem.toLowerCase() == sys.toLowerCase();
                final isStudentSys = sys != 'All' &&
                    studentEdu.isNotEmpty &&
                    sys.toLowerCase() == studentEdu.toLowerCase();
                return ListTile(
                  leading: Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color:
                        isSelected ? AppColors.primary : AppColors.textHint,
                  ),
                  title: Text(
                    sys == 'All' ? 'All Systems' : sys,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                  trailing: isStudentSys
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Your System',
                            style: AppTextStyles.bodySmall.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentDark,
                            ),
                          ),
                        )
                      : null,
                  onTap: () {
                    setState(() {
                      _selectedEduSystem = sys;
                      // Reset subject filter when edu system changes
                      // because available subjects depend on the system
                      if (!_availableSubjects.any((s) =>
                          s.toLowerCase() == _selectedSubject.toLowerCase())) {
                        _selectedSubject = 'All';
                      }
                    });
                    Navigator.pop(ctx);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showSubjectPicker() {
    final subjects = ['All', ..._availableSubjects];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Subject',
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: subjects.map((subj) {
                      final isSelected = subj == 'All'
                          ? _selectedSubject == 'All'
                          : _selectedSubject.toLowerCase() ==
                              subj.toLowerCase();
                      return ListTile(
                        leading: Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textHint,
                        ),
                        title: Text(
                          subj == 'All' ? 'All Subjects' : subj,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w400,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                        onTap: () {
                          setState(() => _selectedSubject = subj);
                          Navigator.pop(ctx);
                        },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPaymentTypePicker() {
    final types = ['All', ..._availablePaymentTypes];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Payment Type',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Divider(height: 1),
              ...types.map((pt) {
                final isSelected = pt == 'All'
                    ? _selectedPaymentType == 'All'
                    : _selectedPaymentType.toLowerCase() == pt.toLowerCase();
                return ListTile(
                  leading: Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color:
                        isSelected ? AppColors.primary : AppColors.textHint,
                  ),
                  title: Text(
                    pt == 'All'
                        ? 'All Types'
                        : pt[0].toUpperCase() + pt.substring(1),
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    setState(() => _selectedPaymentType = pt);
                    Navigator.pop(ctx);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showPriceFilterSheet() {
    double tempMax =
        _maxPrice == double.infinity ? _globalMaxPrice : _maxPrice;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Maximum Price',
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tempMax >= _globalMaxPrice
                          ? 'Any Price'
                          : '${tempMax.toInt()} EGP',
                      style: AppTextStyles.headlineMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: AppColors.primary,
                        inactiveTrackColor:
                            AppColors.primary.withValues(alpha: 0.15),
                        thumbColor: AppColors.primary,
                        overlayColor:
                            AppColors.primary.withValues(alpha: 0.1),
                        trackHeight: 4,
                      ),
                      child: Slider(
                        value: tempMax.clamp(0, _globalMaxPrice),
                        min: 0,
                        max: _globalMaxPrice,
                        divisions:
                            (_globalMaxPrice / 50).ceil().clamp(1, 100),
                        onChanged: (val) =>
                            setSheetState(() => tempMax = val),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('0 EGP',
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textHint)),
                        Text('${_globalMaxPrice.toInt()} EGP',
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textHint)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side:
                                  const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              setState(() => _maxPrice = double.infinity);
                              Navigator.pop(ctx);
                            },
                            child: const Text('Reset'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              setState(() {
                                _maxPrice = tempMax >= _globalMaxPrice
                                    ? double.infinity
                                    : tempMax;
                              });
                              Navigator.pop(ctx);
                            },
                            child: const Text('Apply'),
                          ),
                        ),
                      ],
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

  // ═══════════════════════════════════════════════════════════
  //  INSTRUCTOR CARD with expandable subjects
  // ═══════════════════════════════════════════════════════════

  Widget _buildInstructorCard(Map<String, dynamic> instructor, int index) {
    final name = instructor['instructor_name']?.toString() ?? 'Instructor';
    final instructorId = _extractId(instructor);
    final isExpanded = _expandedIds.contains(instructorId);

    // Avatar initials
    final parts = name.trim().split(RegExp(r'\s+'));
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : (parts.isNotEmpty && parts.first.isNotEmpty
            ? parts.first[0].toUpperCase()
            : '?');

    // Subject data
    final classesLoaded = _allClasses.containsKey(instructorId);
    final subjects = classesLoaded
        ? _groupedSubjectsFor(instructorId)
        : <String, List<Map<String, dynamic>>>{};
    final totalClasses =
        classesLoaded ? _filteredClassesFor(instructorId).length : 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isExpanded
                ? AppColors.primary.withValues(alpha: 0.2)
                : AppColors.primary.withValues(alpha: 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: isExpanded
                  ? AppColors.primary.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isExpanded ? 12 : 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            // ─── Header (tap to expand/collapse) ───
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedIds.remove(instructorId);
                  } else {
                    _expandedIds.add(instructorId);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Avatar
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.primary, Color(0xFF1A3F6F)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: AppTextStyles.titleMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Name + meta
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          if (_isLoadingClasses)
                            Row(
                              children: [
                                const SizedBox(
                                  width: 10,
                                  height: 10,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: AppColors.textHint,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Loading…',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textHint,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            )
                          else if (classesLoaded)
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                const Icon(Icons.menu_book_rounded,
                                    size: 13, color: AppColors.accent),
                                Text(
                                  '${subjects.length} ${subjects.length == 1 ? 'subject' : 'subjects'}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Container(
                                  width: 3,
                                  height: 3,
                                  decoration: const BoxDecoration(
                                    color: AppColors.textHint,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Text(
                                  '$totalClasses ${totalClasses == 1 ? 'class' : 'classes'}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              'Tap to view subjects',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Expand/collapse chevron
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isExpanded
                              ? AppColors.primary.withValues(alpha: 0.1)
                              : AppColors.background,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: isExpanded
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ─── Expandable subjects ───
            if (isExpanded)
              _buildExpandedSubjects(instructorId, name, subjects),
          ],
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 50 * index),
          duration: 250.ms,
        );
  }

  // ═══════════════════════════════════════════════════════════
  //  EXPANDED SUBJECTS PANEL
  // ═══════════════════════════════════════════════════════════

  Widget _buildExpandedSubjects(
    int instructorId,
    String instructorName,
    Map<String, List<Map<String, dynamic>>> subjects,
  ) {
    if (_isLoadingClasses) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Center(
          child: SizedBox(
            height: 28,
            width: 28,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (subjects.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.info_outline_rounded,
                  color: AppColors.textHint, size: 16),
              const SizedBox(width: 8),
              Text(
                'No classes available',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textHint),
              ),
            ],
          ),
        ),
      );
    }

    final entries = subjects.entries.toList();

    return Column(
      children: [
        // Divider
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Divider(
              height: 1,
              color: AppColors.divider.withValues(alpha: 0.5)),
        ),

        // Subject tiles
        ...entries.asMap().entries.map((e) {
          final idx = e.key;
          final subjectName = e.value.key;
          final classes = e.value.value;
          return _buildSubjectTile(
            instructorId: instructorId,
            instructorName: instructorName,
            subjectName: subjectName,
            classes: classes,
            isLast: idx == entries.length - 1,
          );
        }),

        // "View All Classes" button
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final appState = ref.read(appStateProvider);
                context.push(RouteNames.instructorClasses, extra: {
                  'instructorId': instructorId,
                  'instructorName': instructorName,
                  'studentId': appState.studentID,
                });
              },
              icon: const Icon(Icons.visibility_rounded, size: 16),
              label: const Text('View All Classes'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.3)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                textStyle: AppTextStyles.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── Subject Tile ───────────────────────────────────────────

  Widget _buildSubjectTile({
    required int instructorId,
    required String instructorName,
    required String subjectName,
    required List<Map<String, dynamic>> classes,
    required bool isLast,
  }) {
    // Gather metadata
    final eduSystems = classes
        .map((c) => c['educational_system']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    final paymentTypes = classes
        .map((c) => c['payment_type']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    // Fee range
    double minFee = double.infinity;
    double maxFee = 0;
    for (final c in classes) {
      final raw = c['class_fees'];
      final f = raw is num
          ? raw.toDouble()
          : double.tryParse(raw?.toString() ?? '0') ?? 0;
      if (f < minFee) minFee = f;
      if (f > maxFee) maxFee = f;
    }
    if (minFee == double.infinity) minFee = 0;
    final feeText = minFee == maxFee
        ? '${maxFee.toInt()} EGP'
        : '${minFee.toInt()}–${maxFee.toInt()} EGP';

    return InkWell(
      onTap: () {
        final appState = ref.read(appStateProvider);
        context.push(RouteNames.instructorClasses, extra: {
          'instructorId': instructorId,
          'instructorName': instructorName,
          'studentId': appState.studentID,
        });
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 16, isLast ? 6 : 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Subject icon
            Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                color: AppColors.accent,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),

            // Subject info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subjectName,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${classes.length}',
                          style: AppTextStyles.bodySmall.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Info chips
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ...eduSystems.map(
                          (sys) => _infoChip(sys, Icons.school_outlined)),
                      ...paymentTypes.map((pt) => _infoChip(
                            pt[0].toUpperCase() + pt.substring(1),
                            Icons.payment_rounded,
                          )),
                      _infoChip(feeText, Icons.monetization_on_outlined),
                    ],
                  ),
                  if (!isLast)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Divider(
                        height: 1,
                        color: AppColors.divider.withValues(alpha: 0.4),
                      ),
                    ),
                ],
              ),
            ),

            // Arrow
            Padding(
              padding: const EdgeInsets.only(top: 10, left: 4),
              child: Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.accent.withValues(alpha: 0.6),
                size: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: AppColors.textHint),
          const SizedBox(width: 3),
          Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
