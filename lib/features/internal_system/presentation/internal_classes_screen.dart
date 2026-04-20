import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/internal_system_repository.dart';

/// Internal — Classes Management Screen
/// View all classes, edit display name / details / min fees, toggle flags.
class InternalClassesScreen extends ConsumerStatefulWidget {
  const InternalClassesScreen({super.key});

  @override
  ConsumerState<InternalClassesScreen> createState() =>
      _InternalClassesScreenState();
}

class _InternalClassesScreenState extends ConsumerState<InternalClassesScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _classes = [];
  String? _error;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  List<Map<String, dynamic>> get _filteredClasses {
    if (_searchQuery.isEmpty) return _classes;
    final q = _searchQuery.toLowerCase();
    return _classes.where((cls) {
      final name = (cls['display_name'] ?? '').toString().toLowerCase();
      final subject = (cls['subject'] ?? '').toString().toLowerCase();
      final dr = (cls['dr_name'] ?? '').toString().toLowerCase();
      return name.contains(q) || subject.contains(q) || dr.contains(q);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final code = ref.read(appStateProvider).internalCode;
      final result = await repo.getClassesData(code: code);
      if (!mounted) return;
      if (result.success && result.data != null) {
        setState(() {
          _classes = result.data!
              .map((e) =>
                  e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
              .toList();
        });
      } else {
        setState(() => _error = result.message ?? 'Failed to load classes');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.error : AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ── Edit actions ──

  Future<void> _editDisplayName(Map<String, dynamic> cls) async {
    final ctrl = TextEditingController(
        text: cls['display_name']?.toString() ?? '');
    final result = await _showInputDialog(
      title: 'Edit Display Name',
      controller: ctrl,
      hint: 'Display name',
    );
    if (result == null || result.isEmpty) return;
    final repo = ref.read(internalSystemRepositoryProvider);
    final code = ref.read(appStateProvider).internalCode;
    final res = await repo.changeDisplayName(
      classId: cls.safeGetInt('class_id'),
      displayName: result,
      code: code,
    );
    _showSnack(res.reason ?? res.message ?? 'Done', error: !res.success);
    if (res.success) _loadClasses();
  }

  Future<void> _editDetails(Map<String, dynamic> cls) async {
    final ctrl =
        TextEditingController(text: cls['details']?.toString() ?? '');
    final result = await _showInputDialog(
      title: 'Edit Details',
      controller: ctrl,
      hint: 'Class details',
      maxLines: 4,
    );
    if (result == null) return;
    final repo = ref.read(internalSystemRepositoryProvider);
    final code = ref.read(appStateProvider).internalCode;
    final res = await repo.changeClassDetails(
      classId: cls.safeGetInt('class_id'),
      details: result,
      code: code,
    );
    _showSnack(res.reason ?? res.message ?? 'Done', error: !res.success);
    if (res.success) _loadClasses();
  }

  Future<void> _editMinFees(Map<String, dynamic> cls) async {
    final ctrl = TextEditingController(
        text: (cls['min_class_fees'] ?? 0).toString());
    final result = await _showInputDialog(
      title: 'Edit Minimum Fees',
      controller: ctrl,
      hint: 'Min fees',
      keyboardType: TextInputType.number,
    );
    if (result == null || result.isEmpty) return;
    final parsed = int.tryParse(result);
    if (parsed == null) {
      _showSnack('Invalid number', error: true);
      return;
    }
    final repo = ref.read(internalSystemRepositoryProvider);
    final code = ref.read(appStateProvider).internalCode;
    final res = await repo.changeMinClassFees(
      classId: cls.safeGetInt('class_id'),
      minClassFees: parsed,
      code: code,
    );
    _showSnack(res.reason ?? res.message ?? 'Done', error: !res.success);
    if (res.success) _loadClasses();
  }

  Future<void> _toggleRegFlag(Map<String, dynamic> cls, bool val) async {
    final repo = ref.read(internalSystemRepositoryProvider);
    final code = ref.read(appStateProvider).internalCode;
    final res = await repo.changeRegistrationFlag(
      classId: cls.safeGetInt('class_id'),
      enable: val,
      code: code,
    );
    _showSnack(res.reason ?? res.message ?? 'Done', error: !res.success);
    _loadClasses();
  }

  Future<void> _toggleMobileFlag(Map<String, dynamic> cls, bool val) async {
    final repo = ref.read(internalSystemRepositoryProvider);
    final code = ref.read(appStateProvider).internalCode;
    final res = await repo.changeMobileAppFlag(
      classId: cls.safeGetInt('class_id'),
      enable: val,
      code: code,
    );
    _showSnack(res.reason ?? res.message ?? 'Done', error: !res.success);
    _loadClasses();
  }

  Future<String?> _showInputDialog({
    required String title,
    required TextEditingController controller,
    String hint = '',
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: AppTextStyles.titleLarge),
        content: TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredClasses;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text('Classes Management',
            style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
      ),
      body: _isLoading && _classes.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _classes.isEmpty
              ? _buildError()
              : Column(
                  children: [
                    Container(
                      color: AppColors.surface,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search classes...',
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
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 8),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none),
                          filled: true,
                          fillColor: AppColors.background,
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _loadClasses,
                        child: filtered.isEmpty
                            ? _buildEmpty()
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) =>
                                    _buildClassCard(filtered[i], i),
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadClasses,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return ListView(children: [
      SizedBox(height: MediaQuery.of(context).size.height * .3),
      Center(
        child: Text('No classes found',
            style:
                AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
      ),
    ]);
  }

  Widget _buildClassCard(Map<String, dynamic> cls, int index) {
    final classId = cls.safeGetInt('class_id');
    final displayName = cls['display_name']?.toString() ?? '';
    final drName = cls['dr_name']?.toString() ?? '';
    final subject = cls['subject']?.toString() ?? '';
    final paymentType = cls['payment_type']?.toString() ?? '';
    final minFees = cls['min_class_fees'] ?? 0;
    final regFlag = cls.safeGetInt('mobile_app_flag') == 1;
    final mobileFlag = cls.safeGetInt('mobile_app_enable') == 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: AppColors.shadow, blurRadius: 8, offset: const Offset(0, 2))
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName.isNotEmpty ? displayName : subject,
                        style: AppTextStyles.titleMedium,
                      ),
                      if (drName.isNotEmpty)
                        Text(drName,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                Text('#$classId',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textHint)),
              ],
            ),
            const SizedBox(height: 8),

            // Info chips
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip(paymentType, Icons.payment_rounded),
                _chip('Min: $minFees EGP', Icons.money_rounded),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Toggles
            Row(
              children: [
                Expanded(
                  child: _toggleRow(
                    'Registration',
                    regFlag,
                    (v) => _toggleRegFlag(cls, v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _toggleRow(
                    'Mobile App',
                    mobileFlag,
                    (v) => _toggleMobileFlag(cls, v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Action buttons
            Row(
              children: [
                _actionChip('Name', Icons.edit_outlined, () => _editDisplayName(cls)),
                const SizedBox(width: 8),
                _actionChip('Details', Icons.description_outlined, () => _editDetails(cls)),
                const SizedBox(width: 8),
                _actionChip('Fees', Icons.attach_money_rounded, () => _editMinFees(cls)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _toggleRow(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(
          child: Text(label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary, fontSize: 12)),
        ),
        SizedBox(
          height: 28,
          child: Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.success,
          ),
        ),
      ],
    );
  }

  Widget _actionChip(String label, IconData icon, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.divider),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: AppColors.primary),
              const SizedBox(width: 4),
              Text(label,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: AppColors.primary)),
            ],
          ),
        ),
      ),
    );
  }
}
