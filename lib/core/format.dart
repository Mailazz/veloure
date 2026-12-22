import 'package:supabase_flutter/supabase_flutter.dart';

String money(num? v) {
  if (v == null) return 'Rs 0';
  final s = v.round().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final left = s.length - i;
    buf.write(s[i]);
    if (left > 1 && left % 3 == 1) buf.write(',');
  }
  return 'Rs ${buf.toString()}';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String dMon(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String dMonYear(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';
String two(int n) => n.toString().padLeft(2, '0');
String isoDate(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

DateTime parseDate(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2].substring(0, 2)));
}

/// 12-ghante ka time: 9:21 PM
String hm12(DateTime t) {
  final l = t.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '$h:${two(l.minute)} ${l.hour >= 12 ? 'PM' : 'AM'}';
}

/// Inbox time: today 9:21 PM, yesterday, weekday (this week), else date.
String chatTime(DateTime t) {
  final now = DateTime.now();
  final l = t.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(l.year, l.month, l.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return hm12(l);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return _days[l.weekday - 1];
  return dMon(l);
}

String relTime(DateTime t) {
  final d = DateTime.now().difference(t.toLocal());
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return dMon(t.toLocal());
}

String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String conditionLabel(String? c) {
  switch (c) {
    case 'new_with_tags':
      return 'New with tags';
    case 'like_new':
      return 'Like new';
    case 'good':
      return 'Good';
    case 'fair':
      return 'Fair';
  }
  return '';
}

String friendlyError(Object e) {
  // Supabase errors ka poora message lo (pehle regex comma par message kaat deta tha)
  if (e is PostgrestException) {
    final m = e.message;
    if (m.contains('exclusion') || m.contains('rent_no_overlap')) return 'These dates are already booked.';
    if (m.contains('row-level security') || m.contains('permission denied')) return 'Not allowed.';
    return m;
  }
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('rate limit') || m.contains('seconds') || e.statusCode == '429') {
      return 'Too many tries. Please wait a minute and try again.';
    }
    if (m.contains('expired') || (m.contains('invalid') && m.contains('token'))) {
      return 'That code is wrong or expired. Send a new code and try again.';
    }
    if (m.contains('phone') && (m.contains('provider') || m.contains('unsupported'))) {
      return 'Phone verification is not switched on yet.';
    }
    return e.message;
  }
  if (e is StorageException) {
    final m = e.message.toLowerCase();
    if (m.contains('mime') || m.contains('type')) return 'This file type is not allowed. Use a photo or a video.';
    if (m.contains('size') || m.contains('large')) return 'This file is too large.';
    return e.message;
  }
  final s = e.toString();
  final m = RegExp(r'message: ([^,}]+)').firstMatch(s);
  if (m != null) return m.group(1)!.trim();
  if (s.contains('SocketException') || s.contains('Failed host lookup') || s.contains('ClientException')) {
    return 'No internet connection. Please try again.';
  }
  if (s.contains('exclusion') || s.contains('rent_no_overlap')) return 'These dates are already booked.';
  return s.replaceFirst('Exception: ', '');
}
