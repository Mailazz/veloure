import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../format.dart';
import '../theme.dart';
import '../../data/repos.dart';
import 'common.dart';

/// Report: reason chips + optional details. type = listing | user | message
Future<void> showReportSheet(BuildContext context, String type, String targetId) async {
  String? reason;
  final details = TextEditingController();
  bool busy = false;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('REPORT', style: ts(14, w: FontWeight.w600, ls: 4, color: V.maroon)),
          const SizedBox(height: 6),
          Text('Tell us what is wrong. Reports are anonymous.', style: ts(12, w: FontWeight.w300, color: V.muted)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in kReportReasons) VChip(r, selected: reason == r, onTap: () => setS(() => reason = r)),
          ]),
          const SizedBox(height: 14),
          VField(controller: details, hint: 'More details (optional)', maxLines: 3, minLines: 3),
          const SizedBox(height: 16),
          PillButton('SUBMIT REPORT',
              loading: busy,
              onPressed: reason == null
                  ? null
                  : () async {
                      setS(() => busy = true);
                      try {
                        await ProfileRepo().report(type, targetId, reason!, details.text.trim().isEmpty ? null : details.text.trim());
                        if (c.mounted) Navigator.pop(c);
                        if (context.mounted) toast(context, 'Thanks. We will review this.');
                      } catch (e) {
                        setS(() => busy = false);
                        if (c.mounted) toast(c, friendlyError(e), error: true);
                      }
                    }),
        ]),
      ),
    ),
  );
  details.dispose();
}

Future<bool> confirmAndBlock(BuildContext context, String userId, String name) async {
  final ok = await confirmDialog(context,
      title: 'Block $name?',
      message: 'You will no longer see each other\'s listings or messages. You can unblock from Settings.',
      yes: 'BLOCK');
  if (!ok) return false;
  try {
    await ProfileRepo().block(userId);
    if (context.mounted) toast(context, '$name is blocked.');
    return true;
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e), error: true);
    return false;
  }
}

/// Payment ke baare me info box: app payment me shamil nahi hai.
class SafetyBox extends StatelessWidget {
  const SafetyBox({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('STAY SAFE', style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
          const SizedBox(height: 8),
          Text(
            'Veloure does not handle any payments. Agree on price, deposit and how to pay directly with the other person, and only pay once you are happy. '
            'Meet in a public place, check the item first, and never share card numbers or passwords.',
            style: ts(11.5, w: FontWeight.w300, h: 1.6),
          ),
        ]),
      );
}

/// Chat me payment / advance wale lafz (bhejne wale ko bhi aur paane wale ko bhi warning)
final kRiskyWords = RegExp(
    r'(advance|pehle paise|pehle payment|paise bhej|paisay bhej|send money|pay first|token money|western union|account number|account no|\biban\b|\botp\b|password|\bcvv\b|card number|\bcnic\b|easypaisa|easy paisa|jazzcash|jazz cash|sadapay|nayapay|\braast\b|bank transfer)',
    caseSensitive: false);

bool looksRisky(String t) => kRiskyWords.hasMatch(t) || RegExp(r'\d{12,}').hasMatch(t.replaceAll(RegExp(r'[\s-]'), ''));

/// v17: HAR request (rent request, ask to buy / message about an item) se pehle safety tips.
/// true = user ne padh kar "I UNDERSTAND" dabaya. CANCEL = request nahi jati.
Future<bool> ensureSafetyTipsSeen(BuildContext context) async {
  const key = 'veloure_safety_tips_seen'; // sirf record ke liye, ab skip nahi karta
  try {
    final sp = await SharedPreferences.getInstance();
    if (!context.mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Before you send this request', style: ts(15, w: FontWeight.w600)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Veloure only connects you with people. Payment happens directly between you two, so please:\n\n'
              '1. Never send money in advance before you have seen the item.\n'
              '2. Meet in a public place, or use a courier you trust.\n'
              '3. Check the item and its condition before you pay.\n'
              '4. Prefer people with the Verified badge (CNIC checked) and good reviews.\n'
              '5. Accept the rental agreement and add condition photos before handover.\n'
              '6. Never share OTP codes, passwords or card numbers.\n'
              '7. Report anyone who pushes for advance payment.',
              style: ts(12.5, w: FontWeight.w300, h: 1.55),
            ),
            const SizedBox(height: 14),
            const EmergencyBox(),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false), child: Text('CANCEL', style: ts(11, w: FontWeight.w600, color: V.muted, ls: 1.5))),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('I UNDERSTAND', style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5))),
        ],
      ),
    );
    if (ok == true) {
      await sp.setBool(key, true);
      return true;
    }
    return false;
  } catch (_) {
    return true; // prefs na chalein to user ko atakao mat
  }
}

/// Paane wale ko: unverified banda payment / advance ki baat kar raha hai
class RiskyMessageWarning extends StatelessWidget {
  const RiskyMessageWarning({super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE8C46A)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFF9A6B00)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Be careful: this person is not verified and is talking about payment. '
              'Never pay in advance before you see the item. Report them if they push.',
              style: ts(10.5, w: FontWeight.w400, color: const Color(0xFF6B4A00), h: 1.45),
            ),
          ),
        ]),
      );
}

// ---------------- Emergency / support ----------------

/// Veloure support ka email (app ka apna Gmail).
const kSupportEmail = 'veloure.rentals@gmail.com';

Future<void> callPolice(BuildContext context) async {
  final ok = await launchUrl(Uri.parse('tel:15'));
  if (!ok && context.mounted) toast(context, 'Could not open the phone app. Please dial 15.', error: true);
}

Future<void> emailSupport(BuildContext context, {String subject = 'Veloure support'}) async {
  final ok = await launchUrl(Uri(scheme: 'mailto', path: kSupportEmail, queryParameters: {'subject': subject}));
  if (!ok && context.mounted) toast(context, 'Could not open email. Write to $kSupportEmail', error: true);
}

/// Laal dabba: khatre me 15 (Police) call karo, baqi masle ke liye support ko email.
/// Light aur dark dono me same rang (saaf parhne ke liye).
class EmergencyBox extends StatelessWidget {
  const EmergencyBox({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFDECEC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE9A3A3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.emergency_outlined, size: 18, color: Color(0xFF9B1C1C)),
            const SizedBox(width: 8),
            Expanded(child: Text('Emergency or feeling unsafe?', style: ts(12.5, w: FontWeight.w600, color: const Color(0xFF7A1414)))),
          ]),
          const SizedBox(height: 6),
          Text(
            'If you are in danger, call 15 (Police) right away. For a problem with a member or a deal, '
            'email Veloure support at $kSupportEmail and also use Report in the app.',
            style: ts(11.5, w: FontWeight.w400, h: 1.5, color: const Color(0xFF5C1A1A)),
          ),
          Wrap(children: [
            TextButton.icon(
              onPressed: () => callPolice(context),
              icon: const Icon(Icons.call, size: 16, color: Color(0xFF9B1C1C)),
              label: Text('CALL 15', style: ts(11, w: FontWeight.w600, ls: 1.2, color: const Color(0xFF9B1C1C))),
            ),
            TextButton.icon(
              onPressed: () => emailSupport(context),
              icon: const Icon(Icons.mail_outline, size: 16, color: Color(0xFF9B1C1C)),
              label: Text('EMAIL SUPPORT', style: ts(11, w: FontWeight.w600, ls: 1.2, color: const Color(0xFF9B1C1C))),
            ),
          ]),
        ]),
      );
}
