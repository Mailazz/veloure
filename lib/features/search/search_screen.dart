import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/repos.dart';
import '../listing/listing_card.dart';
import 'filter_sheet.dart';

/// Home ke category tiles yahan preset bhejte hain.
final searchPresetP = StateProvider<SearchFilters?>((ref) => null);

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _q = TextEditingController();
  final _scroll = ScrollController();
  SearchFilters _f = SearchFilters();
  List<Listing> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _more = false;
  String? _err;
  Timer? _deb;
  List<String> _popular = [];
  List<String> _recent = [];
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    _boot();
  }

  Future<void> _boot() async {
    try {
      final sp = await SharedPreferences.getInstance();
      _recent = sp.getStringList('recent_searches') ?? [];
    } catch (_) {}
    try {
      _popular = await ListingRepo().popularTerms();
    } catch (_) {}
    final preset = ref.read(searchPresetP);
    if (preset != null) {
      _f = preset;
      ref.read(searchPresetP.notifier).state = null;
    }
    _run();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      _f.q = _q.text;
      final r = await ListingRepo().search(_f);
      if (!mounted || gen != _gen) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _err = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _more || _items.length >= _total) return;
    setState(() => _more = true);
    final gen = _gen;
    try {
      final r = await ListingRepo().search(_f, offset: _items.length);
      if (!mounted || gen != _gen) return;
      setState(() {
        _items = [..._items, ...r.items];
        _more = false;
      });
    } catch (_) {
      if (mounted) setState(() => _more = false);
    }
  }

  Future<void> _remember(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    _recent.remove(q);
    _recent.insert(0, q);
    if (_recent.length > 8) _recent = _recent.sublist(0, 8);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList('recent_searches', _recent);
    } catch (_) {}
  }

  void _onChanged(String _) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 400), _run);
    setState(() {});
  }

  Future<void> _openFilters() async {
    _f.q = _q.text;
    final r = await showFilterSheet(context, _f);
    if (r != null) {
      _f = r;
      _run();
    }
  }

  static const _catWords = {
    'men', 'women', 'kids', 'bags', 'old age', 'footwear', 'accessories',
    'men footwear', 'women footwear', 'women accessories',
  };

  /// Ek line me horizontal scroll: All + categories + popular (occasion / brand).
  Widget _chipRow() {
    final terms = _popular.where((t) => !_catWords.contains(t.toLowerCase())).toList();
    final q = _q.text.trim().toLowerCase();
    final chips = <Widget>[
      VChip('All', selected: _f.category == null && q.isEmpty, onTap: () {
        _q.clear();
        _f.category = null;
        _run();
      }),
      for (final e in kCategories.entries)
        VChip(e.value, selected: _f.category == e.key, onTap: () {
          setState(() => _f.category = _f.category == e.key ? null : e.key);
          _run();
        }),
      for (final t in terms)
        VChip(cap(t), selected: q == t.toLowerCase(), onTap: () {
          if (q == t.toLowerCase()) {
            _q.clear();
          } else {
            _q.text = t;
            _remember(t);
          }
          _run();
        }),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: chips.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Center(child: chips[i]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Home se naya preset aaye to apply karo
    ref.listen<SearchFilters?>(searchPresetP, (_, p) {
      if (p != null) {
        _f = p;
        ref.read(searchPresetP.notifier).state = null;
        _run();
      }
    });
    final n = _f.activeCount;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(children: [
            Expanded(
              child: VField(
                controller: _q,
                hint: 'Search dresses, brands, occasions',
                radius: 25,
                height: 48,
                prefix: const Icon(VI.search, size: 20, color: V.muted),
                action: TextInputAction.search,
                onChanged: _onChanged,
                onSubmitted: (v) {
                  _remember(v);
                  _run();
                },
                suffix: _q.text.isEmpty
                    ? null
                    : GestureDetector(
                        onTap: () {
                          _q.clear();
                          _run();
                        },
                        child: const Icon(VI.close, size: 18, color: V.muted)),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _openFilters,
              child: Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: n > 0 ? V.maroon : V.fill, shape: BoxShape.circle),
                  child: Icon(VI.sliders, size: 22, color: n > 0 ? Colors.white : V.maroon),
                ),
                if (n > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: Colors.white, shape: BoxShape.circle, border: Border.all(color: V.maroon)),
                      child: Text('$n', style: ts(9.5, w: FontWeight.w600, color: V.maroon)),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        _chipRow(),
        Expanded(
          child: RefreshIndicator(
            color: V.maroon,
            onRefresh: _run,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (_loading)
                  const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 4), child: ExploreSkeleton()))
                else if (_err != null)
                  SliverFillRemaining(hasScrollBody: false, child: ErrorState(_err!, onRetry: _run))
                else if (_items.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      n > 0 || _q.text.isNotEmpty
                          ? 'Nothing matches your search.\nTry fewer filters or another word.'
                          : 'No listings yet.',
                      icon: VI.search,
                      action: n > 0 ? 'CLEAR FILTERS' : null,
                      onAction: () {
                        _f = SearchFilters();
                        _run();
                      },
                    ),
                  )
                else
                  SliverExploreGrid(_items),
                if (_more)
                  const SliverToBoxAdapter(
                      child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: V.maroon))))),
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
