import 'package:flutter/material.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';

Future<SearchFilters?> showFilterSheet(BuildContext context, SearchFilters current) {
  return showModalBottomSheet<SearchFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _FilterSheet(initial: current.copy()),
  );
}

class _FilterSheet extends StatefulWidget {
  final SearchFilters initial;
  const _FilterSheet({required this.initial});
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late SearchFilters f = widget.initial;
  late final _min = TextEditingController(text: moneyText(f.min));
  late final _max = TextEditingController(text: moneyText(f.max));
  final _brand = TextEditingController();

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    _brand.dispose();
    super.dispose();
  }

  void _toggle(List<String> list, String v) {
    setState(() => list.contains(v) ? list.remove(v) : list.add(v));
  }

  // ---------- ui helpers (New Listing form jaisa) ----------
  Widget _label(String t, {String? hint}) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 22, 0, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.toUpperCase(), style: ts(12.5, w: FontWeight.w700, ls: 2, color: V.maroon)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(hint, style: ts(11, w: FontWeight.w300, color: V.muted))),
        ]),
      );

  /// Ek line me horizontal scroll, chhote chips
  Widget _hRow(List<Widget> chips) => SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: chips.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Center(child: chips[i]),
        ),
      );

  Widget _chips(Iterable<MapEntry<String, String>> items, bool Function(String) sel, void Function(String) tap) => _hRow([
        for (final e in items) VChip(e.value, compact: true, selected: sel(e.key), onTap: () => tap(e.key)),
      ]);

  Widget _dot(Color? c) => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: c ?? V.bg,
          shape: BoxShape.circle,
          border: Border.all(color: V.chipBorder),
        ),
        child: c == null ? Icon(Icons.palette_outlined, size: 14, color: V.maroon) : null,
      );

  /// Gol, halka grey box: Colour aur Dates dono isi ko use karte hain
  Widget _box({required Widget leading, required String text, required bool active, required VoidCallback onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(25)),
          child: Row(children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(13, w: active ? FontWeight.w500 : FontWeight.w300, color: active ? V.ink : V.muted)),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, color: V.maroon),
          ]),
        ),
      );

  Widget _colourBox() {
    final cs = f.colours;
    final shown = cs.take(3).toList();
    final Widget leading = shown.isEmpty
        ? _dot(null)
        : SizedBox(
            width: 24.0 + (shown.length - 1) * 14,
            height: 24,
            child: Stack(children: [
              for (var i = 0; i < shown.length; i++) Positioned(left: i * 14.0, child: _dot(swatchColor(shown[i]))),
            ]),
          );
    return _box(
      leading: leading,
      text: cs.isEmpty ? 'Choose colour' : cs.join(', '),
      active: cs.isNotEmpty,
      onTap: _pickColours,
    );
  }

  /// Colour palette bottom sheet (ek ya zyada colour chun sakte ho)
  Future<void> _pickColours() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: V.chipBorder, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text('CHOOSE COLOUR', style: ts(13, w: FontWeight.w700, ls: 3, color: V.maroon)),
            const SizedBox(height: 4),
            Text('Pick one or more', style: ts(11, w: FontWeight.w300, color: V.muted)),
            const SizedBox(height: 16),
            Wrap(spacing: 14, runSpacing: 14, children: [
              for (final sw in kSwatches)
                GestureDetector(
                  onTap: () {
                    _toggle(f.colours, sw.name);
                    setSheet(() {});
                  },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: sw.color,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: f.colours.contains(sw.name) ? V.maroon : V.chipBorder,
                            width: f.colours.contains(sw.name) ? 2.5 : 1),
                      ),
                      child: f.colours.contains(sw.name)
                          ? Icon(Icons.check, size: 18, color: sw.color.computeLuminance() > 0.6 ? V.maroon : Colors.white)
                          : null,
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                        width: 52,
                        child: Text(sw.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ts(8.5, w: FontWeight.w400, color: V.muted))),
                  ]),
                ),
            ]),
            const SizedBox(height: 18),
            if (f.colours.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextLink('CLEAR COLOURS', color: V.muted, onTap: () {
                  setState(() => f.colours.clear());
                  setSheet(() {});
                }),
              ),
            const SizedBox(height: 8),
            PillButton('DONE', onPressed: () => Navigator.pop(c)),
          ]),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: (f.from != null && f.to != null) ? DateTimeRange(start: f.from!, end: f.to!) : null,
      builder: (c, child) => Theme(
          data: Theme.of(c).copyWith(colorScheme: Theme.of(c).colorScheme.copyWith(primary: V.brand)), child: child!),
    );
    if (r != null) {
      setState(() {
        f.from = r.start;
        f.to = r.end;
      });
    }
  }

  void _apply() {
    f.min = parseMoney(_min.text);
    f.max = parseMoney(_max.text);
    Navigator.pop(context, f);
  }

  bool _saving = false;

  /// Abhi ke filters ko alert bana do
  Future<void> _saveAlert() async {
    if (_saving) return;
    f.min = parseMoney(_min.text);
    f.max = parseMoney(_max.text);
    if (f.q.trim().isEmpty && f.category == null && f.max == null) {
      toast(context, 'Pick a category, type a word or set a max price first.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ListingRepo().saveSearch(f);
      if (mounted) {
        toast(context, 'Alert saved. We will notify you about new matches.');
        _apply();
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDates = f.from != null && f.to != null;
    return Column(children: [
      const SizedBox(height: 10),
      Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: V.chipBorder, borderRadius: BorderRadius.circular(2)))),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
        child: Row(children: [
          Text('FILTERS', style: ts(14, w: FontWeight.w700, ls: 4, color: V.maroon)),
          const Spacer(),
          TextLink('RESET', color: V.muted, onTap: () {
            setState(() {
              final q = f.q;
              f = SearchFilters(q: q);
              _min.clear();
              _max.clear();
              _brand.clear();
            });
          }),
        ]),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _label('Sort by'),
            _chips(
              const {'newest': 'Newest', 'price_asc': 'Price: low to high', 'price_desc': 'Price: high to low', 'saved': 'Most saved'}.entries,
              (k) => f.sort == k,
              (k) => setState(() => f.sort = k),
            ),
            _label('Type'),
            _chips(const {'rent': 'Rent', 'sale': 'Buy'}.entries, (k) => f.types?.contains(k) ?? false, (k) {
              setState(() {
                final t = [...(f.types ?? <String>[])];
                t.contains(k) ? t.remove(k) : t.add(k);
                f.types = t.isEmpty ? null : t;
              });
            }),
            _label('Seller', hint: 'Show items only from people with the Verified badge (CNIC checked)'),
            _chips(const {'verified': 'CNIC verified only'}.entries, (k) => f.verifiedOnly,
                (k) => setState(() => f.verifiedOnly = !f.verifiedOnly)),
            _label('Category'),
            _chips(kCategories.entries, (k) => f.category == k, (k) => setState(() => f.category = f.category == k ? null : k)),
            _label('Style'),
            _chips(kStyles.entries, (k) => f.style == k, (k) => setState(() => f.style = f.style == k ? null : k)),
            _label('Occasion', hint: 'Pick all that fit'),
            _chips(kOccasions.entries, (k) => f.occasions.contains(k), (k) => _toggle(f.occasions, k)),
            _label('Size', hint: 'Pick all that fit'),
            _chips([for (final s in kAllSizes) MapEntry(s, s)], (k) => f.sizes.contains(k), (k) => _toggle(f.sizes, k)),
            _label('Colour'),
            _colourBox(),
            _label('Condition'),
            _chips(kConditions.entries, (k) => f.conditions.contains(k), (k) => _toggle(f.conditions, k)),
            _label('City'),
            _chips([for (final c in kCities) MapEntry(c, c)], (k) => f.cities.contains(k), (k) => _toggle(f.cities, k)),
            _label('Brand', hint: 'Type a brand and tap add'),
            Row(children: [
              Expanded(child: VField(controller: _brand, hint: 'e.g. Khaadi', height: 46, onSubmitted: (_) => _addBrand())),
              const SizedBox(width: 8),
              TextLink('ADD', onTap: _addBrand),
            ]),
            if (f.brands.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _hRow([
                  for (final b in f.brands)
                    VChip('${cap(b)}  ✕', compact: true, selected: true, onTap: () => setState(() => f.brands.remove(b))),
                ]),
              ),
            _label('Price (Rs)'),
            Row(children: [
              Expanded(child: MoneyField(controller: _min, hint: 'Min', height: 46)),
              const SizedBox(width: 12),
              Expanded(child: MoneyField(controller: _max, hint: 'Max', height: 46)),
            ]),
            _label('Available on dates'),
            Row(children: [
              Expanded(
                child: _box(
                  leading: Icon(Icons.calendar_today_outlined, size: 20, color: V.maroon),
                  text: hasDates ? '${dMon(f.from!)} - ${dMon(f.to!)}' : 'Any dates',
                  active: hasDates,
                  onTap: _pickDates,
                ),
              ),
              if (f.from != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: TextLink('CLEAR', color: V.muted, onTap: () => setState(() {
                        f.from = null;
                        f.to = null;
                      })),
                ),
            ]),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PillButton('SHOW RESULTS', onPressed: _apply),
          const SizedBox(height: 10),
          TextLink(_saving ? 'SAVING...' : 'SAVE THIS SEARCH AS AN ALERT', onTap: _saveAlert),
        ]),
      ),
    ]);
  }

  void _addBrand() {
    final b = _brand.text.trim().toLowerCase();
    if (b.isEmpty) return;
    setState(() {
      if (!f.brands.contains(b)) f.brands.add(b);
      _brand.clear();
    });
  }
}
