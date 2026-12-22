import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/media.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/status.dart';
import '../../data/providers.dart';
import '../../data/v4.dart';
import 'payment_proof_form.dart';

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key});
  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  bool _loading = true;
  String? _err;
  Submission? _last;
  Submission? _fee; // unused fee payment
  Picked? _front, _back, _selfie;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final r = await Future.wait([MoneyRepo().latestVerification(), MoneyRepo().pendingVerificationPayment()]);
      _last = r[0];
      _fee = r[1];
    } catch (e) {
      _err = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pick(int i) async {
    try {
      final p = await pickImage(ImageSource.gallery);
      if (p == null || !mounted) return;
      setState(() {
        if (i == 0) _front = p;
        if (i == 1) _back = p;
        if (i == 2) _selfie = p;
      });
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _submit() async {
    if (_front == null || _back == null || _selfie == null) {
      toast(context, 'Please add all 3 photos.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = MoneyRepo();
      final a = await repo.uploadDoc(_front!.bytes, _front!.ext);
      final b = await repo.uploadDoc(_back!.bytes, _back!.ext);
      final c = await repo.uploadDoc(_selfie!.bytes, _selfie!.ext);
      await repo.submitVerification(a, b, c, paymentId: _fee?.id);
      if (!mounted) return;
      toast(context, 'Sent! We will review it soon.');
      _front = _back = _selfie = null;
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _slot(String label, Picked? p, int i) => Expanded(
        child: GestureDetector(
          onTap: _busy ? null : () => _pick(i),
          child: Column(children: [
            Container(
              height: 110,
              decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: p == null
                  ? Center(child: Icon(VI.camera, color: V.maroon, size: 26))
                  : SizedBox.expand(child: Image.memory(p.bytes, fit: BoxFit.cover)),
            ),
            const SizedBox(height: 6),
            Text(label, style: ts(10.5, w: FontWeight.w400, color: p == null ? V.muted : V.maroon), textAlign: TextAlign.center),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(myProfileP).valueOrNull;
    final settings = ref.watch(settingsP).valueOrNull ?? const AppSettings();
    final feeOn = settings.verifFeeOn && settings.verifFee > 0;
    final pending = _last?.status == 'pending';
    final verified = me?.isVerified == true;
    final needsFee = feeOn && _fee == null;
    final total = feeOn ? 3 : 2;

    Widget body;
    if (_loading) {
      body = Center(child: CircularProgressIndicator(color: V.maroon));
    } else if (_err != null) {
      body = ErrorState(_err!, onRetry: _load);
    } else if (verified) {
      body = ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 20),
        Center(child: Icon(VI.shield, size: 56, color: V.maroon)),
        const SizedBox(height: 16),
        Center(child: Text('You are verified', style: ts(18, w: FontWeight.w500))),
        const SizedBox(height: 8),
        Center(child: StatusChip('Approved', 'approved')),
        const SizedBox(height: 18),
        Text('Your Verified badge shows on your profile and listings. Buyers and renters trust verified members more.',
            textAlign: TextAlign.center, style: ts(12.5, w: FontWeight.w300, h: 1.6, color: V.muted)),
      ]);
    } else if (pending) {
      body = ListView(padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 20),
        Center(child: Icon(VI.clock, size: 52, color: V.maroon)),
        const SizedBox(height: 16),
        Center(child: Text('We are reviewing your request', style: ts(16, w: FontWeight.w500))),
        const SizedBox(height: 10),
        Center(child: StatusChip('Pending', 'pending')),
        const SizedBox(height: 18),
        Text('Sent ${relTime(_last!.createdAt)}. This usually takes 1 to 2 days. We will notify you.',
            textAlign: TextAlign.center, style: ts(12.5, w: FontWeight.w300, h: 1.6, color: V.muted)),
        const SizedBox(height: 22),
        PillButton('BACK TO PROFILE', outline: true, onPressed: () => context.pop()),
      ]);
    } else {
      body = ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 40), children: [
        StepDots(needsFee ? 1 : (feeOn ? 2 : 1), total),
        const SizedBox(height: 18),
        if (_last?.status == 'rejected') ...[
          InfoCard(_last!.note ?? 'Please try again with clearer photos.', icon: VI.warning, title: 'Last request was not approved'),
          const SizedBox(height: 16),
        ],
        if (needsFee) ...[
          Text('Pay the verification fee', style: ts(16, w: FontWeight.w500)),
          const SizedBox(height: 6),
          Text('One-time fee: ${money(settings.verifFee)}. You pay it directly to Veloure.', style: ts(12, w: FontWeight.w300, color: V.muted, h: 1.5)),
          const SizedBox(height: 18),
          PaymentProofForm(purpose: 'verification', amount: settings.verifFee, onSubmitted: (_) {
            toast(context, 'Payment sent. Now add your documents.');
            _load();
          }),
        ] else ...[
          Text('Get your Verified badge', style: ts(16, w: FontWeight.w500)),
          const SizedBox(height: 6),
          Text('Add a photo of the front and back of your CNIC, and a selfie holding it.', style: ts(12, w: FontWeight.w300, color: V.muted, h: 1.5)),
          if (_fee != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Text('Fee payment: '),
              StatusChip(_fee!.status == 'approved' ? 'Approved' : 'Pending', _fee!.status),
            ]),
          ],
          const SizedBox(height: 18),
          Row(children: [_slot('CNIC front', _front, 0), const SizedBox(width: 10), _slot('CNIC back', _back, 1), const SizedBox(width: 10), _slot('Selfie with CNIC', _selfie, 2)]),
          const SizedBox(height: 18),
          const InfoCard('Your documents are private. Only Veloure admins can see them, and they are deleted 30 days after we decide. We never save your CNIC number.',
              icon: VI.lock, title: 'Your privacy'),
          const SizedBox(height: 22),
          PillButton('SUBMIT FOR REVIEW', loading: _busy, onPressed: _submit),
        ],
      ]);
    }

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Verified badge'),
          Expanded(child: body),
        ]),
      ),
    );
  }
}
