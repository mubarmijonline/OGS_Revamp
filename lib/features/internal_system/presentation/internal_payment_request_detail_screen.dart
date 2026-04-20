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

/// Detail page for a single payment request.
/// Shows all fields + instapay image, editable share split, decline reason.
class InternalPaymentRequestDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> request;
  const InternalPaymentRequestDetailScreen({super.key, required this.request});

  @override
  ConsumerState<InternalPaymentRequestDetailScreen> createState() =>
      _InternalPaymentRequestDetailScreenState();
}

class _InternalPaymentRequestDetailScreenState
    extends ConsumerState<InternalPaymentRequestDetailScreen> {
  bool _processing = false;
  bool _actionTaken = false;
  Uint8List? _imageBytes;
  bool _imageLoading = false;

  late TextEditingController _centerShareCtrl;
  late TextEditingController _instructorShareCtrl;

  @override
  void initState() {
    super.initState();
    final amount =
        int.tryParse(widget.request['money_paid']?.toString() ?? '0') ??
            0;
    final shares = _calcShares(widget.request, amount);
    _centerShareCtrl =
        TextEditingController(text: shares['center'].toString());
    _instructorShareCtrl =
        TextEditingController(text: shares['instructor'].toString());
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

  @override
  void dispose() {
    _centerShareCtrl.dispose();
    _instructorShareCtrl.dispose();
    super.dispose();
  }

  String get _status {
    final flag = widget.request['approved_flag'] ?? widget.request['flag'];
    if (flag == 1 || flag == true) return 'Approved';
    if (flag == 0 || flag == false) return 'Rejected';
    return 'Pending';
  }

  bool get _isPending => _status == 'Pending';

  Color _statusColor(String s) {
    switch (s) {
      case 'Approved':
        return AppColors.approvedText;
      case 'Rejected':
        return AppColors.rejectedText;
      default:
        return AppColors.pendingText;
    }
  }

  Map<String, int> _calcShares(Map<String, dynamic> req, int amount) {
    final perValue = req['per_value']?.toString() ?? '';
    final centerShareRaw =
        int.tryParse(req['center_share']?.toString() ?? '0') ?? 0;
    int centerShare;
    if (perValue == 'Percentage') {
      centerShare = (amount * centerShareRaw / 100).round();
    } else if (perValue == 'Value') {
      centerShare = centerShareRaw;
    } else {
      centerShare = 0;
    }
    return {'center': centerShare, 'instructor': amount - centerShare};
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
    final id = widget.request.safeGetInt('payment_request_id');
    if (id == 0) return;

    final centerShare = int.tryParse(_centerShareCtrl.text) ?? 0;
    final instructorShare = int.tryParse(_instructorShareCtrl.text) ?? 0;
    final amount =
        int.tryParse(widget.request['money_paid']?.toString() ?? '0') ??
            0;

    if (centerShare < 0 || instructorShare < 0) {
      _snack('Shares must be >= 0', error: true);
      return;
    }
    if (centerShare + instructorShare != amount) {
      _snack('Shares must equal total amount ($amount)', error: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Approve Payment Request', style: AppTextStyles.titleLarge),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Center share: $centerShare EGP'),
            Text('Instructor share: $instructorShare EGP'),
            const SizedBox(height: 8),
            Text('Confirm approval?',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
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
      final res = await repo.approvePayment(
        paymentRequestId: id,
        approve: true,
        centerSharePlus: centerShare,
        instructorSharePlus: instructorShare,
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
    final id = widget.request.safeGetInt('payment_request_id');
    if (id == 0) return;

    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title:
            Text('Reject Payment Request', style: AppTextStyles.titleLarge),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Student: ${widget.request['student_name'] ?? 'N/A'}'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(
                labelText: 'Decline reason (required)',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                  content: Text('Please enter a decline reason'),
                  behavior: SnackBarBehavior.floating,
                ));
                return;
              }
              Navigator.pop(ctx, true);
            },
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
      final res = await repo.approvePayment(
        paymentRequestId: id,
        approve: false,
        declineReason: reasonCtrl.text.trim(),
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
    final id = req.safeGetInt('payment_request_id');
    final status = _status;
    final sColor = _statusColor(status);
    final imageUrl = req['instapay_image_path']?.toString() ?? '';
    final hasImage = imageUrl.isNotEmpty && imageUrl != 'null';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text('Payment Request #$id',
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
                _shareSection(req),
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
            _detailRow('Subject', req['display_name']?.toString() ?? ''),
            _detailRow('Instructor', req['instructor_name']?.toString() ?? req['dr_name']?.toString() ?? ''),
            _detailRow('Amount', '${req['transaction_amount'] ?? req['money_paid'] ?? 0} EGP'),
            _detailRow('Payment Type', req['payment_type']?.toString() ?? ''),
            _detailRow('Transaction Status', req['transaction_status']?.toString() ?? ''),
            _detailRow('Transaction Date', req['transaction_date']?.toString() ?? ''),
            _detailRow('Transaction Reference', req['transaction_reference']?.toString() ?? ''),
            _detailRow('Request Date', req['request_date']?.toString() ?? ''),
            if (req['approved_date'] != null && req['approved_date'].toString().isNotEmpty)
              _detailRow('Approved Date', req['approved_date'].toString()),
            if (req['approved_by'] != null && req['approved_by'].toString().isNotEmpty)
              _detailRow('Approved By', req['approved_by'].toString()),
            if (req['reason'] != null && req['reason'].toString().isNotEmpty)
              _detailRow('Decline Reason', req['reason'].toString()),
            _detailRow('Notes', req['notes']?.toString() ?? ''),
          ],
        ),
      ),
    );
  }

  Widget _shareSection(Map<String, dynamic> req) {
    final amount =
        int.tryParse(req['money_paid']?.toString() ?? '0') ?? 0;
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
                  child: TextField(
                    controller: _centerShareCtrl,
                    decoration: InputDecoration(
                      labelText: 'Center Share',
                      suffixText: 'EGP',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _recalcInstructor(amount),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _instructorShareCtrl,
                    decoration: InputDecoration(
                      labelText: 'Instructor Share',
                      suffixText: 'EGP',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _recalcCenter(amount),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _recalcInstructor(int total) {
    final center = int.tryParse(_centerShareCtrl.text) ?? 0;
    _instructorShareCtrl.text = (total - center).toString();
  }

  void _recalcCenter(int total) {
    final instructor = int.tryParse(_instructorShareCtrl.text) ?? 0;
    _centerShareCtrl.text = (total - instructor).toString();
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
