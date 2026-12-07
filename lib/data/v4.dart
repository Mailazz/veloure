import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'providers.dart';
import 'repos.dart';

int _n(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
List<Map<String, dynamic>> _rows(dynamic r) =>
    (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String fileHash(Uint8List bytes) => md5.convert(bytes).toString();

// ---------------------------------------------------------------- settings
class BoostPlan {
  final String id;
  final int days, price;
  const BoostPlan(this.id, this.days, this.price);
}

class AppSettings {
  final String easypaisa, jazzcash, accountTitle;
  final List<BoostPlan> boostPlans;
  final bool verifFeeOn;
  final int verifFee;
  final bool proOn;
  final int proPrice;
  final bool commissionOn;
  final num commissionPercent;
  final int reportThreshold;
  const AppSettings({
    this.easypaisa = '',
    this.jazzcash = '',
    this.accountTitle = '',
    this.boostPlans = const [],
    this.verifFeeOn = false,
    this.verifFee = 0,
    this.proOn = false,
    this.proPrice = 0,
    this.commissionOn = false,
    this.commissionPercent = 0,
    this.reportThreshold = 3,
  });

  bool get hasPaymentNumber => easypaisa.isNotEmpty || jazzcash.isNotEmpty;
  String numberFor(String method) => method == 'easypaisa' ? easypaisa : jazzcash;

  factory AppSettings.fromRows(List<Map<String, dynamic>> rows) {
    final m = <String, dynamic>{for (final r in rows) r['key'].toString(): r['value']};
    Map<String, dynamic> obj(String k) =>
        m[k] is Map ? Map<String, dynamic>.from(m[k] as Map) : <String, dynamic>{};
    final pm = obj('payment_methods');
    final vf = obj('verification_fee');
    final pro = obj('pro_plan');
    final com = obj('commission');
    final plans = <BoostPlan>[];
    if (m['boost_plans'] is List) {
      for (final p in (m['boost_plans'] as List)) {
        if (p is Map) plans.add(BoostPlan(p['id'].toString(), _n(p['days']), _n(p['price'])));
      }
    }
    return AppSettings(
      easypaisa: (pm['easypaisa'] ?? '').toString(),
      jazzcash: (pm['jazzcash'] ?? '').toString(),
      accountTitle: (pm['account_title'] ?? '').toString(),
      boostPlans: plans,
      verifFeeOn: vf['enabled'] == true,
      verifFee: _n(vf['price']),
      proOn: pro['enabled'] == true,
      proPrice: _n(pro['price_monthly']),
      commissionOn: com['enabled'] == true,
      commissionPercent: com['percent'] is num ? com['percent'] as num : 0,
      reportThreshold: _n(m['report_autohide_threshold'] ?? 3),
    );
  }
}

final settingsP = FutureProvider<AppSettings>((ref) async {
  final r = await db.from('app_settings').select();
  return AppSettings.fromRows(_rows(r));
});

// ------------------------------------------------------------ submissions
class Submission {
  final String kind, id, status;
  final String? note, reason;
  final int? amount;
  final String? refId;
  final bool againstMe;
  final DateTime createdAt;
  Submission({
    required this.kind,
    required this.id,
    required this.status,
    this.note,
    this.reason,
    this.amount,
    this.refId,
    this.againstMe = false,
    required this.createdAt,
  });
  factory Submission.fromJson(Map<String, dynamic> j) => Submission(
        kind: j['kind'].toString(),
        id: j['id'].toString(),
        status: j['status'].toString(),
        note: j['note']?.toString(),
        reason: j['reason']?.toString(),
        amount: j['amount'] == null ? null : _n(j['amount']),
        refId: j['ref_id']?.toString(),
        againstMe: j['against_me'] == true,
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );

  String get title {
    switch (kind) {
      case 'verification':
        return 'Verified badge request';
      case 'payment_boost':
        return 'Boost payment';
      case 'payment_verification':
        return 'Verification fee';
      case 'payment_pro':
        return 'Veloure Pro payment';
      case 'dispute':
        return againstMe ? 'Problem reported about you' : 'Problem you reported';
      case 'report':
        return 'Report you sent';
    }
    return 'Request';
  }

  String get statusLabel {
    switch (status) {
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      case 'resolved':
        return 'Resolved';
      case 'dismissed':
        return 'Closed';
      case 'upheld':
        return 'Action taken';
      case 'open':
        return kind == 'report' ? 'Under review' : 'Open';
      case 'expired':
        return 'Expired';
    }
    return 'Pending';
  }
}

class NextAction {
  final String kind;
  final int count;
  const NextAction(this.kind, this.count);
}

// ------------------------------------------------------------------- repos
class MoneyRepo {
  static const _videoMime = {
    'mp4': 'video/mp4',
    'm4v': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    '3gp': 'video/3gpp',
    'mkv': 'video/x-matroska',
  };
  String _mime(String e) => _videoMime[e] ?? 'image/$e';

  Future<String> _upload(String bucket, Uint8List bytes, String ext, {String? folder}) async {
    final e = ext.toLowerCase() == 'jpeg' ? 'jpg' : ext.toLowerCase();
    final path = '${folder ?? myId}/${DateTime.now().microsecondsSinceEpoch}.$e';
    await db.storage.from(bucket).uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: _mime(e), upsert: false));
    return path;
  }

  Future<String> uploadProof(Uint8List b, String ext) => _upload('payment-proofs', b, ext);
  Future<String> uploadDoc(Uint8List b, String ext) => _upload('verification', b, ext);

  Future<String> submitPayment({
    required String purpose,
    String? refId,
    String? planId,
    required String method,
    required String tid,
    required String shot,
  }) async {
    final r = await db.rpc('submit_manual_payment', params: {
      'p_purpose': purpose,
      'p_ref': refId,
      'p_plan': planId,
      'p_method': method,
      'p_tid': tid.trim(),
      'p_shot': shot,
    });
    return r.toString();
  }

  Future<String> submitVerification(String front, String back, String selfie, {String? paymentId}) async {
    final r = await db.rpc('submit_verification',
        params: {'p_front': front, 'p_back': back, 'p_selfie': selfie, 'p_payment': paymentId});
    return r.toString();
  }

  Future<Submission?> latestVerification() async {
    final r = await db
        .from('verification_requests')
        .select('id, status, reject_reason, created_at')
        .eq('user_id', myId)
        .order('created_at', ascending: false)
        .limit(1);
    final l = _rows(r);
    if (l.isEmpty) return null;
    final j = l.first;
    return Submission.fromJson({
      'kind': 'verification',
      'id': j['id'],
      'status': j['status'],
      'note': j['reject_reason'],
      'created_at': j['created_at'],
    });
  }

  Future<Submission?> pendingVerificationPayment() async {
    final r = await db
        .from('manual_payments')
        .select('id, status, amount, created_at')
        .eq('user_id', myId)
        .eq('purpose', 'verification')
        .inFilter('status', ['pending', 'approved'])
        .order('created_at', ascending: false)
        .limit(5);
    final used = await db.from('verification_requests').select('payment_id').eq('user_id', myId);
    final usedIds = _rows(used).map((e) => e['payment_id']?.toString()).toSet();
    for (final j in _rows(r)) {
      if (!usedIds.contains(j['id'].toString())) {
        return Submission.fromJson({
          'kind': 'payment_verification',
          'id': j['id'],
          'status': j['status'],
          'amount': j['amount'],
          'created_at': j['created_at'],
        });
      }
    }
    return null;
  }

  Future<List<Submission>> mySubmissions() async {
    final r = await db.rpc('my_submissions');
    return (r as List).map((e) => Submission.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<NextAction> nextAction() async {
    final r = await db.rpc('next_action');
    final m = Map<String, dynamic>.from(r as Map);
    return NextAction(m['kind'].toString(), _n(m['count']));
  }

  Future<Set<String>> activeBoostIds() async {
    final r = await db.from('active_boosts').select('listing_id');
    return _rows(r).map((e) => e['listing_id'].toString()).toSet();
  }

  Future<DateTime?> boostEnds(String listingId) async {
    final r = await db.from('active_boosts').select('ends_at').eq('listing_id', listingId).limit(1);
    final l = _rows(r);
    return l.isEmpty ? null : _dt(l.first['ends_at']);
  }

  Future<void> claimFreeBoost(String listingId) => db.rpc('claim_free_boost', params: {'p_listing': listingId});

  Future<Map<String, dynamic>> listingStats(String id) async =>
      Map<String, dynamic>.from(await db.rpc('listing_stats', params: {'p_listing': id}) as Map);

  Future<String?> pickupAddress(String listingId) async {
    final r = await db.rpc('get_pickup_address', params: {'p_listing': listingId});
    return r?.toString();
  }

  Future<void> savePickupAddress(String listingId, String? addr) async {
    final a = addr?.trim() ?? '';
    if (a.isEmpty) {
      await db.from('listing_private').delete().eq('listing_id', listingId);
    } else {
      await db.from('listing_private').upsert({'listing_id': listingId, 'pickup_address': a});
    }
  }

  // before / after photos
  Future<List<Map<String, dynamic>>> rentalChecks(String requestId) async {
    final r = await db
        .from('rental_checks')
        .select()
        .eq('rent_request_id', requestId)
        .order('created_at');
    return _rows(r);
  }

  Future<void> addRentalCheck(String requestId, String type, List<(Uint8List, String)> photos) async {
    final paths = <String>[];
    for (final p in photos) {
      paths.add(await _upload('rental-checks', p.$1, p.$2, folder: requestId));
    }
    await db.rpc('add_rental_check', params: {'p_request': requestId, 'p_type': type, 'p_photos': paths});
  }

  /// Apna upload kiya hua proof hatao (server check karta hai ke tumne hi add kiya tha)
  Future<void> removeRentalMedia(String checkId, String path) async {
    await db.rpc('remove_rental_media', params: {'p_check': checkId, 'p_path': path});
    try {
      await db.storage.from('rental-checks').remove([path]);
    } catch (_) {
      // file ka asli delete na ho to bhi record hat chuka hai
    }
  }

  Future<String> signed(String bucket, String path) =>
      db.storage.from(bucket).createSignedUrl(path, 900);

  // disputes
  Future<void> reportProblem(String requestId, String reason, String desc, List<(Uint8List, String)> media) async {
    final paths = <String>[];
    for (final p in media) {
      paths.add(await _upload('rental-checks', p.$1, p.$2, folder: requestId));
    }
    await db.rpc('report_problem',
        params: {'p_request': requestId, 'p_reason': reason, 'p_desc': desc, 'p_media': paths});
  }

  Future<List<Map<String, dynamic>>> disputesFor(String requestId) async {
    final r = await db.from('disputes').select().eq('rent_request_id', requestId).order('created_at');
    return _rows(r);
  }

  Future<Map<String, dynamic>?> dispute(String id) async {
    final r = await db.from('disputes').select().eq('id', id).maybeSingle();
    return r == null ? null : Map<String, dynamic>.from(r);
  }

  Future<void> replyDispute(String id, String text, String requestId, List<(Uint8List, String)> media) async {
    final paths = <String>[];
    for (final p in media) {
      paths.add(await _upload('rental-checks', p.$1, p.$2, folder: requestId));
    }
    await db.rpc('dispute_reply', params: {'p_id': id, 'p_text': text, 'p_media': paths});
  }

  Future<List<String>> homeBestIds() async {
    final r = await db.rpc('home_best_sellers');
    return _rows(r).map((e) => e['id'].toString()).toList();
  }
}

class AdminRepo {
  Future<Map<String, dynamic>> dashboard() async =>
      Map<String, dynamic>.from(await db.rpc('admin_dashboard') as Map);

  Future<List<Map<String, dynamic>>> queue(String kind) async {
    switch (kind) {
      case 'verifications':
        return _rows(await db
            .from('verification_requests')
            .select('*, u:profiles!verification_requests_user_id_fkey(id, username, full_name, avatar_url, city, created_at)')
            .eq('status', 'pending')
            .order('created_at'));
      case 'payments':
        return _rows(await db
            .from('manual_payments')
            .select('*, u:profiles!manual_payments_user_id_fkey(id, username, full_name, avatar_url)')
            .eq('status', 'pending')
            .order('created_at'));
      case 'disputes':
        return _rows(await db
            .from('disputes')
            .select('*, rep:profiles!disputes_reporter_id_fkey(id, username, full_name), ag:profiles!disputes_against_id_fkey(id, username, full_name)')
            .eq('status', 'open')
            .order('created_at'));
      case 'reports':
        return _rows(await db
            .from('reports')
            .select('*, rep:profiles!reports_reporter_id_fkey(id, username, full_name)')
            .eq('status', 'open')
            .order('created_at'));
    }
    return [];
  }

  Future<void> reviewVerification(String id, bool ok, {String? reason}) =>
      db.rpc('admin_review_verification', params: {'p_id': id, 'p_approve': ok, 'p_reason': reason});
  Future<void> reviewPayment(String id, bool ok, {String? reason}) =>
      db.rpc('admin_review_payment', params: {'p_id': id, 'p_approve': ok, 'p_reason': reason});
  Future<void> resolveReport(String id, bool uphold, {String? note}) =>
      db.rpc('admin_resolve_report', params: {'p_id': id, 'p_uphold': uphold, 'p_note': note});
  Future<void> resolveDispute(String id, bool uphold, String note) =>
      db.rpc('admin_resolve_dispute', params: {'p_id': id, 'p_uphold': uphold, 'p_note': note});
  Future<void> setBan(String uid, bool ban, {String? reason}) =>
      db.rpc('admin_set_ban', params: {'p_user': uid, 'p_ban': ban, 'p_reason': reason});
  Future<void> setRestricted(String uid, bool on) =>
      db.rpc('admin_set_restricted', params: {'p_user': uid, 'p_on': on});
  Future<void> revokeVerification(String uid, String reason) =>
      db.rpc('admin_revoke_verification', params: {'p_user': uid, 'p_reason': reason});
  Future<void> setListingStatus(String id, String status, {String? note}) =>
      db.rpc('admin_set_listing_status', params: {'p_id': id, 'p_status': status, 'p_note': note});
  Future<void> setSetting(String key, dynamic value) =>
      db.rpc('admin_set_setting', params: {'p_key': key, 'p_value': value});

  Future<List<Map<String, dynamic>>> users(String? q, int offset) async =>
      _rows(await db.rpc('admin_list_users', params: {'p_q': q, 'p_limit': 30, 'p_offset': offset}));

  Future<List<Map<String, dynamic>>> listings(String? q, String? status, int offset) async {
    var f = db.from('listings').select(
        'id, title, status, owner_id, created_at, o:profiles!listings_owner_id_fkey(username, full_name)');
    if (status != null) f = f.eq('status', status);
    if (q != null && q.trim().isNotEmpty) f = f.ilike('title', '%${q.trim()}%');
    return _rows(await f.order('created_at', ascending: false).range(offset, offset + 29));
  }

  Future<List<Map<String, dynamic>>> audit(int offset) async => _rows(await db
      .from('admin_audit_log')
      .select('*, a:profiles!admin_audit_log_admin_id_fkey(username, full_name)')
      .order('created_at', ascending: false)
      .range(offset, offset + 49));

  /// 30 din purane CNIC/selfie: pehle Storage API se file hatao, phir DB path saaf karo.
  Future<int> purgeDue() async {
    final due = (await db.rpc('admin_due_purge')) as List;
    var n = 0;
    for (final d in due) {
      final m = Map<String, dynamic>.from(d as Map);
      final paths = (m['paths'] as List).map((e) => e.toString()).toList();
      if (paths.isNotEmpty) await db.storage.from('verification').remove(paths);
      await db.rpc('admin_mark_purged', params: {'p_id': m['id']});
      n++;
    }
    return n;
  }
}

// --------------------------------------------------------------- providers
final boostIdsP = FutureProvider<Set<String>>((ref) async {
  final uid = ref.watch(uidP).valueOrNull;
  if (uid == null) return <String>{};
  try {
    return await MoneyRepo().activeBoostIds();
  } catch (_) {
    return <String>{};
  }
});

final nextActionP = FutureProvider.autoDispose<NextAction?>((ref) async {
  final uid = ref.watch(uidP).valueOrNull;
  if (uid == null) return null;
  try {
    return await MoneyRepo().nextAction();
  } catch (_) {
    return null;
  }
});

final submissionsP = FutureProvider.autoDispose<List<Submission>>((ref) => MoneyRepo().mySubmissions());
final adminDashP = FutureProvider.autoDispose<Map<String, dynamic>>((ref) => AdminRepo().dashboard());

/// Internet hai ya nahi: har 20 second me halka sa check.
/// Ek baar fail hone par turant "No internet" nahi dikhata (slow server / wake-up par jhooti alarm hoti thi).
/// Lagatar 3 fail hon tabhi offline mana jata hai.
final onlineP = StreamProvider<bool>((ref) async* {
  var fails = 0;
  yield true;
  while (true) {
    var reached = true;
    try {
      await db.from('app_settings').select('key').limit(1).timeout(const Duration(seconds: 12));
    } catch (e) {
      final s = e.toString();
      reached = !(s.contains('SocketException') ||
          s.contains('ClientException') ||
          s.contains('TimeoutException') ||
          s.contains('Failed host lookup'));
    }
    fails = reached ? 0 : fails + 1;
    yield fails < 3;
    await Future<void>.delayed(Duration(seconds: fails > 0 ? 5 : 30));
  }
});
