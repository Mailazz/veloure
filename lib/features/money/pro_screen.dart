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

/// Pro plan: flag OFF ho to ye screen kahin se bhi nahi khulti.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key});
  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  bool _paying = false;
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    final sa = ref.watch(settingsP);
    final me = ref.watch(myProfileP).valueOrNull;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Veloure Pro'),
          Expanded(
            child: sa.when(
              loading: () => Center(child: CircularProgressIndicator(color: V.maroon)),
              error: (e, _) => ErrorState(friendlyError(e), onRetry: () => ref.invalidate(settingsP)),
              data: (s) {
                if (!s.proOn) return const EmptyState('This plan is not available right now.', icon: VI.star);
                return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 40), children: [
                  if (me?.isPro == true) ...[
                    InfoCard('Your Pro plan is active until ${dMonYear(me!.proUntil!)}.', icon: VI.check, title: 'You are Pro'),
                    const SizedBox(height: 16),
                  ],
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(color: V.brand, borderRadius: BorderRadius.circular(22)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('PRO', style: ts(11, w: FontWeight.w600, ls: 4, color: Colors.white70)),
                      const SizedBox(height: 8),
                      Text('${money(s.proPrice)} / month', style: ts(24, w: FontWeight.w300, color: Colors.white)),
                      const SizedBox(height: 16),
                      for (final t in ['No limit on active listings', '1 free boost every month', 'Stats for each listing: views, saves, chats'])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(children: [
                            const Icon(VI.check, size: 16, color: Colors.white),
                            const SizedBox(width: 10),
                            Expanded(child: Text(t, style: ts(12.5, w: FontWeight.w300, color: Colors.white))),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 22),
                  if (_sent) ...[
                    const Center(child: StatusChip('Pending', 'pending')),
                    const SizedBox(height: 14),
                    Text('We will check your payment and switch on Pro. You will get a notification.',
                        textAlign: TextAlign.center, style: ts(12.5, w: FontWeight.w300, h: 1.6, color: V.muted)),
                    const SizedBox(height: 18),
                    PillButton('SEE STATUS', onPressed: () => context.go('/submissions')),
                  ] else if (!_paying)
                    PillButton(me?.isPro == true ? 'RENEW FOR 30 DAYS' : 'GET PRO', onPressed: () => setState(() => _paying = true))
                  else
                    PaymentProofForm(purpose: 'pro', amount: s.proPrice, onSubmitted: (_) => setState(() => _sent = true)),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
