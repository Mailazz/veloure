import 'package:flutter/material.dart';
import '../../data/models.dart';
import '../icons.dart';
import '../theme.dart';

Color _statusFg(String s) {
  switch (s) {
    case 'approved':
    case 'resolved':
    case 'upheld':
      return const Color(0xFF2E6B4A);
    case 'rejected':
    case 'expired':
      return const Color(0xFF8A1D2F);
    case 'dismissed':
      return V.muted;
  }
  return const Color(0xFF9A6A12);
}

Color _statusBg(String s) {
  switch (s) {
    case 'approved':
    case 'resolved':
    case 'upheld':
      return const Color(0xFFE6F2EA);
    case 'rejected':
    case 'expired':
      return const Color(0xFFF8E3E6);
    case 'dismissed':
      return V.fill;
  }
  return const Color(0xFFFBF1DC);
}

/// Pending / Approved / Rejected / Expired chip.
class StatusChip extends StatelessWidget {
  final String label;
  final String status;
  const StatusChip(this.label, this.status, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: _statusBg(status), borderRadius: BorderRadius.circular(20)),
        child: Text(label.toUpperCase(), style: ts(9.5, w: FontWeight.w600, ls: 1.2, color: _statusFg(status))),
      );
}

class InfoCard extends StatelessWidget {
  final String text;
  final IconData icon;
  final String? title;
  const InfoCard(this.text, {super.key, this.icon = VI.info, this.title});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: V.maroon),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) ...[
              Text(title!.toUpperCase(), style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
              const SizedBox(height: 6),
            ],
            Text(text, style: ts(11.5, w: FontWeight.w300, h: 1.6)),
          ])),
        ]),
      );
}

class VerifiedMark extends StatelessWidget {
  final double size;
  const VerifiedMark({super.key, this.size = 16});
  @override
  Widget build(BuildContext context) => Icon(VI.shield, size: size, color: V.maroon);
}

/// "Verified" / "Trusted" / "New member" chips for a profile.
class TrustBadges extends StatelessWidget {
  final Profile p;
  const TrustBadges(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    Widget chip(String t, {bool filled = false, IconData? icon}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: filled ? V.brand : V.pinkCard, borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) Icon(icon, size: 12, color: filled ? Colors.white : V.maroon),
            if (icon != null) const SizedBox(width: 4),
            Text(t.toUpperCase(),
                style: ts(9, w: FontWeight.w600, ls: 1.2, color: filled ? Colors.white : V.maroon)),
          ]),
        );
    if (p.isVerified) out.add(chip('Verified', filled: true, icon: VI.shield));
    if (p.isTrusted) out.add(chip('Trusted', icon: VI.star));
    if (p.isPro) out.add(chip('Pro'));
    final created = p.createdAt;
    if (created != null && DateTime.now().difference(created).inDays < 14) out.add(chip('New member'));
    if (p.completedRentals > 0) out.add(chip('${p.completedRentals} rentals'));
    if (out.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 6, children: out);
  }
}

/// Orange-ish "FEATURED" tag shown on boosted listings.
class FeaturedTag extends StatelessWidget {
  const FeaturedTag({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: V.brand, borderRadius: BorderRadius.circular(8)),
        child: Text('FEATURED', style: ts(8.5, w: FontWeight.w600, ls: 1.4, color: Colors.white)),
      );
}

/// Progress dots: "Step 2 of 3".
class StepDots extends StatelessWidget {
  final int step; // 1-based
  final int total;
  const StepDots(this.step, this.total, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 1; i <= total; i++) ...[
          Container(
            width: i == step ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
                color: i <= step ? V.maroon : V.chipBorder, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 6),
        ],
        const SizedBox(width: 6),
        Text('Step $step of $total', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
      ]);
}
