import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';

class AvailabilityCalendar extends StatefulWidget {
  final List<({DateTime start, DateTime end})> booked;
  final DateTime? start;
  final DateTime? end;
  final bool selectable;
  final void Function(DateTime? start, DateTime? end)? onChanged;
  final void Function(String message)? onInvalid;
  const AvailabilityCalendar({
    super.key,
    required this.booked,
    this.start,
    this.end,
    this.selectable = true,
    this.onChanged,
    this.onInvalid,
  });
  @override
  State<AvailabilityCalendar> createState() => _AvailabilityCalendarState();
}

class _AvailabilityCalendarState extends State<AvailabilityCalendar> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool _isBooked(DateTime d) => widget.booked.any((b) => !d.isBefore(b.start) && !d.isAfter(b.end));

  bool _rangeHasBooked(DateTime a, DateTime b) {
    for (var d = a; !d.isAfter(b); d = d.add(const Duration(days: 1))) {
      if (_isBooked(d)) return true;
    }
    return false;
  }

  void _tap(DateTime d) {
    if (!widget.selectable || widget.onChanged == null) return;
    if (d.isBefore(_today) || _isBooked(d)) return;
    final s = widget.start;
    final e = widget.end;
    if (s == null || e != null) {
      widget.onChanged!(d, null);
    } else {
      if (d.isBefore(s)) {
        widget.onChanged!(d, null);
      } else if (_rangeHasBooked(s, d)) {
        widget.onInvalid?.call('Some of these days are already booked.');
        widget.onChanged!(d, null);
      } else {
        widget.onChanged!(s, d);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = DateTime(_month.year, _month.month, 1);
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first
    final cells = <Widget>[];
    for (int i = 0; i < lead; i++) {
      cells.add(const SizedBox());
    }
    for (int day = 1; day <= daysIn; day++) {
      final d = DateTime(_month.year, _month.month, day);
      final past = d.isBefore(_today);
      final booked = _isBooked(d);
      final s = widget.start;
      final e = widget.end;
      final isStart = s != null && d == s;
      final isEnd = e != null && d == e;
      final inRange = s != null && e != null && d.isAfter(s) && d.isBefore(e);
      Color? bg;
      Color fg = V.ink;
      if (isStart || isEnd) {
        bg = V.brand;
        fg = Colors.white;
      } else if (inRange) {
        bg = V.overlay;
        fg = V.maroon;
      } else if (booked) {
        bg = V.fill;
        fg = V.dark ? const Color(0xFF6E6165) : const Color(0xFFBBB0B3);
      } else if (past) {
        fg = V.dark ? const Color(0xFF5A4E52) : const Color(0xFFCFC6C8);
      }
      cells.add(GestureDetector(
        onTap: () => _tap(d),
        child: Container(
          margin: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(color: bg, shape: (isStart || isEnd) ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: (isStart || isEnd) ? null : BorderRadius.circular(10)),
          alignment: Alignment.center,
          child: Text('$day',
              style: ts(12, w: (isStart || isEnd) ? FontWeight.w600 : FontWeight.w400, color: fg,
                  deco: booked && !(isStart || isEnd) ? TextDecoration.lineThrough : null)),
        ),
      ));
    }
    final canPrev = _month.isAfter(DateTime(_today.year, _today.month));
    return Column(children: [
      Row(children: [
        IconButton(
            onPressed: canPrev ? () => setState(() => _month = DateTime(_month.year, _month.month - 1)) : null,
            icon: Icon(VI.back, size: 20, color: canPrev ? V.maroon : V.chipBorder)),
        Expanded(
            child: Center(child: Text(monthYear(_month).toUpperCase(), style: ts(11.5, w: FontWeight.w600, ls: 2, color: V.maroon)))),
        IconButton(
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
            icon: Icon(VI.forward, size: 20, color: V.maroon)),
      ]),
      Row(children: [
        for (final w in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
          Expanded(child: Center(child: Text(w, style: ts(10, w: FontWeight.w500, color: V.muted)))),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: cells,
      ),
    ]);
  }
}
