import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/class_model.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/skeleton_loader.dart';
import '../../classes/data/classes_repository.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/instructor_repository.dart';

/// Shows the classes for a selected instructor
class InstructorClassesScreen extends ConsumerStatefulWidget {
  final int instructorId;
  final String instructorName;
  final int studentId;

  const InstructorClassesScreen({
    super.key,
    required this.instructorId,
    required this.instructorName,
    required this.studentId,
  });

  @override
  ConsumerState<InstructorClassesScreen> createState() =>
      _InstructorClassesScreenState();
}

class _InstructorClassesScreenState
    extends ConsumerState<InstructorClassesScreen> {
  List<Map<String, dynamic>> _classes = [];
  Set<int> _registeredClassIds = {};
  bool _isLoading = true;
  bool _hasError = false;

  // --- Filter state ---
  String _selectedEduSystem = ''; // empty = student's default set in initState
  String _selectedPaymentType = 'All'; // 'All', 'session', 'class'
  String _selectedSubject = 'All'; // 'All' or specific subject name
  double _maxPrice = double.infinity;
  bool _showFilters = false;
  static const String _allSystems = 'All';

  /// Distinct educational systems found in the loaded classes
  List<String> get _availableEduSystems {
    final systems = _classes
        .map((c) => c['educational_system']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    systems.sort();
    return systems;
  }

  /// Distinct payment types found in the loaded classes
  List<String> get _availablePaymentTypes {
    final types = _classes
        .map((c) => c['payment_type']?.toString() ?? '')
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
    types.sort();
    return types;
  }

  /// Distinct subjects found in the loaded classes
  List<String> get _availableSubjects {
    final subjects = _classes.map((c) {
      final dn = c['display_name']?.toString() ?? '';
      final ns = c['name_subject']?.toString() ?? '';
      return dn.isNotEmpty ? dn : ns;
    }).where((s) => s.isNotEmpty).toSet().toList();
    subjects.sort();
    return subjects;
  }

  /// Maximum fee across all classes (for slider upper bound)
  double get _globalMaxPrice {
    double mx = 0;
    for (final c in _classes) {
      final raw = c['class_fees'];
      final v = raw is num
          ? raw.toDouble()
          : double.tryParse(raw?.toString() ?? '0') ?? 0;
      if (v > mx) mx = v;
    }
    return mx == 0 ? 1000 : mx;
  }

  /// Classes after applying all active filters
  List<Map<String, dynamic>> get _filteredClasses {
    return _classes.where((cls) {
      // Educational system filter
      if (_selectedEduSystem != _allSystems) {
        final sys = cls['educational_system']?.toString() ?? '';
        if (sys.toLowerCase() != _selectedEduSystem.toLowerCase()) {
          return false;
        }
      }
      // Payment type filter
      if (_selectedPaymentType != 'All') {
        final pt = cls['payment_type']?.toString() ?? '';
        if (pt.toLowerCase() != _selectedPaymentType.toLowerCase()) {
          return false;
        }
      }
      // Subject filter
      if (_selectedSubject != 'All') {
        final dn = cls['display_name']?.toString() ?? '';
        final ns = cls['name_subject']?.toString() ?? '';
        final subj = dn.isNotEmpty ? dn : ns;
        if (subj.toLowerCase() != _selectedSubject.toLowerCase()) {
          return false;
        }
      }
      // Price filter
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

  /// Group filtered classes by subject for sectioned display
  Map<String, List<Map<String, dynamic>>> get _groupedClasses {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final cls in _filteredClasses) {
      final dn = cls['display_name']?.toString() ?? '';
      final ns = cls['name_subject']?.toString() ?? '';
      final subj = dn.isNotEmpty ? dn : (ns.isNotEmpty ? ns : 'Other');
      groups.putIfAbsent(subj, () => []).add(cls);
    }
    return groups;
  }

  /// Number of active filters (excluding defaults)
  int get _activeFilterCount {
    int count = 0;
    final studentEdu = ref.read(appStateProvider).educationalsystem;
    if (_selectedEduSystem != _allSystems &&
        _selectedEduSystem.toLowerCase() != studentEdu.toLowerCase()) {
      count++;
    }
    if (_selectedPaymentType != 'All') count++;
    if (_selectedSubject != 'All') count++;
    if (_maxPrice < double.infinity) count++;
    return count;
  }

  @override
  void initState() {
    super.initState();
    // Default educational system filter to the student's own system
    final studentEdu = ref.read(appStateProvider).educationalsystem;
    _selectedEduSystem = studentEdu.isNotEmpty ? studentEdu : _allSystems;
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final repo = ref.read(instructorRepositoryProvider);

      // Use consolidated endpoint — single API call
      final result = await repo.getInstructorsWithClasses(
        studentId: widget.studentId,
      );

      if (mounted) {
        final allInstructors = result.data ?? [];

        // Find this instructor's data
        List<Map<String, dynamic>> classes = [];
        final registeredIds = <int>{};

        for (final instructor in allInstructors) {
          final id = instructor['instructor_id'];
          final instructorId =
              id is int ? id : int.tryParse(id?.toString() ?? '0') ?? 0;
          if (instructorId == widget.instructorId) {
            final rawClasses = instructor['classes'];
            if (rawClasses is List) {
              for (final c in rawClasses) {
                final classMap = Map<String, dynamic>.from(c as Map);
                classes.add(classMap);
                // Derive registered IDs from is_registered flag
                if (classMap['is_registered'] == true) {
                  final cid = classMap['class_id'];
                  final classId = cid is int
                      ? cid
                      : int.tryParse(cid?.toString() ?? '0') ?? 0;
                  registeredIds.add(classId);
                }
              }
            }
            break;
          }
        }

        setState(() {
          _classes = classes;
          _registeredClassIds = registeredIds;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          // Hero header with instructor name
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => context.pop(),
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
                    padding: const EdgeInsets.fromLTRB(24, 60, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.person_rounded,
                                color: Colors.white70, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Instructor',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: Colors.white60,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.instructorName,
                          style: AppTextStyles.headlineMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Filter bar (shown only when data is loaded and classes exist)
          if (!_isLoading && !_hasError && _classes.isNotEmpty)
            SliverToBoxAdapter(child: _buildFilterBar()),

          // Content
          if (_isLoading)
            const SliverFillRemaining(
              child: SkeletonLoader(
                itemCount: 4,
                itemHeight: 120,
                padding: EdgeInsets.all(16),
              ),
            )
          else if (_hasError)
            SliverFillRemaining(
              child: Center(
                child: EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Failed to load',
                  subtitle: 'Pull down to retry',
                  action: AppButton(
                    label: 'Retry',
                    onPressed: _loadData,
                  ),
                ),
              ),
            )
          else if (_classes.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: EmptyState(
                  icon: Icons.class_outlined,
                  title: 'No Classes',
                  subtitle: 'This instructor has no classes at the moment',
                ),
              ),
            )
          else if (_filteredClasses.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: EmptyState(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No Matching Classes',
                  subtitle: 'Try adjusting your filters',
                ),
              ),
            )
          else
            ..._buildGroupedSlivers(),
        ],
      ),
    );
  }

  // ─── Filter Bar ───────────────────────────────────────────────

  Widget _buildFilterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: filter chips summary + toggle button
          Row(
            children: [
              Icon(Icons.filter_list_rounded,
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
              // Result count
              Text(
                '${_filteredClasses.length} of ${_classes.length}',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() => _showFilters = !_showFilters),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _showFilters
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _showFilters
                          ? AppColors.primary
                          : AppColors.divider,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showFilters
                            ? Icons.expand_less_rounded
                            : Icons.tune_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _showFilters ? 'Hide' : 'Show',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Quick-access chip row (always visible)
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(
                  label: _selectedEduSystem == _allSystems
                      ? 'All Systems'
                      : _selectedEduSystem,
                  icon: Icons.school_outlined,
                  isActive: _selectedEduSystem != _allSystems,
                  onTap: () => _showEduSystemPicker(),
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: _selectedSubject == 'All'
                      ? 'All Subjects'
                      : _selectedSubject,
                  icon: Icons.menu_book_rounded,
                  isActive: _selectedSubject != 'All',
                  onTap: () => _showSubjectPicker(),
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: _selectedPaymentType == 'All'
                      ? 'All Types'
                      : _selectedPaymentType[0].toUpperCase() +
                          _selectedPaymentType.substring(1),
                  icon: Icons.payment_rounded,
                  isActive: _selectedPaymentType != 'All',
                  onTap: () => _showPaymentTypePicker(),
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: _maxPrice < double.infinity
                      ? '≤ ${_maxPrice.toInt()} EGP'
                      : 'Any Price',
                  icon: Icons.monetization_on_outlined,
                  isActive: _maxPrice < double.infinity,
                  onTap: () => _showPriceFilterSheet(),
                ),
                if (_selectedEduSystem != _allSystems ||
                    _selectedSubject != 'All' ||
                    _selectedPaymentType != 'All' ||
                    _maxPrice < double.infinity) ...[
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
                      color: AppColors.error.withValues(alpha: 0.3),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    onPressed: () {
                      setState(() {
                        final studentEdu =
                            ref.read(appStateProvider).educationalsystem;
                        _selectedEduSystem = studentEdu.isNotEmpty
                            ? studentEdu
                            : _allSystems;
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

          // Expanded filter panel
          if (_showFilters) ..._buildExpandedFilters(),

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
            color: isActive ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14,
                color: isActive ? AppColors.primary : AppColors.textSecondary),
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
            selected: _selectedEduSystem == _allSystems,
            onTap: () => setState(() => _selectedEduSystem = _allSystems),
          ),
          ..._availableEduSystems.map((sys) => _selectableChip(
                label: sys,
                selected: _selectedEduSystem.toLowerCase() == sys.toLowerCase(),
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
            color: selected ? AppColors.primary : AppColors.divider,
          ),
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

  void _showEduSystemPicker() {
    final systems = [_allSystems, ..._availableEduSystems];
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
                final isSelected = sys == _allSystems
                    ? _selectedEduSystem == _allSystems
                    : _selectedEduSystem.toLowerCase() == sys.toLowerCase();
                return ListTile(
                  leading: Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: isSelected ? AppColors.primary : AppColors.textHint,
                  ),
                  title: Text(
                    sys == _allSystems ? 'All Systems' : sys,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                  trailing: _isStudentSystem(sys)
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
                    setState(() => _selectedEduSystem = sys);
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

  bool _isStudentSystem(String sys) {
    final studentEdu = ref.read(appStateProvider).educationalsystem;
    return sys != _allSystems &&
        studentEdu.isNotEmpty &&
        sys.toLowerCase() == studentEdu.toLowerCase();
  }

  void _showSubjectPicker() {
    final subjects = ['All', ..._availableSubjects];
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
                  'Subject',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Divider(height: 1),
              ...subjects.map((subj) {
                final isSelected = subj == 'All'
                    ? _selectedSubject == 'All'
                    : _selectedSubject.toLowerCase() == subj.toLowerCase();
                return ListTile(
                  leading: Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color:
                        isSelected ? AppColors.primary : AppColors.textHint,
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
              }),
              const SizedBox(height: 8),
            ],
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
                    color: isSelected ? AppColors.primary : AppColors.textHint,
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
                        onChanged: (val) {
                          setSheetState(() => tempMax = val);
                        },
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
                              side: const BorderSide(
                                  color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              setState(
                                  () => _maxPrice = double.infinity);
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
                                borderRadius: BorderRadius.circular(12),
                              ),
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

  // ─── Grouped Slivers ─────────────────────────────────────────

  List<Widget> _buildGroupedSlivers() {
    final grouped = _groupedClasses;
    final subjects = grouped.keys.toList();
    final slivers = <Widget>[];
    int globalIndex = 0;

    for (int s = 0; s < subjects.length; s++) {
      final subject = subjects[s];
      final classes = grouped[subject]!;

      // Section header
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, s == 0 ? 8 : 16, 16, 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.accentDark,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    subject,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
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
          ),
        ),
      );

      // Class cards in this section
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                return _buildClassCard(
                    classes[index], globalIndex + index);
              },
              childCount: classes.length,
            ),
          ),
        ),
      );

      globalIndex += classes.length;
    }

    // Bottom padding
    slivers.add(const SliverToBoxAdapter(
      child: SizedBox(height: 16),
    ));

    return slivers;
  }

  // ─── Class Card ───────────────────────────────────────────────

  Widget _buildClassCard(Map<String, dynamic> cls, int index) {
    final displayName = cls['display_name']?.toString() ?? '';
    final nameSubject = cls['name_subject']?.toString() ?? '';
    final subject = displayName.isNotEmpty ? displayName : nameSubject;
    final educationalSystem = cls['educational_system']?.toString() ?? '';
    final paymentType = cls['payment_type']?.toString() ?? '';
    final drName = cls['dr_name']?.toString() ?? '';
    final classFeesRaw = cls['class_fees'];
    final classFees = classFeesRaw is num
        ? classFeesRaw.toInt()
        : int.tryParse(classFeesRaw?.toString() ?? '0') ?? 0;
    final totalPaidRaw = cls['total_paid'];
    final totalPaid = totalPaidRaw is num
        ? totalPaidRaw.toInt()
        : int.tryParse(totalPaidRaw?.toString() ?? '0') ?? 0;
    final remainingRaw = cls['remaining'];
    final remaining = remainingRaw is num
        ? remainingRaw.toInt()
        : int.tryParse(remainingRaw?.toString() ?? '0') ?? 0;
    final refundRaw = cls['refund_amount'];
    final refundAmount = refundRaw is num
        ? refundRaw.toInt()
        : int.tryParse(refundRaw?.toString() ?? '0') ?? 0;
    final extraDetails = cls['extra_details']?.toString() ?? '';
    final classIdRaw = cls['class_id'];
    final classId = classIdRaw is int
        ? classIdRaw
        : int.tryParse(classIdRaw?.toString() ?? '0') ?? 0;

    final isClassType = paymentType.toLowerCase() == 'class';

    final isRegistered = _registeredClassIds.contains(classId);

    return GestureDetector(
      onTap: () {
        if (isRegistered) {
          // Student is registered — go to class details
          context.push(RouteNames.classDetails, extra: {
            'classid': classId,
            'subject': subject,
            'studentid': widget.studentId,
            'drname': drName,
            'wallet': 0,
            'paymentType': paymentType,
            'classFees': classFees,
            'totalPaid': totalPaid,
            'remaining': remaining,
            'refundAmount': refundAmount,
            'noGroups': 1,
            'showAttendanceButton': false,
          });
        } else {
          // Not registered — check educational system match first
          final studentEduSystem =
              ref.read(appStateProvider).educationalsystem;
          if (educationalSystem.isNotEmpty &&
              studentEduSystem.isNotEmpty &&
              educationalSystem.toLowerCase() !=
                  studentEduSystem.toLowerCase()) {
            // Educational system mismatch
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'This class is for "$educationalSystem" students. '
                  'Your educational system is "$studentEduSystem", '
                  'so you cannot register in this class.',
                ),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
          } else {
            // Same educational system — show registration bottom sheet
            _showRegistrationSheet(cls);
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.08)),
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
            // Title row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isClassType
                        ? Icons.class_rounded
                        : Icons.play_lesson_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subject,
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (drName.isNotEmpty)
                        Text(
                          drName,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isRegistered
                            ? AppColors.success.withValues(alpha: 0.12)
                            : AppColors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isRegistered ? 'Registered' : 'Not Registered',
                        style: AppTextStyles.bodySmall.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isRegistered
                              ? AppColors.success
                              : AppColors.accentDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Icon(
                      isRegistered
                          ? Icons.arrow_forward_ios_rounded
                          : Icons.app_registration_rounded,
                      color: isRegistered
                          ? AppColors.accent
                          : AppColors.primary,
                      size: 16,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Info chips
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (educationalSystem.isNotEmpty)
                  _infoChip(Icons.school_outlined, educationalSystem),
                _infoChip(
                  Icons.payment_rounded,
                  paymentType.isNotEmpty ? paymentType : 'N/A',
                ),
                if (classFees > 0)
                  _infoChip(
                    Icons.monetization_on_outlined,
                    '$classFees EGP',
                  ),
              ],
            ),

            // Extra details
            if (extraDetails.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                extraDetails,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(
          delay: Duration(milliseconds: 60 * index),
          duration: 300.ms,
        );
  }

  /// Show registration bottom sheet for classes the student is not enrolled in
  void _showRegistrationSheet(Map<String, dynamic> cls) async {
    final displayName = cls['display_name']?.toString() ?? '';
    final nameSubject = cls['name_subject']?.toString() ?? '';
    final subject = displayName.isNotEmpty ? displayName : nameSubject;
    final drName = cls['dr_name']?.toString() ?? '';
    final paymentType = cls['payment_type']?.toString() ?? '';
    final educationalSystem = cls['educational_system']?.toString() ?? '';
    final classFeesRaw = cls['class_fees'];
    final classFees = classFeesRaw is num
        ? classFeesRaw.toInt()
        : int.tryParse(classFeesRaw?.toString() ?? '0') ?? 0;
    final extraDetails = cls['extra_details']?.toString() ?? '';
    final classIdRaw = cls['class_id'];
    final classId = classIdRaw is int
        ? classIdRaw
        : int.tryParse(classIdRaw?.toString() ?? '0') ?? 0;

    // Load class groups
    String? selectedGroup;
    List<String> groups = [];
    try {
      final classesRepo = ref.read(classesRepositoryProvider);
      final result = await classesRepo.getClassGroup(classId: classId);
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                  24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.app_registration_rounded,
                          color: AppColors.accentDark,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Register for this Class',
                              style: AppTextStyles.titleLarge.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'You are not yet registered',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  // Class info
                  Text(
                    subject,
                    style: AppTextStyles.titleLarge.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (drName.isNotEmpty)
                    Text(
                      drName,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  const SizedBox(height: 12),

                  // Payment type badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: paymentType.toLowerCase() == 'session'
                          ? AppColors.info.withValues(alpha: 0.1)
                          : AppColors.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Payment Per: ${paymentType.isNotEmpty ? paymentType[0].toUpperCase() + paymentType.substring(1) : 'N/A'}',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: paymentType.toLowerCase() == 'session'
                            ? AppColors.info
                            : AppColors.accentDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (classFees > 0)
                    Text(
                      'Fees: $classFees EGP',
                      style: AppTextStyles.bodyMedium,
                    ),
                  if (educationalSystem.isNotEmpty) ...[                    const SizedBox(height: 4),
                    Text(
                      'System: $educationalSystem',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (extraDetails.isNotEmpty) ...[                    const SizedBox(height: 8),
                    Text(
                      extraDetails,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],

                  // Group dropdown
                  if (groups.isNotEmpty) ...[                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: selectedGroup,
                      decoration: InputDecoration(
                        labelText: 'Class Group',
                        prefixIcon: const Icon(Icons.group_outlined),
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: AppColors.textHint),
                        ),
                      ),
                      items: groups
                          .map((g) =>
                              DropdownMenuItem(value: g, child: Text(g)))
                          .toList(),
                      onChanged: (val) {
                        setSheetState(() => selectedGroup = val);
                      },
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Register button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.app_registration_rounded,
                          size: 20),
                      label: const Text('Proceed to Register'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        // Build a ClassModel from the instructor class data
                        final classModel = ClassModel(
                          classId: classId,
                          drName: drName,
                          subject: nameSubject,
                          budget: classFees,
                          countStudent: 0,
                          educationalSystem: educationalSystem,
                          date: '',
                          time: '',
                          drMobile: '',
                          nameSubject: nameSubject,
                          perValue: 0,
                          centerShare: 0,
                          instractorShare: 0,
                          addedBy: '',
                          paymentType: paymentType,
                          noGroups: groups.length,
                          instructorName: widget.instructorName,
                          instructorId: widget.instructorId,
                          details: extraDetails,
                          disappear: 0,
                          code: '51',
                          appear: 1,
                          displayName: displayName,
                          classGroup: selectedGroup ?? '',
                          minClassFees: classFees,
                          extraDetails: extraDetails,
                        );
                        context.push(
                          RouteNames.registerationRequest,
                          extra: classModel,
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.accent),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
