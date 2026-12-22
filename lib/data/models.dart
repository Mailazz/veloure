import 'package:supabase_flutter/supabase_flutter.dart';

int? _i(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double _d(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

DateTime? _t(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

List<String> _ls(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

const kProfileCols =
    'id, username, full_name, avatar_url, bio, city, phone_verified, email_verified, id_verified, rating_avg, rating_count, setup_done, notif_prefs, created_at, role, is_verified, verified_at, is_banned, completed_rentals, is_trusted, pro_until';

SupabaseClient get db => Supabase.instance.client;

String publicUrl(String bucket, String path) =>
    db.storage.from(bucket).getPublicUrl(path);

class Profile {
  final String id;
  final String username;
  final String? fullName;
  final String? avatarUrl;
  final String? bio;
  final String? city;
  final bool phoneVerified;
  final bool emailVerified;
  final bool idVerified;
  final double ratingAvg;
  final int ratingCount;
  final bool setupDone;
  final DateTime? createdAt;
  final Map<String, dynamic> notifPrefs;
  final String role;
  final bool isVerified;
  final bool isBanned;
  final bool isTrusted;
  final int completedRentals;
  final DateTime? proUntil;

  Profile({
    required this.id,
    required this.username,
    this.fullName,
    this.avatarUrl,
    this.bio,
    this.city,
    this.phoneVerified = false,
    this.emailVerified = false,
    this.idVerified = false,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.setupDone = false,
    this.createdAt,
    this.notifPrefs = const {},
    this.role = 'user',
    this.isVerified = false,
    this.isBanned = false,
    this.isTrusted = false,
    this.completedRentals = 0,
    this.proUntil,
  });

  bool get isAdmin => role == 'admin' && !isBanned;
  bool get isPro => proUntil != null && proUntil!.isAfter(DateTime.now());

  String get displayName =>
      (fullName != null && fullName!.trim().isNotEmpty) ? fullName!.trim() : username;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'].toString(),
        username: (j['username'] ?? '').toString(),
        fullName: j['full_name']?.toString(),
        avatarUrl: j['avatar_url']?.toString(),
        bio: j['bio']?.toString(),
        city: j['city']?.toString(),
        phoneVerified: j['phone_verified'] == true,
        emailVerified: j['email_verified'] == true,
        idVerified: j['id_verified'] == true,
        ratingAvg: _d(j['rating_avg']),
        ratingCount: _i(j['rating_count']) ?? 0,
        setupDone: j['setup_done'] == true,
        createdAt: _t(j['created_at']),
        notifPrefs: j['notif_prefs'] is Map
            ? Map<String, dynamic>.from(j['notif_prefs'] as Map)
            : <String, dynamic>{},
        role: (j['role'] ?? 'user').toString(),
        isVerified: j['is_verified'] == true,
        isBanned: j['is_banned'] == true,
        isTrusted: j['is_trusted'] == true,
        completedRentals: _i(j['completed_rentals']) ?? 0,
        proUntil: _t(j['pro_until']),
      );
}

class MediaItem {
  final String id;
  final String kind;
  final String storagePath;
  final String? thumbPath;
  final int position;
  MediaItem({required this.id, required this.kind, required this.storagePath, this.thumbPath, this.position = 0});
  bool get isVideo => kind == 'video';
  String get url => publicUrl('listing-media', storagePath);
  String? get thumbUrl => thumbPath == null ? null : publicUrl('listing-media', thumbPath!);
  factory MediaItem.fromJson(Map<String, dynamic> j) => MediaItem(
        id: j['id'].toString(),
        kind: (j['kind'] ?? 'photo').toString(),
        storagePath: j['storage_path'].toString(),
        thumbPath: j['thumb_path']?.toString(),
        position: _i(j['position']) ?? 0,
      );
}

class Listing {
  final String id;
  final String ownerId;
  final String title;
  final String? description;
  final String? category;
  final String? style;
  final List<String> occasions;
  final String? brand;
  final String brandType;
  final String? size;
  final String? measurements;
  final String? colour;
  final String? condition;
  final String? city;
  final String? area;
  final bool isForRent;
  final bool isForSale;
  final int? rentPrice;
  final int? rentDeposit;
  final int rentMinDays;
  final String? delivery;
  final int? salePrice;
  final int? originalPrice;
  final String status;
  final int viewsCount;
  final DateTime? soldAt;
  final DateTime? createdAt;
  final List<MediaItem> media;
  final Profile? owner;

  Listing({
    required this.id,
    required this.ownerId,
    required this.title,
    this.description,
    this.category,
    this.style,
    this.occasions = const [],
    this.brand,
    this.brandType = 'named',
    this.size,
    this.measurements,
    this.colour,
    this.condition,
    this.city,
    this.area,
    this.isForRent = false,
    this.isForSale = false,
    this.rentPrice,
    this.rentDeposit,
    this.rentMinDays = 1,
    this.delivery,
    this.salePrice,
    this.originalPrice,
    this.status = 'draft',
    this.viewsCount = 0,
    this.soldAt,
    this.createdAt,
    this.media = const [],
    this.owner,
  });

  List<MediaItem> get photos => media.where((m) => !m.isVideo).toList();
  MediaItem? get video {
    for (final m in media) {
      if (m.isVideo) return m;
    }
    return null;
  }

  /// v16: cards / grid / chat ke liye cover ki ~300px thumbnail (pehli photo = cover).
  /// Purani listings jin ki thumbnail nahi bani, unke liye full photo.
  String? get coverUrl => photos.isEmpty ? null : (photos.first.thumbUrl ?? photos.first.url);

  /// Full size cover (1280px), jahan badi photo chahiye
  String? get coverFullUrl => photos.isEmpty ? null : photos.first.url;

  String get modeLabel {
    if (isForRent && isForSale) return 'RENT · SALE';
    if (isForRent) return 'RENT';
    if (isForSale) return 'SALE';
    return '';
  }

  bool get isSold => status == 'sold';
  bool get isAvailable => status == 'active' || status == 'on_rent';

  factory Listing.fromJson(Map<String, dynamic> j) {
    final mediaRaw = j['listing_media'];
    final media = mediaRaw is List
        ? (mediaRaw.map((e) => MediaItem.fromJson(Map<String, dynamic>.from(e as Map))).toList()
          ..sort((a, b) => a.position.compareTo(b.position)))
        : <MediaItem>[];
    Profile? owner;
    final p = j['profiles'];
    if (p is Map) owner = Profile.fromJson(Map<String, dynamic>.from(p));
    return Listing(
      id: j['id'].toString(),
      ownerId: j['owner_id'].toString(),
      title: (j['title'] ?? '').toString(),
      description: j['description']?.toString(),
      category: j['category']?.toString(),
      style: j['style']?.toString(),
      occasions: _ls(j['occasions']),
      brand: j['brand']?.toString(),
      brandType: (j['brand_type'] ?? 'named').toString(),
      size: j['size']?.toString(),
      measurements: j['measurements']?.toString(),
      colour: j['colour']?.toString(),
      condition: j['condition']?.toString(),
      city: j['city']?.toString(),
      area: j['area']?.toString(),
      isForRent: j['is_for_rent'] == true,
      isForSale: j['is_for_sale'] == true,
      rentPrice: _i(j['rent_price_per_day']),
      rentDeposit: _i(j['rent_deposit']),
      rentMinDays: _i(j['rent_min_days']) ?? 1,
      delivery: j['delivery']?.toString(),
      salePrice: _i(j['sale_price']),
      originalPrice: _i(j['original_price']),
      status: (j['status'] ?? 'draft').toString(),
      viewsCount: _i(j['views_count']) ?? 0,
      soldAt: _t(j['sold_at']),
      createdAt: _t(j['created_at']),
      media: media,
      owner: owner,
    );
  }
}

class Conversation {
  final String id;
  final String? listingId;
  final String? listingTitle;
  final String? listingThumb;
  final String otherId;
  final String otherName;
  final String otherUsername;
  final String? otherAvatar;
  final DateTime lastMessageAt;
  final String? lastPreview;
  final String? lastKind;
  final int unread;
  final bool muted;
  final bool markedUnread;
  final bool iAmOwner;
  final bool hasPendingRequest;
  final bool isSystem;
  final bool isSample;
  final bool archived;

  Conversation({
    required this.id,
    this.listingId,
    this.listingTitle,
    this.listingThumb,
    required this.otherId,
    required this.otherName,
    required this.otherUsername,
    this.otherAvatar,
    required this.lastMessageAt,
    this.lastPreview,
    this.lastKind,
    this.unread = 0,
    this.muted = false,
    this.markedUnread = false,
    this.iAmOwner = false,
    this.hasPendingRequest = false,
    this.isSystem = false,
    this.isSample = false,
    this.archived = false,
  });

  String? get thumbUrl => listingThumb == null ? null : publicUrl('listing-media', listingThumb!);

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        id: j['id'].toString(),
        listingId: j['listing_id']?.toString(),
        listingTitle: j['listing_title']?.toString(),
        listingThumb: j['listing_thumb']?.toString(),
        otherId: j['other_id'].toString(),
        otherName: (j['other_name'] ?? '').toString(),
        otherUsername: (j['other_username'] ?? '').toString(),
        otherAvatar: j['other_avatar']?.toString(),
        lastMessageAt: _t(j['last_message_at']) ?? DateTime.now(),
        lastPreview: j['last_message_preview']?.toString(),
        lastKind: j['last_message_kind']?.toString(),
        unread: _i(j['unread_count']) ?? 0,
        muted: j['muted'] == true,
        markedUnread: j['marked_unread'] == true,
        iAmOwner: j['i_am_owner'] == true,
        hasPendingRequest: j['has_pending_request'] == true,
        isSystem: j['is_system'] == true,
        archived: j['archived'] == true,
      );
}

class Message {
  final String id;
  final String conversationId;
  final String senderId;
  final String kind;
  final String? body;
  final String? mediaPath;
  final String? thumbPath;
  final Map<String, dynamic> meta;
  final DateTime? readAt;
  final DateTime createdAt;

  Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.kind,
    this.body,
    this.mediaPath,
    this.thumbPath,
    this.meta = const {},
    this.readAt,
    required this.createdAt,
  });

  factory Message.fromJson(Map<String, dynamic> j) => Message(
        id: j['id'].toString(),
        conversationId: j['conversation_id'].toString(),
        senderId: j['sender_id'].toString(),
        kind: (j['kind'] ?? 'text').toString(),
        body: j['body']?.toString(),
        mediaPath: j['media_path']?.toString(),
        thumbPath: j['thumb_path']?.toString(),
        meta: j['meta'] is Map ? Map<String, dynamic>.from(j['meta'] as Map) : <String, dynamic>{},
        readAt: _t(j['read_at']),
        createdAt: _t(j['created_at']) ?? DateTime.now(),
      );
}

class RentRequest {
  final String id;
  final String listingId;
  final String renterId;
  final String ownerId;
  final DateTime start;
  final DateTime end;
  final String status;
  final String? cancelReason;
  final DateTime createdAt;
  final Listing? listing;
  final Profile? renter;
  final Profile? owner;

  RentRequest({
    required this.id,
    required this.listingId,
    required this.renterId,
    required this.ownerId,
    required this.start,
    required this.end,
    required this.status,
    this.cancelReason,
    required this.createdAt,
    this.listing,
    this.renter,
    this.owner,
  });

  int get days => end.difference(start).inDays + 1;

  factory RentRequest.fromJson(Map<String, dynamic> j) {
    DateTime pd(dynamic v) {
      final s = v.toString();
      final p = s.split('-');
      return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2].substring(0, 2)));
    }

    Listing? l;
    if (j['listings'] is Map) l = Listing.fromJson(Map<String, dynamic>.from(j['listings'] as Map));
    Profile? renter;
    Profile? owner;
    if (j['renter'] is Map) renter = Profile.fromJson(Map<String, dynamic>.from(j['renter'] as Map));
    if (j['owner'] is Map) owner = Profile.fromJson(Map<String, dynamic>.from(j['owner'] as Map));
    return RentRequest(
      id: j['id'].toString(),
      listingId: j['listing_id'].toString(),
      renterId: j['renter_id'].toString(),
      ownerId: j['owner_id'].toString(),
      start: pd(j['start_date']),
      end: pd(j['end_date']),
      status: j['status'].toString(),
      cancelReason: j['cancel_reason']?.toString(),
      createdAt: _t(j['created_at']) ?? DateTime.now(),
      listing: l,
      renter: renter,
      owner: owner,
    );
  }
}

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String? body;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final DateTime createdAt;
  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body,
    this.data = const {},
    this.readAt,
    required this.createdAt,
  });
  bool get unread => readAt == null;
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'].toString(),
        type: (j['type'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        body: j['body']?.toString(),
        data: j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : <String, dynamic>{},
        readAt: _t(j['read_at']),
        createdAt: _t(j['created_at']) ?? DateTime.now(),
      );
}

class Review {
  final String id;
  final String reviewerId;
  final String reviewedUserId;
  final int rating;
  final String? comment;
  final DateTime createdAt;
  final Profile? reviewer;
  final Profile? reviewed;
  final String? role;
  Review({
    required this.id,
    required this.reviewerId,
    required this.reviewedUserId,
    required this.rating,
    this.comment,
    required this.createdAt,
    this.reviewer,
    this.reviewed,
    this.role,
  });
  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: j['id'].toString(),
        reviewerId: j['reviewer_id'].toString(),
        reviewedUserId: j['reviewed_user_id'].toString(),
        rating: _i(j['rating']) ?? 0,
        comment: j['comment']?.toString(),
        createdAt: _t(j['created_at']) ?? DateTime.now(),
        reviewer: j['reviewer'] is Map ? Profile.fromJson(Map<String, dynamic>.from(j['reviewer'] as Map)) : null,
        reviewed: j['reviewed'] is Map ? Profile.fromJson(Map<String, dynamic>.from(j['reviewed'] as Map)) : null,
        role: j['role']?.toString(),
      );
}

class ProfileCounts {
  final int active, onRent, drafts, sold, paused, pendingRequests;
  const ProfileCounts({this.active = 0, this.onRent = 0, this.drafts = 0, this.sold = 0, this.paused = 0, this.pendingRequests = 0});
  factory ProfileCounts.fromJson(Map<String, dynamic> j) => ProfileCounts(
        active: _i(j['active']) ?? 0,
        onRent: _i(j['on_rent']) ?? 0,
        drafts: _i(j['drafts']) ?? 0,
        sold: _i(j['sold']) ?? 0,
        paused: _i(j['paused']) ?? 0,
        pendingRequests: _i(j['pending_requests']) ?? 0,
      );
}
