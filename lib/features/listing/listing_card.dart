import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/v4.dart';
import '../../core/widgets/status.dart';

/// Photo par chhota patla RENT / SALE / RENT · SALE label.
class ModeLabel extends StatelessWidget {
  final String text;
  const ModeLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.88),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(text, style: ts(6.5, w: FontWeight.w300, ls: 1.2, color: V.maroon)),
        );
}

class PriceLine extends StatelessWidget {
  final Listing l;
  final double size;
  const PriceLine(this.l, {super.key, this.size = 12});
  @override
  Widget build(BuildContext context) {
    final parts = <InlineSpan>[];
    if (l.isForRent && l.rentPrice != null) {
      parts.add(TextSpan(text: '${money(l.rentPrice)} / day', style: ts(size, w: FontWeight.w600, color: V.maroon)));
    }
    if (l.isForSale && l.salePrice != null) {
      if (parts.isNotEmpty) parts.add(TextSpan(text: '  ·  ', style: ts(size, color: V.muted)));
      parts.add(TextSpan(text: money(l.salePrice), style: ts(size, w: FontWeight.w600, color: V.ink)));
    }
    return Text.rich(TextSpan(children: parts), maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

class HeartButton extends ConsumerWidget {
  final String listingId;
  final double size;
  const HeartButton(this.listingId, {super.key, this.size = 34});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fav = ref.watch(favIdsP).contains(listingId);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        try {
          await ref.read(favIdsP.notifier).toggle(listingId);
        } catch (e) {
          if (context.mounted) toast(context, friendlyError(e), error: true);
        }
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), shape: BoxShape.circle),
        child: Icon(fav ? VI.heartFill : VI.heart, size: size * 0.52, color: V.maroon),
      ),
    );
  }
}

class ListingCard extends ConsumerWidget {
  final Listing l;
  final double? width;
  const ListingCard(this.l, {super.key, this.width});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = (l.brandType == 'named' ? (l.brand ?? '').trim() : '');
    return GestureDetector(
      onTap: () => context.push('/listing/${l.id}'),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(fit: StackFit.expand, children: [
                  NetImage(l.coverUrl),
                  Positioned(left: 10, top: 10, child: ModeLabel(l.modeLabel)),
                  if (l.status == 'on_rent')
                    Positioned(
                      left: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.55), borderRadius: BorderRadius.circular(20)),
                        child: Text('ON RENT', style: ts(7.5, w: FontWeight.w500, ls: 1.4, color: Colors.white)),
                      ),
                    ),
                  Positioned(right: 8, top: 8, child: HeartButton(l.id)),
                ]),
              ),
            ),
            const SizedBox(height: 7),
            Text(l.title.isEmpty ? 'Untitled' : l.title,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, w: FontWeight.w500)),
            if (brand.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(brand.toUpperCase(),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(9, w: FontWeight.w600, ls: 1.2, color: V.maroon)),
              ),
            const SizedBox(height: 3),
            PriceLine(l, size: 11),
          ],
        ),
      ),
    );
  }
}

class SliverListingGrid extends StatelessWidget {
  final List<Listing> items;
  const SliverListingGrid(this.items, {super.key});
  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, mainAxisSpacing: 20, crossAxisSpacing: 14, childAspectRatio: 0.58),
          delegate: SliverChildBuilderDelegate((c, i) => ListingCard(items[i]), childCount: items.length),
        ),
      );
}

class GridSkeleton extends StatelessWidget {
  final int count;
  const GridSkeleton({super.key, this.count = 4});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 20,
          crossAxisSpacing: 14,
          childAspectRatio: 0.58,
          children: List.generate(
              count,
              (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                    Expanded(child: Skeleton(radius: 18, width: double.infinity)),
                    SizedBox(height: 8),
                    Skeleton(width: 100, height: 10, radius: 5),
                    SizedBox(height: 6),
                    Skeleton(width: 70, height: 10, radius: 5),
                  ])),
        ),
      );
}


/// Explore: Instagram jaisa, sirf photo. Koi price/brand/title/heart nahi. Tap karo to poori detail khulti hai.
class ExploreTile extends StatelessWidget {
  final Listing l;
  const ExploreTile(this.l, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => context.push('/listing/${l.id}'),
        child: Stack(fit: StackFit.expand, children: [
          NetImage(l.coverUrl),
          if (l.video != null)
            const Positioned(
              right: 6,
              top: 6,
              child: Icon(VI.play, size: 18, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
            )
          else if (l.photos.length > 1)
            const Positioned(
              right: 6,
              top: 6,
              child: Icon(VI.image, size: 17, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
            ),
        ]),
      );
}

class SliverExploreGrid extends StatelessWidget {
  final List<Listing> items;
  const SliverExploreGrid(this.items, {super.key});
  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.78),
          delegate: SliverChildBuilderDelegate((c, i) => ExploreTile(items[i]), childCount: items.length),
        ),
      );
}

class ExploreSkeleton extends StatelessWidget {
  const ExploreSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
          childAspectRatio: 0.78,
          children: List.generate(9, (_) => const Skeleton(radius: 0, width: double.infinity)),
        ),
      );
}
