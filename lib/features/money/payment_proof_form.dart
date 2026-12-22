import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/media.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/status.dart';
import '../../data/v4.dart';

/// Veloure ki apni fee ka manual payment: number dikhao, TID + screenshot lo, admin approve karega.
class PaymentProofForm extends ConsumerStatefulWidget {
  final String purpose; // boost | verification | pro
  final int amount;
  final String? refId;
  final String? planId;
  final String buttonLabel;
  final ValueChanged<String> onSubmitted; // payment id
  const PaymentProofForm({
    super.key,
    required this.purpose,
    required this.amount,
    this.refId,
    this.planId,
    this.buttonLabel = 'SUBMIT PAYMENT',
    required this.onSubmitted,
  });
  @override
  ConsumerState<PaymentProofForm> createState() => _PaymentProofFormState();
}

class _PaymentProofFormState extends ConsumerState<PaymentProofForm> {
  String _method = 'easypaisa';
  final _tid = TextEditingController();
  Picked? _shot;
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _tid.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final p = await pickImage(ImageSource.gallery);
      if (p != null && mounted) setState(() => _shot = p);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _submit() async {
    final t = _tid.text.trim();
    if (t.length < 6) {
      setState(() => _err = 'Enter the Transaction ID from your payment message.');
      return;
    }
    if (_shot == null) {
      setState(() => _err = 'Please add a screenshot of your payment.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final path = await MoneyRepo().uploadProof(_shot!.bytes, _shot!.ext);
      final id = await MoneyRepo().submitPayment(
        purpose: widget.purpose,
        refId: widget.refId,
        planId: widget.planId,
        method: _method,
        tid: t,
        shot: path,
      );
      if (mounted) widget.onSubmitted(id);
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sa = ref.watch(settingsP);
    return sa.when(
      loading: () => Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: V.maroon))),
      error: (e, _) => ErrorState(friendlyError(e), onRetry: () => ref.invalidate(settingsP)),
      data: (s) {
        if (!s.hasPaymentNumber) {
          return const InfoCard('Payments are not open yet. Please try again in a little while.', title: 'Not available');
        }
        final methods = <String>[
          if (s.easypaisa.isNotEmpty) 'easypaisa',
          if (s.jazzcash.isNotEmpty) 'jazzcash',
        ];
        if (!methods.contains(_method)) _method = methods.first;
        final number = s.numberFor(_method);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('1. SEND ${money(widget.amount).toUpperCase()}', style: ts(11, w: FontWeight.w600, ls: 2, color: V.maroon)),
          const SizedBox(height: 10),
          if (methods.length > 1)
            Wrap(spacing: 8, children: [
              for (final m in methods)
                VChip(m == 'easypaisa' ? 'Easypaisa' : 'JazzCash', selected: _method == m, onTap: () => setState(() => _method = m)),
            ]),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(number, style: ts(18, w: FontWeight.w500, ls: 1)),
                  if (s.accountTitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(s.accountTitle, style: ts(11.5, w: FontWeight.w300, color: V.muted)),
                  ],
                ]),
              ),
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: number));
                  if (context.mounted) toast(context, 'Number copied');
                },
                child: Text('COPY', style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5)),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          Text('2. ADD PROOF', style: ts(11, w: FontWeight.w600, ls: 2, color: V.maroon)),
          const SizedBox(height: 10),
          VField(controller: _tid, hint: 'Transaction ID (TID)', caps: TextCapitalization.characters),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _busy ? null : _pick,
            child: Container(
              height: _shot == null ? 90 : 160,
              width: double.infinity,
              decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(18)),
              clipBehavior: Clip.antiAlias,
              child: _shot == null
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(VI.image, color: V.maroon, size: 26),
                      const SizedBox(height: 6),
                      Text('Add payment screenshot', style: ts(12, w: FontWeight.w400, color: V.muted)),
                    ])
                  : Image.memory(Uint8List.fromList(_shot!.bytes), fit: BoxFit.cover),
            ),
          ),
          if (_err != null) ...[
            const SizedBox(height: 12),
            Text(_err!, style: ts(12, w: FontWeight.w400, color: const Color(0xFF8A1D2F))),
          ],
          const SizedBox(height: 18),
          PillButton(widget.buttonLabel, loading: _busy, onPressed: _submit),
          const SizedBox(height: 10),
          Text('Veloure checks every payment by hand. You will see the status under "Verification & payments".',
              style: ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.5)),
        ]);
      },
    );
  }
}
