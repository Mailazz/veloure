import 'package:crypto/crypto.dart';
import 'dart:typed_data';
import '../core/data.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/env.dart';
import '../core/media.dart' show mimeFor, makeThumbnail;
import 'models.dart';

String get myId => db.auth.currentUser?.id ?? '';

/// v15: doosre users ke sirf ye public columns padhe ja sakte hain (role, is_banned, email wagera server par band).
const kPublicProfileCols =
    'id, username, full_name, avatar_url, bio, city, id_verified, is_verified, rating_avg, rating_count, created_at, completed_rentals, is_trusted';

const _listingSelect =
    '*, listing_media(*), profiles!listings_owner_id_fkey($kPublicProfileCols)';

/// Login par email abhi verify nahi hua (Supabase "Confirm email" ON hai).
class EmailNotConfirmed implements Exception {
  final String email;
  EmailNotConfirmed(this.email);
  @override
  String toString() => 'Please verify your email first. We sent a 6-digit code to $email.';
}

class AuthRepo {
  /// Login sirf email se (username se email dhoondne wala resolve_login hata diya gaya,
  /// woh kisi ka bhi email leak karta tha). Naam wahi rakha hai taake screens na tootein.
  Future<void> signInEmailOrUsername(String identifier, String password) async {
    final email = identifier.trim();
    if (!email.contains('@')) {
      throw Exception('Please log in with your email address.');
    }
    try {
      await db.auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('not confirmed')) {
        throw EmailNotConfirmed(email);
      }
      if (m.contains('invalid')) {
        throw Exception('Wrong email or password.');
      }
      rethrow;
    }
  }

  /// true = seedha session mil gaya (email confirm OFF); false = email par code gaya
  Future<bool> signUp(String email, String password, String username) async {
    final r = await db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'username': username.trim().toLowerCase()},
    );
    return r.session != null;
  }

  /// Sign up ke baad email me aaya 6-digit code. Sahi hone par user login ho jata hai.
  Future<void> verifySignupCode(String email, String code) =>
      db.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.signup);

  /// Phone verification: naye number par SMS code bhejo (Supabase Phone provider + SMS provider chahiye)
  Future<void> sendPhoneCode(String e164) => db.auth.updateUser(UserAttributes(phone: e164));

  /// SMS wala code verify. Kamyab hote hi server profile par phone_verified = true kar deta hai.
  Future<void> verifyPhoneCode(String e164, String code) =>
      db.auth.verifyOTP(phone: e164, token: code.trim(), type: OtpType.phoneChange);

  Future<bool> usernameAvailable(String u) async {
    final r = await db.rpc('username_available', params: {'u': u});
    return r == true;
  }

  Future<void> resetPassword(String email) =>
      db.auth.resetPasswordForEmail(email.trim(), redirectTo: kAuthRedirect);

  /// Email me aaya 6-digit code verify karo (link kholne ki zaroorat nahi)
  Future<void> verifyRecoveryCode(String email, String code) =>
      db.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.recovery);

  Future<void> updatePassword(String pw) =>
      db.auth.updateUser(UserAttributes(password: pw));

  Future<void> resendConfirmation(String email) =>
      db.auth.resend(type: OtpType.signup, email: email.trim());

  Future<void> signOut() => db.auth.signOut();

  /// Email + password wala account? (Google / Facebook wale ka password nahi hota)
  bool get hasPassword {
    final p = db.auth.currentUser?.appMetadata['providers'];
    if (p is List) return p.contains('email');
    return db.auth.currentUser?.appMetadata['provider'] == 'email';
  }

  String get myEmail => db.auth.currentUser?.email ?? '';

  /// Google / Facebook users: delete se pehle email par 6-digit code
  /// (Supabase "Magic Link" email template me {{ .Token }} hona chahiye)
  Future<void> sendDeleteCode() =>
      db.auth.signInWithOtp(email: myEmail, shouldCreateUser: false);

  Future<void> verifyDeleteCode(String code) =>
      db.auth.verifyOTP(email: myEmail, token: code.trim(), type: OtpType.email);

  /// Server password khud check karta hai. Result: 'deleted' | 'wrong_password' | 'too_many' | 'need_code'
  Future<String> deleteAccount({String? password}) async {
    final r = await db.rpc('delete_my_account', params: {'p_password': password});
    final res = r?.toString() ?? '';
    if (res == 'deleted') {
      try {
        await db.auth.signOut();
      } catch (_) {
        // account pehle hi delete ho chuka, logout ka error ignore
      }
    }
    return res;
  }
}

class ProfileRepo {
  Future<Profile?> get(String id) async {
    // apni profile: poori (role, notif_prefs, phone_verified...) server function se
    if (id == myId) {
      final me = await db.rpc('my_profile');
      return me is Map ? Profile.fromJson(Map<String, dynamic>.from(me)) : null;
    }
    final r = await db.from('profiles').select(kPublicProfileCols).eq('id', id).maybeSingle();
    return r == null ? null : Profile.fromJson(r);
  }

  Future<void> update(Map<String, dynamic> patch) async {
    await db.from('profiles').update(patch).eq('id', myId);
  }

  Future<String> uploadAvatar(Uint8List bytes, String ext) async {
    final path = '$myId/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await db.storage.from('avatars').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mimeFor(ext), upsert: true));
    final url = db.storage.from('avatars').getPublicUrl(path);
    await update({'avatar_url': url});
    return url;
  }

  Future<void> removeAvatar() => update({'avatar_url': null});

  Future<String?> getPhone() async {
    final r = await db.from('profile_private').select('phone').eq('id', myId).maybeSingle();
    return r?['phone']?.toString();
  }

  Future<void> setPhone(String phone) async {
    await db.from('profile_private').upsert({'id': myId, 'phone': phone});
  }

  Future<ProfileCounts> counts([String? userId]) async {
    final r = await db.rpc('counts_for_profile', params: {'p_user': userId ?? myId});
    if (r is List && r.isNotEmpty) return ProfileCounts.fromJson(Map<String, dynamic>.from(r.first as Map));
    return const ProfileCounts();
  }

  Future<void> setNotifPrefs(Map<String, dynamic> prefs) => update({'notif_prefs': prefs});

  Future<List<Profile>> blocked() async {
    final rows = await db.from('blocks').select('blocked_id').eq('blocker_id', myId);
    final ids = (rows as List).map((e) => e['blocked_id'].toString()).toList();
    if (ids.isEmpty) return [];
    final ps = await db.from('profiles').select(kPublicProfileCols).inFilter('id', ids);
    return (ps as List).map((e) => Profile.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> block(String id) async {
    await db.from('blocks').upsert({'blocker_id': myId, 'blocked_id': id});
  }

  Future<void> unblock(String id) async {
    await db.from('blocks').delete().eq('blocker_id', myId).eq('blocked_id', id);
  }

  Future<void> report(String type, String targetId, String reason, [String? details]) async {
    await db.from('reports').insert({
      'reporter_id': myId,
      'target_type': type,
      'target_id': targetId,
      'reason': reason,
      'details': details,
    });
  }
}

class SearchFilters {
  String q;
  List<String>? types;
  String? category;
  String? style;
  List<String> occasions;
  List<String> brands;
  List<String> sizes;
  List<String> colours;
  List<String> conditions;
  List<String> cities;
  int? min;
  int? max;
  DateTime? from;
  DateTime? to;
  String sort;
  bool verifiedOnly; // sirf CNIC verified sellers
  SearchFilters({
    this.q = '',
    this.types,
    this.category,
    this.style,
    List<String>? occasions,
    List<String>? brands,
    List<String>? sizes,
    List<String>? colours,
    List<String>? conditions,
    List<String>? cities,
    this.min,
    this.max,
    this.from,
    this.to,
    this.sort = 'newest',
    this.verifiedOnly = false,
  })  : occasions = occasions ?? [],
        brands = brands ?? [],
        sizes = sizes ?? [],
        colours = colours ?? [],
        conditions = conditions ?? [],
        cities = cities ?? [];

  SearchFilters copy() => SearchFilters(
        q: q,
        types: types == null ? null : [...types!],
        category: category,
        style: style,
        occasions: [...occasions],
        brands: [...brands],
        sizes: [...sizes],
        colours: [...colours],
        conditions: [...conditions],
        cities: [...cities],
        min: min,
        max: max,
        from: from,
        to: to,
        sort: sort,
        verifiedOnly: verifiedOnly,
      );

  int get activeCount {
    int n = 0;
    if (types != null) n++;
    if (category != null) n++;
    if (style != null) n++;
    if (occasions.isNotEmpty) n++;
    if (brands.isNotEmpty) n++;
    if (sizes.isNotEmpty) n++;
    if (colours.isNotEmpty) n++;
    if (conditions.isNotEmpty) n++;
    if (cities.isNotEmpty) n++;
    if (min != null || max != null) n++;
    if (from != null && to != null) n++;
    if (verifiedOnly) n++;
    return n;
  }
}

class SearchResult {
  final List<Listing> items;
  final int total;
  SearchResult(this.items, this.total);
}

class ListingRepo {

  /// Search ko alert ki tarah save karo (nayi matching listing par bell notification)
  Future<void> saveSearch(SearchFilters f) async {
    final parts = <String>[
      if (f.q.trim().isNotEmpty) f.q.trim(),
      if (f.category != null) (kCategories[f.category] ?? f.category!),
      if (f.max != null) 'under Rs ${f.max}',
    ];
    await db.rpc('save_search', params: {
      'p_label': parts.join(' · '),
      'p_q': f.q.trim(),
      'p_category': f.category,
      'p_types': f.types,
      'p_max': f.max,
    });
  }

  Future<List<Map<String, dynamic>>> mySavedSearches() async {
    final r = await db.from('saved_searches').select().order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(r as List);
  }

  Future<void> deleteSavedSearch(String id) async {
    await db.from('saved_searches').delete().eq('id', id);
  }
  /// Is listing ke baare me jin logon ne chat ki (buyer chunne ke liye)
  Future<List<Profile>> chattedWith(String listingId) async {
    final rows = await db.from('conversations').select('user_a, user_b').eq('listing_id', listingId);
    final ids = <String>{};
    for (final r in rows as List) {
      final a = r['user_a'].toString();
      final b = r['user_b'].toString();
      ids.add(a == myId ? b : a);
    }
    if (ids.isEmpty) return [];
    final ps = await db.from('profiles').select(kPublicProfileCols).inFilter('id', ids.toList());
    return (ps as List).map((e) => Profile.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<Listing?> get(String id) async {
    final r = await db.from('listings').select(_listingSelect).eq('id', id).maybeSingle();
    return r == null ? null : Listing.fromJson(r);
  }

  Future<List<Listing>> byIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await db.from('listings').select(_listingSelect).inFilter('id', ids);
    final map = {for (final r in rows as List) r['id'].toString(): Listing.fromJson(Map<String, dynamic>.from(r as Map))};
    return [for (final id in ids) if (map[id] != null) map[id]!];
  }

  Future<SearchResult> search(SearchFilters f, {int offset = 0, int limit = 20}) async {
    final r = await db.rpc('search_listing_ids_v12', params: {
      'p_q': f.q.trim().isEmpty ? null : f.q.trim(),
      'p_types': f.types,
      'p_category': f.category,
      'p_style': f.style,
      'p_occasions': f.occasions.isEmpty ? null : f.occasions,
      'p_brands': f.brands.isEmpty ? null : f.brands,
      'p_sizes': f.sizes.isEmpty ? null : f.sizes,
      'p_colours': f.colours.isEmpty ? null : f.colours,
      'p_conditions': f.conditions.isEmpty ? null : f.conditions,
      'p_cities': f.cities.isEmpty ? null : f.cities,
      'p_min': f.min,
      'p_max': f.max,
      'p_from': f.from == null ? null : _iso(f.from!),
      'p_to': f.to == null ? null : _iso(f.to!),
      'p_sort': f.sort,
      'p_limit': limit,
      'p_offset': offset,
      'p_verified_only': f.verifiedOnly,
    });
    final rows = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final ids = rows.map((e) => e['id'].toString()).toList();
    final total = rows.isEmpty ? 0 : (rows.first['total'] as num).toInt();
    return SearchResult(await byIds(ids), total);
  }

  String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<List<Listing>> newArrivals({int limit = 12}) async {
    final rows = await db
        .from('listings')
        .select(_listingSelect)
        .inFilter('status', ['active', 'on_rent'])
        .neq('owner_id', myId)
        .order('published_at', ascending: false)
        .limit(limit);
    return (rows as List).map((e) => Listing.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<Listing>> bestSellers() async {
    // Pehle (max 4) Featured, phir asli best sellers
    final rows = await db.rpc('home_best_sellers');
    final ids = (rows as List).map((e) => e['id'].toString()).toList();
    return byIds(ids);
  }

  Future<List<Map<String, dynamic>>> categoryTiles() async {
    final r = await db.rpc('category_tiles');
    return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<String>> popularTerms() async {
    final r = await db.rpc('popular_search_terms');
    return (r as List).map((e) => e['term'].toString()).toList();
  }

  Future<List<Listing>> mine({List<String>? statuses}) async {
    var q = db.from('listings').select(_listingSelect).eq('owner_id', myId);
    if (statuses != null) q = q.inFilter('status', statuses);
    final rows = await q.neq('status', 'removed').order('updated_at', ascending: false);
    return (rows as List).map((e) => Listing.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<Listing>> ofUser(String userId) async {
    final rows = await db
        .from('listings')
        .select(_listingSelect)
        .eq('owner_id', userId)
        .inFilter('status', ['active', 'on_rent'])
        .order('published_at', ascending: false);
    return (rows as List).map((e) => Listing.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<String> createDraft() async {
    final r = await db.from('listings').insert({'owner_id': myId, 'status': 'draft'}).select('id').single();
    return r['id'].toString();
  }

  Future<void> update(String id, Map<String, dynamic> patch) async {
    await db.from('listings').update(patch).eq('id', id);
  }

  Future<void> setStatus(String id, String status) => update(id, {'status': status});

  Future<void> deleteDraft(String id) async {
    await db.from('listings').delete().eq('id', id);
  }

  Future<void> markSold(String id, String? buyer) =>
      db.rpc('mark_sold', params: {'p_listing': id, 'p_buyer': buyer});

  Future<String> duplicate(String id, {bool publish = false}) async {
    final r = await db.rpc('duplicate_listing', params: {'p_listing': id, 'p_status': publish ? 'active' : 'draft'});
    return r.toString();
  }

  Future<void> view(String id) async {
    try {
      await db.rpc('increment_view', params: {'p_listing': id});
    } catch (_) {}
  }

  Future<List<({DateTime start, DateTime end})>> booked(String id) async {
    final r = await db.rpc('booked_ranges', params: {'p_listing': id});
    DateTime pd(String s) {
      final p = s.split('-');
      return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2].substring(0, 2)));
    }

    return (r as List)
        .map((e) => (start: pd(e['start_date'].toString()), end: pd(e['end_date'].toString())))
        .toList();
  }

  // ----- media -----
  /// [hash] = media.dart ka look-alike hash (re-save ki hui chori ki photo bhi pakadta hai)
  Future<MediaItem> addMedia(String listingId, Uint8List bytes, String ext,
      {required bool video, required int position, String? hash}) async {
    final base = '$myId/$listingId/${DateTime.now().millisecondsSinceEpoch}_$position';
    final path = '$base.$ext';
    await db.storage.from('listing-media').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mimeFor(ext, video: video), upsert: true));
    // v16: photo ke saath ~300px thumbnail bhi (cards / grid / chat isi ko load karte hain)
    String? thumbPath;
    if (!video) {
      final thumb = await makeThumbnail(bytes);
      if (thumb != null) {
        try {
          await db.storage.from('listing-media').uploadBinary('${base}_thumb.jpg', thumb,
              fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
          thumbPath = '${base}_thumb.jpg';
        } catch (_) {
          // thumbnail upload fail: koi baat nahi, card full photo dikha dega
        }
      }
    }
    final r = await db
        .from('listing_media')
        .insert({
          'listing_id': listingId,
          'kind': video ? 'video' : 'photo',
          'storage_path': path,
          if (thumbPath != null) 'thumb_path': thumbPath,
          'position': position,
          if (!video) 'file_hash': hash ?? md5.convert(bytes).toString(),
        })
        .select()
        .single();
    return MediaItem.fromJson(r);
  }

  Future<void> removeMedia(MediaItem m) async {
    await db.from('listing_media').delete().eq('id', m.id);
    // file tabhi hatao jab koi aur listing (duplicate) use na kar rahi ho
    final others = await db.from('listing_media').select('id').eq('storage_path', m.storagePath).limit(1);
    if ((others as List).isEmpty) {
      try {
        await db.storage.from('listing-media').remove([m.storagePath, if (m.thumbPath != null) m.thumbPath!]);
      } catch (_) {}
    }
  }

  Future<void> reorderMedia(List<MediaItem> ordered) async {
    for (int i = 0; i < ordered.length; i++) {
      await db.from('listing_media').update({'position': i}).eq('id', ordered[i].id);
    }
  }
}

class FavRepo {
  Future<Set<String>> ids() async {
    final rows = await db.from('favorites').select('listing_id').eq('user_id', myId);
    return (rows as List).map((e) => e['listing_id'].toString()).toSet();
  }

  Future<List<Listing>> list() async {
    final rows = await db
        .from('favorites')
        .select('listing_id, created_at')
        .eq('user_id', myId)
        .order('created_at', ascending: false);
    final ids = (rows as List).map((e) => e['listing_id'].toString()).toList();
    final items = await ListingRepo().byIds(ids);
    return items.where((l) => l.status != 'removed' && l.status != 'draft').toList();
  }

  Future<void> add(String listingId) async {
    await db.from('favorites').upsert({'user_id': myId, 'listing_id': listingId});
  }

  Future<void> remove(String listingId) async {
    await db.from('favorites').delete().eq('user_id', myId).eq('listing_id', listingId);
  }
}

class ChatRepo {
  Future<List<Conversation>> conversations() async {
    final r = await db.rpc('my_conversations');
    return (r as List).map((e) => Conversation.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Username ya naam se log dhoondo (chat shuru karne ke liye)
  Future<List<Map<String, dynamic>>> searchUsers(String q) async {
    final r = await db.rpc('search_users', params: {'p_q': q});
    return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<String> start({String? listingId, String? otherId}) async {
    final r = await db.rpc('start_conversation', params: {'p_listing': listingId, 'p_other': otherId});
    return r.toString();
  }

  /// Request / listing se us pair ki chat dhoondo (owner bhi khol sake)
  Future<String?> find(String listingId, String otherId) async {
    final rows = await db
        .from('conversations')
        .select('id, user_a, user_b')
        .eq('listing_id', listingId)
        .or('user_a.eq.$otherId,user_b.eq.$otherId');
    for (final r in rows as List) {
      final a = r['user_a'].toString();
      final b = r['user_b'].toString();
      if (a == myId || b == myId) return r['id'].toString();
    }
    return null;
  }

  Future<void> markRead(String convId) => db.rpc('mark_conversation_read', params: {'p_conv': convId});

  Future<void> pref(String convId, String action) =>
      db.rpc('set_conversation_pref', params: {'p_conv': convId, 'p_action': action});

  Future<Map<String, dynamic>?> header(String convId) async {
    final r = await db
        .from('conversations')
        .select('id, listing_id, user_a, user_b')
        .eq('id', convId)
        .maybeSingle();
    return r;
  }

  Future<List<Message>> history(String convId, {int limit = 60}) async {
    final rows = await db
        .from('messages')
        .select()
        .eq('conversation_id', convId)
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List).map((e) => Message.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Stream<List<Message>> stream(String convId) {
    return db
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', convId)
        .order('created_at', ascending: false)
        .limit(80)
        .map((rows) => rows.map((e) => Message.fromJson(Map<String, dynamic>.from(e))).toList());
  }

  Future<void> sendText(String convId, String body) async {
    await db.from('messages').insert({
      'conversation_id': convId,
      'sender_id': myId,
      'kind': 'text',
      'body': body.trim(),
    });
  }

  Future<void> sendMedia(String convId, Uint8List bytes, String ext, {required bool video}) async {
    final path = '$convId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await db.storage.from('chat-media').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mimeFor(ext, video: video)));
    await db.from('messages').insert({
      'conversation_id': convId,
      'sender_id': myId,
      'kind': video ? 'video' : 'image',
      'media_path': path,
    });
  }

  Future<String> signedUrl(String path) => db.storage.from('chat-media').createSignedUrl(path, 3600);
}

class RentRepo {
  static const _sel =
      '*, listings(*, listing_media(*)), renter:profiles!rent_requests_renter_id_fkey(id, username, full_name, avatar_url, rating_avg, rating_count, created_at, is_verified, is_trusted), owner:profiles!rent_requests_owner_id_fkey(id, username, full_name, avatar_url, rating_avg, rating_count, created_at, is_verified, is_trusted)';

  Future<RentRequest?> get(String id) async {
    final r = await db.from('rent_requests').select(_sel).eq('id', id).maybeSingle();
    return r == null ? null : RentRequest.fromJson(r);
  }

  Future<void> create(String listingId, DateTime start, DateTime end, {String? note}) async {
    String iso(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await db.from('rent_requests').insert({
      'listing_id': listingId,
      'renter_id': myId,
      'start_date': iso(start),
      'end_date': iso(end),
      'note': note,
    });
  }

  /// Rental agreement (v12): terms + dono ne kab accept kiya. Null = abhi agreement nahi bana.
  Future<Map<String, dynamic>?> agreement(String requestId) async {
    final r = await db.rpc('get_rental_agreement', params: {'p_request': requestId});
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  Future<void> acceptAgreement(String requestId) =>
      db.rpc('accept_rental_agreement', params: {'p_request': requestId});

  Future<void> setStatus(String id, String status, {String? reason}) async {
    await db.from('rent_requests').update({
      'status': status,
      if (reason != null) 'cancel_reason': reason,
    }).eq('id', id);
  }

  /// asRenter=true: meri requests; false: mujhe aayi requests
  Future<List<RentRequest>> mine({required bool asRenter, List<String>? statuses}) async {
    var q = db.from('rent_requests').select(_sel).eq(asRenter ? 'renter_id' : 'owner_id', myId);
    if (statuses != null) q = q.inFilter('status', statuses);
    final rows = await q.order('created_at', ascending: false);
    return (rows as List).map((e) => RentRequest.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<RentRequest>> forListingAndPair(String listingId, String a, String b) async {
    final rows = await db
        .from('rent_requests')
        .select(_sel)
        .eq('listing_id', listingId)
        .or('and(renter_id.eq.$a,owner_id.eq.$b),and(renter_id.eq.$b,owner_id.eq.$a)')
        .order('created_at', ascending: false);
    return (rows as List).map((e) => RentRequest.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }
}

class NotifRepo {
  Future<List<AppNotification>> list() async {
    final rows = await db
        .from('notifications')
        .select()
        .eq('user_id', myId)
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List).map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<int> unreadCount() async {
    final rows = await db.from('notifications').select('id').eq('user_id', myId).isFilter('read_at', null);
    return (rows as List).length;
  }

  Future<void> markRead(String id) async {
    await db.from('notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);
  }

  Future<void> markAllRead() async {
    await db
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', myId)
        .isFilter('read_at', null);
  }

  Future<void> delete(String id) async {
    await db.from('notifications').delete().eq('id', id);
  }
}

class ReviewRepo {
  static const _sel =
      '*, reviewer:profiles!reviews_reviewer_id_fkey(id, username, full_name, avatar_url), reviewed:profiles!reviews_reviewed_user_id_fkey(id, username, full_name, avatar_url)';

  Future<List<Review>> forUser(String userId) async {
    final rows = await db
        .from('reviews')
        .select(_sel)
        .eq('reviewed_user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List).map((e) => Review.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> add({
    required String reviewedUserId,
    required int rating,
    String? comment,
    String? rentRequestId,
    String? listingId,
  }) async {
    await db.from('reviews').insert({
      'reviewer_id': myId,
      'reviewed_user_id': reviewedUserId,
      'rating': rating,
      'comment': comment,
      if (rentRequestId != null) 'rent_request_id': rentRequestId,
      if (listingId != null) 'listing_id': listingId,
    });
  }

  Future<bool> alreadyReviewed({String? rentRequestId, String? listingId}) async {
    var q = db.from('reviews').select('id').eq('reviewer_id', myId);
    if (rentRequestId != null) {
      q = q.eq('rent_request_id', rentRequestId);
    } else if (listingId != null) {
      q = q.eq('listing_id', listingId).isFilter('rent_request_id', null);
    }
    final r = await q.limit(1);
    return (r as List).isNotEmpty;
  }
}
