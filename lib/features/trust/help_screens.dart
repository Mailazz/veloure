import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/safety.dart';

const _faq = <(String, String)>[
  ('How do I pay for a rental or a dress?', 'Veloure does not take any part in that payment. Agree on price, deposit and how to pay directly with the other person. Pay only when you are happy with the item.'),
  ('What does the Verified badge mean?', 'We checked the member\'s CNIC and a selfie by hand. It does not guarantee a deal, so still follow the safety tips.'),
  ('What is a Featured listing?', 'The owner paid Veloure to show the listing higher in search and on Home. Featured listings carry a Featured tag.'),
  ('How do I pay Veloure for a boost or badge?', 'Send the amount to the Easypaisa or JazzCash number shown in the app, then add the Transaction ID and a screenshot. We approve it by hand and notify you.'),
  ('What if the item is not as described?', 'Open the chat, tap the rental and choose "Report a problem". The other person has 48 hours to reply and Veloure reviews both sides.'),
  ('Why can\'t I see someone\'s pickup address?', 'It is private. The owner\'s exact address is shared only after a rent request is accepted.'),
  ('Why are reviews hidden at first?', 'After a rental both of you can review. Reviews show once both are in, or after 7 days, so nobody is pressured.'),
  ('How do I delete my account?', 'Settings, then Delete account. Your listings and chats are removed.'),
  ('How do I contact Veloure support?', 'Email veloure.rentals@gmail.com, or use Settings, then Contact support. In an emergency or if you are in danger, call 15 (Police) first.'),
];

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const ScreenTitle('Help'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
                GestureDetector(
                  onTap: () => context.push('/safety'),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(18)),
                    child: Row(children: [
                      Icon(VI.shield, color: V.maroon),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Safety Center', style: ts(13.5, w: FontWeight.w500))),
                      Icon(VI.forward, size: 16, color: V.muted),
                    ]),
                  ),
                ),
                const Heading('Common questions', padding: EdgeInsets.fromLTRB(0, 22, 0, 6)),
                for (final f in _faq)
                  Theme(
                    data: Theme.of(context).copyWith(dividerColor: V.divider),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 14),
                      title: Text(f.$1, style: ts(13, w: FontWeight.w500)),
                      iconColor: V.maroon,
                      children: [Align(alignment: Alignment.centerLeft, child: Text(f.$2, style: ts(12, w: FontWeight.w300, h: 1.6)))],
                    ),
                  ),
                const SizedBox(height: 18),
                TextLink('See the app tour again', onTap: () => context.push('/tour')),
              ]),
            ),
          ]),
        ),
      );
}

class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({super.key});
  Widget _tip(IconData i, String t, String d) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, color: V.maroon, size: 22),
          const SizedBox(width: 14),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: ts(13, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(d, style: ts(11.5, w: FontWeight.w300, h: 1.55, color: V.muted)),
          ])),
        ]),
      );
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const ScreenTitle('Safety Center'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 40), children: [
                const EmergencyBox(),
                const SizedBox(height: 16),
                const SafetyBox(),
                const SizedBox(height: 24),
                _tip(VI.shield, 'Prefer verified members', 'The Verified badge means we checked a CNIC and selfie.'),
                _tip(VI.camera, 'Take photos before and after', 'Add condition photos in the chat. They help if there is a problem.'),
                _tip(VI.lock, 'Keep your address private', 'Share your exact address only after you accept a request.'),
                _tip(VI.warning, 'Be careful with advance payments', 'Never send money to someone you have not met, or to a link someone sends you.'),
                _tip(VI.flag, 'Report anything strange', 'Use Report on a listing or profile, or "Report a problem" on a rental.'),
                _tip(VI.block, 'Block people who bother you', 'Blocked people cannot message you or see your listings.'),
                const SizedBox(height: 6),
                PillButton('BLOCKED PEOPLE', outline: true, onPressed: () => context.push('/blocked')),
              ]),
            ),
          ]),
        ),
      );
}

const _tourKey = 'veloure_tour_done';

Future<bool> tourDone() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(_tourKey) ?? false;
  } catch (_) {
    return true;
  }
}

class TourScreen extends StatefulWidget {
  const TourScreen({super.key});
  @override
  State<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends State<TourScreen> {
  final _pc = PageController();
  int _i = 0;

  @override
  void initState() {
    super.initState();
    // Dikhte hi "dekh liya" mark kar do, taake back dabane par bhi dobara na aaye
    SharedPreferences.getInstance().then((sp) => sp.setBool(_tourKey, true)).catchError((_) => false);
  }
  static const _slides = <(IconData, String, String)>[
    (VI.search, 'Find or list a dress', 'Rent or buy dresses and accessories from people near you. Or list your own in minutes.'),
    (VI.chat, 'Chat and agree directly', 'Talk to the owner, agree on dates and price, and arrange payment between yourselves.'),
    (VI.shield, 'Stay safe', 'Look for the Verified badge, take photos before and after, and report anything strange.'),
  ];

  Future<void> _done() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_tourKey, true);
    } catch (_) {}
    if (mounted) context.canPop() ? context.pop() : context.go('/home');
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _done, child: Text('SKIP', style: ts(12, w: FontWeight.w600, ls: 2, color: V.maroon)))),
            Expanded(
              child: PageView(
                controller: _pc,
                onPageChanged: (v) => setState(() => _i = v),
                children: [
                  for (final s in _slides)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 36),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(color: V.pinkCard, shape: BoxShape.circle),
                          child: Icon(s.$1, size: 48, color: V.maroon),
                        ),
                        const SizedBox(height: 32),
                        Text(s.$2, textAlign: TextAlign.center, style: ts(22, w: FontWeight.w600)),
                        const SizedBox(height: 14),
                        Text(s.$3, textAlign: TextAlign.center, style: ts(14.5, w: FontWeight.w400, h: 1.7, color: V.ink)),
                      ]),
                    ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var k = 0; k < _slides.length; k++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: k == _i ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(color: k == _i ? V.maroon : V.chipBorder, borderRadius: BorderRadius.circular(4)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),
              child: PillButton(_i == _slides.length - 1 ? 'GET STARTED' : 'NEXT', onPressed: () {
                if (_i == _slides.length - 1) {
                  _done();
                } else {
                  _pc.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                }
              }),
            ),
          ]),
        ),
      );
}
