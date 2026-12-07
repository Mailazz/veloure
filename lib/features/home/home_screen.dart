import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/repos.dart';
import '../../data/v4.dart';
import '../listing/listing_card.dart';
import '../search/search_screen.dart';

final _bestP = FutureProvider.autoDispose<List<Listing>>((ref) {
  ref.watch(uidP);
  return ListingRepo().bestSellers();
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _sc = ScrollController();
  final _off = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      _off.value = _sc.hasClients ? _sc.offset : 0;
    });
  }

  @override
  void dispose() {
    _sc.dispose();
    _off.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(_bestP);
    ref.invalidate(boostIdsP);
    await ref.read(_bestP.future).catchError((_) => <Listing>[]);
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(notifUnreadP).valueOrNull ?? 0;
    final best = ref.watch(_bestP);
    final mq = MediaQuery.of(context);
    final top = mq.padding.top;
    final w = mq.size.width;
    final s = (w / 390).clamp(0.85, 1.15).toDouble();
    // hero poori screen nahi gheray: neeche ka content thora nazar aaye taake scroll ka pata chale
    final heroH = (mq.size.height * 0.70).clamp(400.0, 660.0).toDouble();

    return RefreshIndicator(
      color: V.maroon,
      edgeOffset: top + 40,
      onRefresh: _refresh,
      child: CustomScrollView(
        controller: _sc,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: heroH + top * 0.4,
              child: Stack(children: [
                const Positioned.fill(child: ColoredBox(color: Color(0xFF7A4B3A))),
                Positioned.fill(
                  child: Image.asset('assets/images/home_hero.jpg',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, 0.25),
                      filterQuality: FilterQuality.high),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black.withOpacity(0.45), Colors.transparent, Colors.black.withOpacity(0.30)],
                        stops: const [0, 0.42, 1],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: top + 14,
                  left: 16,
                  right: 16,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    _TopIcon(icon: VI.heart, onTap: () => context.push('/favourites')),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('VELOURE',
                            textAlign: TextAlign.center,
                            style: ts(17, w: FontWeight.w600, ls: 7, color: Colors.white)),
                      ),
                    ),
                    _TopIcon(icon: VI.bell, dot: unread > 0, onTap: () => context.push('/notifications')),
                  ]),
                ),
                // text top-right; scroll karne par halka sa fade hota hai
                Positioned(
                  top: top + 96,
                  right: 20,
                  width: w * 0.72,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _off,
                    builder: (_, o, child) => Opacity(
                      opacity: (1 - o / 170).clamp(0.0, 1.0).toDouble(),
                      child: Transform.translate(offset: Offset(0, -o * 0.25), child: child),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('RENT. BUY. SELL.',
                          textAlign: TextAlign.right,
                          style: ts(8.5 * s, w: FontWeight.w500, ls: 3, color: Colors.white)),
                      const SizedBox(height: 6),
                      Text('Dresses for every occasion,\nfrom real people.',
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          style: ts(12 * s, w: FontWeight.w300, color: Colors.white, h: 1.3)),
                    ]),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 28,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: best.maybeWhen(
              data: (l) => l.isEmpty
                  ? const SizedBox.shrink()
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('BEST SELLERS', style: ts(11, w: FontWeight.w600, ls: 2, color: V.maroon)),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 300,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: l.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 14),
                          itemBuilder: (c, i) => ListingCard(l[i], width: 150),
                        ),
                      ),
                    ]),
              orElse: () => const SizedBox.shrink(),
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 28, bottom: 120),
                child: SizedBox(
                  width: 200,
                  child: PillButton('LIST A DRESS', outline: true, height: 44, onPressed: () => context.push('/create')),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool dot;
  const _TopIcon({required this.icon, required this.onTap, this.dot = false});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), shape: BoxShape.circle),
          child: Stack(alignment: Alignment.center, children: [
            Icon(icon, size: 22, color: V.maroon),
            if (dot)
              Positioned(
                right: 9,
                top: 9,
                child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                        color: V.maroon, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5))),
              ),
          ]),
        ),
      );
}
