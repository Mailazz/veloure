import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/status.dart';
import '../../data/providers.dart';
import '../../data/v4.dart';
import 'payment_proof_form.dart';

/// Boost: 3 steps (plan -> pay -> status)
class BoostScreen extends ConsumerStatefulWidget {
  final String listingId;
  const BoostScreen({super.key, required this.listingId});
  @override
  ConsumerState<BoostScreen> createState() => _BoostScreenState();
}

class _BoostScreenState extends ConsumerState<BoostScreen> {
  int _step = 1;
  String? _plan;
  DateTime? _ends;
  bool _freeBusy = false;

  @override
  void initState() {
    super.initState();
    MoneyRepo().boostEnds(widget.listingId).then((d) {
      if (mounted && d != null) setState(() => _ends = d);
    }).catchError((_) {});
  }

  Future<void> _free() async {
    setState(() => _freeBusy = true);
    try {
      await MoneyRepo().claimFreeBoost(widget.listingId);
      ref.invalidate(boostIdsP);
      ref.invalidate(myProfileP);
      if (mounted) {
        toast(context, 'Your listing is Featured for 3 days.');
        context.pop();
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _freeBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sa = ref.watch(settingsP);
    final me = ref.watch(myProfileP).valueOrNull;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Feature listing'),
          Expanded(
            child: sa.when(
              loading: () => Center(child: CircularProgressIndicator(color: V.maroon)),
              error: (e, _) => ErrorState(friendlyError(e), onRetry: () => ref.invalidate(settingsP)),
              data: (s) {
                final plans = s.boostPlans;
                BoostPlan? plan;
                for (final p in plans) {
                  if (p.id == _plan) plan = p;
                }
                return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 40), children: [
                  StepDots(_step, 3),
                  const SizedBox(height: 18),
                  if (_ends != null && _step == 1) ...[
                    InfoCard('Already Featured until ${dMon(_ends!)}. A new boost starts after it ends.', icon: VI.star),
                    const SizedBox(height: 16),
                  ],
                  if (_step == 1) ...[
                    Text('Get more views', style: ts(16, w: FontWeight.w500)),
                    const SizedBox(height: 6),
                    Text('Featured listings appear higher in search and on Home, with a Featured tag.', style: ts(12, w: FontWeight.w300, color: V.muted, h: 1.5)),
                    const SizedBox(height: 18),
                    if (plans.isEmpty)
                      const InfoCard('Boost plans are not open yet. Please try later.', title: 'Not available')
                    else
                      for (final p in plans)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GestureDetector(
                            onTap: () => setState(() => _plan = p.id),
                            child: Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: _plan == p.id ? V.pinkCard : V.bg,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _plan == p.id ? V.maroon : V.chipBorder),
                              ),
                              child: Row(children: [
                                Expanded(child: Text('${p.days} days', style: ts(14, w: FontWeight.w500))),
                                Text(money(p.price), style: ts(14, w: FontWeight.w500, color: V.maroon)),
                              ]),
                            ),
                          ),
                        ),
                    const SizedBox(height: 14),
                    PillButton('CONTINUE', onPressed: plan == null ? null : () => setState(() => _step = 2)),
                    if (s.proOn && me?.isPro == true) ...[
                      const SizedBox(height: 12),
                      PillButton('USE MY FREE PRO BOOST', outline: true, loading: _freeBusy, onPressed: _free),
                    ],
                  ] else if (_step == 2 && plan != null) ...[
                    Text('Pay ${money(plan.price)} for ${plan.days} days', style: ts(16, w: FontWeight.w500)),
                    const SizedBox(height: 18),
                    PaymentProofForm(
                      purpose: 'boost',
                      amount: plan.price,
                      refId: widget.listingId,
                      planId: plan.id,
                      onSubmitted: (_) => setState(() => _step = 3),
                    ),
                  ] else ...[
                    const SizedBox(height: 20),
                    Center(child: Icon(VI.clock, size: 52, color: V.maroon)),
                    const SizedBox(height: 16),
                    Center(child: Text('Payment received', style: ts(16, w: FontWeight.w500))),
                    const SizedBox(height: 10),
                    const Center(child: StatusChip('Pending', 'pending')),
                    const SizedBox(height: 18),
                    Text('We will check your payment and switch on the boost. You will get a notification.',
                        textAlign: TextAlign.center, style: ts(12.5, w: FontWeight.w300, h: 1.6, color: V.muted)),
                    const SizedBox(height: 22),
                    PillButton('SEE STATUS', onPressed: () => context.go('/submissions')),
                  ],
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
