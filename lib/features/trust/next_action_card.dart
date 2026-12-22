import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../data/v4.dart';

/// Home par: "What to do next" - sirf ek card, ek button.
class NextActionCard extends ConsumerWidget {
  const NextActionCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(nextActionP).valueOrNull;
    if (a == null || a.kind == 'none') return const SizedBox.shrink();
    String title, body, cta, route;
    switch (a.kind) {
      case 'requests':
        title = 'You have ${a.count} request${a.count == 1 ? '' : 's'} to review';
        body = 'Reply soon so renters are not kept waiting.';
        cta = 'REVIEW';
        route = '/requests?tab=0';
        break;
      case 'due':
        title = '${a.count} rental${a.count == 1 ? ' is' : 's are'} due soon';
        body = 'Check the return time and mark it returned in chat.';
        cta = 'OPEN';
        route = '/requests?tab=0';
        break;
      case 'review':
        title = 'Rate your experience';
        body = 'Your review helps others. It shows once both of you have reviewed.';
        cta = 'RATE NOW';
        route = '/requests?tab=1';
        break;
      case 'verify':
        title = 'Get your Verified badge';
        body = 'Verified members get more chats and can list more.';
        cta = 'GET VERIFIED';
        route = '/verify';
        break;
      case 'list':
        title = 'List your first dress';
        body = 'It takes 3 minutes. Add photos, price and publish.';
        cta = 'ADD LISTING';
        route = '/create';
        break;
      default:
        return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('WHAT TO DO NEXT', style: ts(9.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
              const SizedBox(height: 6),
              Text(title, style: ts(13.5, w: FontWeight.w500)),
              const SizedBox(height: 3),
              Text(body, style: ts(11, w: FontWeight.w300, color: V.muted, h: 1.4)),
            ]),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => context.push(route),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: V.brand, borderRadius: BorderRadius.circular(20)),
              child: Text(cta, style: ts(10, w: FontWeight.w600, ls: 1.4, color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Internet na ho to upar patti.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: V.dark ? const Color(0xFF3A2F33) : V.ink,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(VI.warning, size: 14, color: Colors.white),
          const SizedBox(width: 8),
          Text('No internet. Showing what we have.', style: ts(11, color: Colors.white)),
        ]),
      );
}
