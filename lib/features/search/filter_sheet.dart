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
  late final _min = TextEditingController(text: f.min?.toString() ?? '');
  late final _max = TextEditingController(text: f.max?.toString() ?? '');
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

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
        child: Text(t.toUpperCase(), style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
      );

  Widget _chips(Iterable<MapEntry<String, String>> items, bool Function(String) sel, void Function(String) tap) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in items) VChip(e.value, selected: sel(e.key), onTap: () => tap(e.key)),
      ]);

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: (f.from != null && f.to != null) ? DateTimeRange(start: f.from!, end: f.to!) : null,
      builder: (c, child) => Theme(
          data: Theme.of(c).copyWith(colorScheme: Theme.of(c).colorScheme.copyWith(primary: V.maroon)), child: child!),
    );
    if (r != null) setState(() {
      f.from = r.start;
      f.to = r.end;
    });
  }

  void _apply() {
    f.min = int.tryParse(_min.text.trim());
    f.max = int.tryParse(_max.text.trim());
    Navigator.pop(context, f);
  }

  bool _saving = false;

  /// Abhi ke filters ko alert bana do
  Future<void> _saveAlert() async {
    if (_saving) return;
    f.min = int.tryParse(_min.text.trim());
    f.max = int.tryParse(_max.text.trim());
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
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
        child: Row(children: [
          Text('FILTERS', style: ts(14, w: FontWeight.w600, ls: 4, color: V.maroon)),
          const Spacer(),
          TextLink('RESET', color: V.muted, onTap: () {
            setState(() {
              final q = f.q;
              f = SearchFilters(q: q);
              _min.clear();
              _max.clear();
            });
          }),
        ]),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title('Sort by'),
            _chips(
              const {'newest': 'Newest', 'price_asc': 'Price: low to high', 'price_desc': 'Price: high to low', 'saved': 'Most saved'}.entries,
              (k) => f.sort == k,
              (k) => setState(() => f.sort = k),
            ),
            _title('Type'),
            _chips(const {'rent': 'Rent', 'sale': 'Buy'}.entries, (k) => f.types?.contains(k) ?? false, (k) {
              setState(() {
                final t = [...(f.types ?? <String>[])];
                t.contains(k) ? t.remove(k) : t.add(k);
                f.types = t.isEmpty ? null : t;
              });
            }),
            _title('Category'),
            _chips(kCategories.entries, (k) => f.category == k, (k) => setState(() => f.category = f.category == k ? null : k)),
            _title('Style'),
            _chips(kStyles.entries, (k) => f.style == k, (k) => setState(() => f.style = f.style == k ? null : k)),
            _title('Occasion'),
            _chips(kOccasions.entries, (k) => f.occasions.contains(k), (k) => _toggle(f.occasions, k)),
            _title('Size'),
            _chips([for (final s in kAllSizes) MapEntry(s, s)], (k) => f.sizes.contains(k), (k) => _toggle(f.sizes, k)),
            _title('Colour'),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final s in kSwatches)
                GestureDetector(
                  onTap: () => _toggle(f.colours, s.name),
                  child: Tooltip(
                    message: s.name,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: s.color,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: f.colours.contains(s.name) ? V.maroon : V.chipBorder,
                            width: f.colours.contains(s.name) ? 2.5 : 1),
                      ),
                      child: f.colours.contains(s.name)
                          ? Icon(Icons.check, size: 16, color: s.color.computeLuminance() > 0.6 ? V.maroon : Colors.white)
                          : null,
                    ),
                  ),
                ),
            ]),
            _title('Condition'),
            _chips(kConditions.entries, (k) => f.conditions.contains(k), (k) => _toggle(f.conditions, k)),
            _title('City'),
            _chips([for (final c in kCities) MapEntry(c, c)], (k) => f.cities.contains(k), (k) => _toggle(f.cities, k)),
            _title('Brand'),
            Row(children: [
              Expanded(child: VField(controller: _brand, hint: 'Type a brand and tap add', height: 46,
                  onSubmitted: (_) => _addBrand())),
              const SizedBox(width: 8),
              TextLink('ADD', onTap: _addBrand),
            ]),
            if (f.brands.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final b in f.brands) VChip('${cap(b)}  ✕', selected: true, onTap: () => setState(() => f.brands.remove(b))),
                ]),
              ),
            _title('Price (Rs)'),
            Row(children: [
              Expanded(child: VField(controller: _min, hint: 'Min', keyboard: TextInputType.number, height: 46)),
              const SizedBox(width: 12),
              Expanded(child: VField(controller: _max, hint: 'Max', keyboard: TextInputType.number, height: 46)),
            ]),
            _title('Available on dates'),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: _pickDates,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      (f.from != null && f.to != null) ? '${dMon(f.from!)} - ${dMon(f.to!)}' : 'Any dates',
                      style: ts(12.5, w: (f.from != null) ? FontWeight.w500 : FontWeight.w300, color: (f.from != null) ? V.ink : V.muted),
                    ),
                  ),
                ),
              ),
              if (f.from != null) TextLink('CLEAR', color: V.muted, onTap: () => setState(() {
                    f.from = null;
                    f.to = null;
                  })),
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
