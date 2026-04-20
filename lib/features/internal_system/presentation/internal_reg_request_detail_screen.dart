import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/providers/app_state_provider.dart';
import '../data/internal_system_repository.dart';

/// Detail page for a single registration request.
/// Shows all fields + instapay image, readonly share split, no decline reason.
class InternalRegRequestDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> request;
  const InternalRegRequestDetailScreen({super.key, required this.request});

  @override
  ConsumerState<InternalRegRequestDetailScreen> createState() =>
      _InternalRegRequestDetailScreenState();
}

class _InternalRegRequestDetailScreenState
    extends ConsumerState<InternalRegRequestDetailScreen> {
  bool _processing = false;
  bool _actionTaken = false;
  Uint8List? _imageBytes;
  bool _imageLoading = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  void _loadImage() {
    final raw = widget.request['instapay_image_path']?.toString() ?? '';
    if (raw.isEmpty || raw == 'null') return;
    String cleanPath = raw;
    while (cleanPath.startsWith('./')) {
      cleanPath = cleanPath.substring(2);
    }
    final url = raw.startsWith('http')
        ? raw
        : 'https://ogs.mubarmijonline.com/$cleanPath';
    setState(() => _imageLoading = true);
    DioClient.instance.dio
        .get<List<int>>(url,
            options: Options(responseType: ResponseType.bytes))
        .then((r) {
      if (mounted && r.data != null) {
        setState(() {
          _imageBytes = Uint8List.fromList(r.data!);
          _imageLoading = false;
        });
      }
    }).catchError((e) {
      debugPrint('[ImageLoad] $e');
      if (mounted) setState(() => _imageLoading = false);
    });
  }

  String get _status {
    final approved = widget.request['approved_flag'];
    final canceled = widget.request['canceled_flag'];
    if (canceled == true || canceled == 1) return 'Canceled';
    if (approved == true || approved == 1) return 'Approved';
    if (approved == false || approved == 0) return 'Rejected';
    return 'Pending';
  }

  bool get _isPending => _status == 'Pending';

  Color _statusColor(String s) {
    switch (s) {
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

  Map<String, int> _calcShares(Map<String, dynamic> req, int amount) {
    // Registration: hardcoded center=0, instructor=full amount
    return {'center': 0, 'instructor': amount};
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.error : AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _approve() async {
    final id = widget.request.safeGetInt('pending_registeration_id');
    if (id == 0) return;

    final amount =
        int.tryParse(widget.request['transaction_amount']?.toString() ?? '0') ??
            0;
    final shares = _calcShares(widget.request, amount);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title:
            Text('Approve Registration', style: AppTextStyles.titleLarge),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Student: ${widget.request['student_name'] ?? 'N/A'}'),
            Text(
                'Subject: ${widget.request['display_name'] ?? widget.request['subject'] ?? ''}'),
            Text('Amount: $amount EGP'),
            const Divider(height: 20),
            Text('Center share: ${shares['center']} EGP',
                style: AppTextStyles.bodyMedium),
            Text('Instructor share: ${shares['instructor']} EGP',
                style: AppTextStyles.bodyMedium),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final code = ref.read(appStateProvider).internalCode;
      final username = ref.read(appStateProvider).internalUsername;
      final res = await repo.approveRegistration(
        pendingRegisterationId: id,
        approve: true,
        centerSharePlus: shares['center']!,
        instructorSharePlus: shares['instructor']!,
        code: code,
        username: username,
      );
      _snack(res.reason ?? res.message ?? 'Done', error: !res.success);
      if (res.success) {
        _actionTaken = true;
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      _snack('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _reject() async {
    final id = widget.request.safeGetInt('pending_registeration_id');
    if (id == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title:
            Text('Reject Registration', style: AppTextStyles.titleLarge),
        content: Text('Reject request #$id?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                Text('Reject', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);
    try {
      final repo = ref.read(internalSystemRepositoryProvider);
      final code = ref.read(appStateProvider).internalCode;
      final username = ref.read(appStateProvider).internalUsername;
      final res = await repo.approveRegistration(
        pendingRegisterationId: id,
        approve: false,
        code: code,
        username: username,
      );
      _snack(res.reason ?? res.message ?? 'Done', error: !res.success);
      if (res.success) {
        _actionTaken = true;
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      _snack('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final id = req.safeGetInt('pending_registeration_id');
    final status = _status;
    final sColor = _statusColor(status);
    final imageUrl = req['instapay_image_path']?.toString() ?? '';
    final hasImage = imageUrl.isNotEmpty && imageUrl != 'null';

    final amount =
        int.tryParse(req['transaction_amount']?.toString() ?? '0') ?? 0;
    final shares = _calcShares(req, amount);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text('Registration Request #$id',
            style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, _actionTaken),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: sColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(status,
                    style: AppTextStyles.titleMedium.copyWith(
                        color: sColor, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 20),
            _detailsCard(req),
            const SizedBox(height: 16),
            _imageSection(hasImage),
              if (_isPending) ...[
                const SizedBox(height: 16),
                _shareCard(amount, shares),
                const SizedBox(height: 24),
                _actionButtons(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailsCard(Map<String, dynamic> req) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Request Details',
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.w700)),
            const Divider(height: 20),
            _detailRow('Student', req['student_name']?.toString() ?? 'N/A'),
            _detailRow('Student ID', req['student_id']?.toString() ?? ''),
            _detailRow('Subject',
                req['display_name']?.toString() ?? req['subject']?.toString() ?? ''),
            _detailRow('Instructor',
                req['instructor_name']?.toString() ?? req['dr_name']?.toString() ?? ''),
            _detailRow('Amount', '${req['transaction_amount'] ?? 0} EGP'),
            _detailRow('Payment Type', req['payment_type']?.toString() ?? ''),
            _detailRow('Transaction Date', req['transaction_date']?.toString() ?? ''),
            _detailRow('Transaction Reference', req['transaction_reference']?.toString() ?? ''),
            _detailRow('Request Date', req['request_date']?.toString() ?? ''),
            if (req['approved_date'] != null &&
                req['approved_date'].toString().isNotEmpty)
              _detailRow('Approved Date', req['approved_date'].toString()),
            if (req['approved_by'] != null &&
                req['approved_by'].toString().isNotEmpty)
              _detailRow('Approved By', req['approved_by'].toString()),
            _detailRow('Notes', req['notes']?.toString() ?? ''),
          ],
        ),
      ),
    );
  }

  Widget _shareCard(int amount, Map<String, int> shares) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Share Split (Total: $amount EGP)',
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.w700)),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: _readonlyField('Center Share', '${shares['center']} EGP'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _readonlyField(
                      'Instructor Share', '${shares['instructor']} EGP'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _readonlyField(String label, String value) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: AppColors.background,
      ),
      child: Text(value, style: AppTextStyles.bodyMedium),
    );
  }

  Widget _detailRow(String label, String value) {
    if (value.isEmpty || value == '0' || value == 'null' || value == '0 EGP') {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value,
                style: AppTextStyles.bodyMedium
                    .copyWith(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _imageSection(bool hasImage) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('InstaPay Screenshot',
                style: AppTextStyles.titleMedium
                    .copyWith(fontWeight: FontWeight.w700)),
            const Divider(height: 20),
            if (hasImage)
              _imageLoading
                  ? const SizedBox(
                      height: 300,
                      child: Center(child: CircularProgressIndicator()))
                  : _imageBytes != null
                      ? GestureDetector(
                          onTap: _showFullImage,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              _imageBytes!,
                              height: 300,
                              width: double.infinity,
                              fit: BoxFit.contain,
                            ),
                          ),
                        )
                      : Container(
                          height: 200,
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.broken_image_outlined,
                                    size: 48, color: AppColors.textHint),
                                SizedBox(height: 8),
                                Text('Failed to load image'),
                              ],
                            ),
                          ),
                        )
            else
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.image_not_supported_outlined,
                          size: 40, color: AppColors.textHint),
                      SizedBox(height: 8),
                      Text('No image uploaded',
                          style: TextStyle(color: AppColors.textHint)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showFullImage() {
    if (_imageBytes == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(_imageBytes!, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _processing ? null : _reject,
            icon: _processing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.close_rounded),
            label: const Text('Reject'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: FilledButton.icon(
            onPressed: _processing ? null : _approve,
            icon: _processing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_rounded),
            label: const Text('Approve'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
      ],
    );
  }
}
