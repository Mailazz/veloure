import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/location.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/media.dart';
import '../../core/webcam_stub.dart' if (dart.library.html) '../../core/webcam_web.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/repos.dart';
import '../../data/v4.dart';

/// "+" screen: naya listing banao ya edit karo. Draft apne aap save hota hai.
class CreateScreen extends ConsumerStatefulWidget {
  final String? editId;
  const CreateScreen({super.key, this.editId});
  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _Up {
  final Picked pick;
  final bool video;
  _Up(this.pick, this.video);
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  final _repo = ListingRepo();
  String? _id;
  String _status = 'draft';
  bool _loading = true;
  bool _publishing = false;
  String _saveState = '';
  Timer? _deb;
  bool _creating = false;

  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _meas = TextEditingController();
  final _brand = TextEditingController();
  final _colourFree = TextEditingController();
  final _city = TextEditingController();
  final _area = TextEditingController();
  final _pickup = TextEditingController();
  bool _pickupDirty = false;
  final _rentPrice = TextEditingController();
  final _deposit = TextEditingController();
  final _salePrice = TextEditingController();
  final _origPrice = TextEditingController();
  String? _category;
  String? _style;
  final Set<String> _occasions = {};
  String _brandType = 'named';
  String? _size;
  String? _colour;
  String? _condition;
  bool _rent = false;
  bool _sale = false;
  int _minDays = 1;
  String? _delivery;
  List<MediaItem> _media = [];
  final List<_Up> _uploading = [];

  bool get _editingLive => _status != 'draft';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      if (widget.editId != null) {
        final l = await _repo.get(widget.editId!);
        if (l != null && l.ownerId == myId) {
          _fill(l);
          try {
            _pickup.text = await MoneyRepo().pickupAddress(l.id) ?? '';
          } catch (_) {}
        }
        _id = l?.id;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _fill(Listing l) {
    _status = l.status;
    _title.text = l.title;
    _desc.text = l.description ?? '';
    _meas.text = l.measurements ?? '';
    _category = l.category;
    _style = l.style;
    _occasions
      ..clear()
      ..addAll(l.occasions);
    _brandType = l.brandType;
    _brand.text = l.brand ?? '';
    _size = l.size;
    final isSwatch = swatchColor(l.colour) != null;
    _colour = isSwatch ? kSwatches.firstWhere((s) => s.name.toLowerCase() == l.colour!.toLowerCase()).name : null;
    _colourFree.text = (!isSwatch && l.colour != null) ? l.colour! : '';
    _condition = l.condition;
    _city.text = l.city ?? '';
    _area.text = l.area ?? '';
    _rent = l.isForRent;
    _sale = l.isForSale;
    _rentPrice.text = l.rentPrice?.toString() ?? '';
    _deposit.text = l.rentDeposit?.toString() ?? '';
    _minDays = l.rentMinDays;
    _delivery = l.delivery;
    _salePrice.text = l.salePrice?.toString() ?? '';
    _origPrice.text = l.originalPrice?.toString() ?? '';
    _media = [...l.media];
  }

  @override
  void dispose() {
    _deb?.cancel();
    for (final c in [_title, _desc, _meas, _brand, _colourFree, _city, _area, _pickup, _rentPrice, _deposit, _salePrice, _origPrice]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _n(TextEditingController c) => int.tryParse(c.text.replaceAll(',', '').trim());

  String? get _colourValue {
    if (_colourFree.text.trim().isNotEmpty) return _colourFree.text.trim();
    return _colour;
  }

  Map<String, dynamic> _patch() => {
        'title': _title.text.trim(),
        'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        'category': _category,
        'style': _style,
        'occasions': _occasions.toList(),
        'brand_type': _brandType,
        'brand': _brandType == 'named' && _brand.text.trim().isNotEmpty ? _brand.text.trim() : null,
        'size': _size,
        'measurements': _meas.text.trim().isEmpty ? null : _meas.text.trim(),
        'colour': _colourValue,
        'condition': _condition,
        'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
        'area': _area.text.trim().isEmpty ? null : _area.text.trim(),
        'is_for_rent': _rent,
        'is_for_sale': _sale,
        'rent_price_per_day': _rent ? _n(_rentPrice) : null,
        'rent_deposit': _rent ? _n(_deposit) : null,
        'rent_min_days': _rent ? _minDays : 1,
        'delivery': _rent ? _delivery : null,
        'sale_price': _sale ? _n(_salePrice) : null,
        'original_price': _sale ? _n(_origPrice) : null,
      };

  /// Draft ke liye turant row banao (media upload ko id chahiye)
  Future<String?> _ensureId() async {
    if (_id != null) return _id;
    if (_creating) {
      while (_creating) {
        await Future.delayed(const Duration(milliseconds: 80));
      }
      return _id;
    }
    _creating = true;
    try {
      _id = await _repo.createDraft();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      _creating = false;
    }
    return _id;
  }

  void _dirty() {
    if (_loading) return;
    if (_editingLive) return; // live listing: sirf SAVE CHANGES dabane par save hoti hai
    setState(() => _saveState = 'Saving...');
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<bool> _save() async {
    _deb?.cancel();
    final id = await _ensureId();
    if (id == null) return false;
    try {
      await _repo.update(id, _patch());
      await _savePickup(id);
      if (mounted) setState(() => _saveState = _editingLive ? 'Saved' : 'Draft saved');
      return true;
    } catch (e) {
      if (mounted) setState(() => _saveState = 'Not saved');
      return false;
    }
  }

  Future<void> _savePickup(String id) async {
    if (!_pickupDirty) return;
    await MoneyRepo().savePickupAddress(id, _pickup.text);
    _pickupDirty = false;
  }

  /// Saari missing cheezein ek saath batao (pehle ek ek karke batati thi, isliye PUBLISH baar baar dabana padta tha)
  String? _validate() {
    final need = <String>[];
    if (_media.where((m) => !m.isVideo).isEmpty) need.add('a photo');
    if (_title.text.trim().length < 3) need.add('a title');
    if (_category == null) need.add('category');
    if (_size == null) need.add('size');
    if (_condition == null) need.add('condition');
    if (_city.text.trim().isEmpty) need.add('your city');
    if (!_rent && !_sale) {
      need.add('Rent or Sell');
    } else {
      if (_rent && (_n(_rentPrice) ?? 0) <= 0) need.add('rent price per day');
      if (_sale && (_n(_salePrice) ?? 0) <= 0) need.add('sale price');
      if (_rent && _delivery == null) need.add('handover option');
    }
    return need.isEmpty ? null : 'Still needed: ${need.join(', ')}.';
  }

  Future<void> _publish() async {
    if (_publishing) return;
    FocusScope.of(context).unfocus();
    _deb?.cancel();
    final err = _validate();
    if (err != null) {
      toast(context, err, error: true);
      return;
    }
    if (_uploading.isNotEmpty) {
      toast(context, 'Please wait, photos are still uploading.', error: true);
      return;
    }
    setState(() => _publishing = true);
    try {
      final id = await _ensureId();
      if (id == null) {
        if (mounted) toast(context, 'Could not save. Please check your internet and try again.', error: true);
        return;
      }
      final p = _patch();
      if (_status == 'draft') p['status'] = 'active';
      await _repo.update(id, p);
      await _savePickup(id);
      ref.invalidate(countsP);
      if (!mounted) return;
      final router = GoRouter.of(context);
      final wasDraft = _status == 'draft';
      toast(context, wasDraft ? 'Your listing is live.' : 'Changes saved.');
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/home');
      }
      if (wasDraft) router.push('/listing/$id');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  // ---------- media ----------
  Future<void> _addPhotos() async {
    final left = 8 - _media.where((m) => !m.isVideo).length - _uploading.where((u) => !u.video).length;
    if (left <= 0) {
      toast(context, 'You can add up to 8 photos.', error: true);
      return;
    }
    final src = await _chooseSource();
    if (src == null) return;
    try {
      List<Picked> picks;
      if (src == 'gallery') {
        picks = await pickImages(limit: left);
        if (picks.length > left) picks = picks.sublist(0, left);
      } else {
        final front = src == 'front';
        Picked? p;
        if (kIsWeb) {
          // Mac/PC Chrome: webcam se photo
          p = await captureFromWebcam(context, front: front);
        } else {
          // Phone: asli camera (front ya back)
          p = await pickImage(ImageSource.camera, cam: front ? CameraDevice.front : CameraDevice.rear);
        }
        picks = p == null ? [] : [p];
      }
      for (final p in picks) {
        _upload(_Up(p, false));
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _addVideo() async {
    if (_media.any((m) => m.isVideo) || _uploading.any((u) => u.video)) {
      toast(context, 'Only one video per listing.', error: true);
      return;
    }
    final src = await _chooseSource(video: true);
    if (src == null) return;
    try {
      Picked? p;
      if (src == 'gallery') {
        p = await pickVideo(ImageSource.gallery);
      } else {
        final front = src == 'front';
        if (kIsWeb) {
          p = await captureFromWebcam(context, video: true, front: front);
        } else {
          p = await pickVideo(ImageSource.camera, cam: front ? CameraDevice.front : CameraDevice.rear);
        }
      }
      if (p != null) _upload(_Up(p, true));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  /// 'back' (camera, pehle back camera; switch camera ke andar) | 'gallery'
  Future<String?> _chooseSource({bool video = false}) => showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            ListTile(
                leading: const Icon(VI.camera, color: V.maroon),
                title: Text(video ? 'Record a video' : 'Take a photo', style: ts(13.5)),
                onTap: () => Navigator.pop(c, 'back')),
            ListTile(
                leading: const Icon(VI.image, color: V.maroon),
                title: Text('Choose from gallery', style: ts(13.5)),
                onTap: () => Navigator.pop(c, 'gallery')),
            const SizedBox(height: 8),
          ]),
        ),
      );

  Future<void> _upload(_Up u) async {
    final id = await _ensureId();
    if (id == null) return;
    setState(() => _uploading.add(u));
    try {
      final pos = _media.length;
      final m = await _repo.addMedia(id, u.pick.bytes, u.pick.ext, video: u.video, position: pos);
      if (mounted) setState(() => _media = [..._media, m]);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading.remove(u));
    }
  }

  Future<void> _mediaMenu(MediaItem m) async {
    final a = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          if (!m.isVideo && _media.first.id != m.id)
            ListTile(
                leading: const Icon(VI.star, color: V.maroon),
                title: Text('Make cover photo', style: ts(13.5)),
                onTap: () => Navigator.pop(c, 'cover')),
          ListTile(
              leading: const Icon(VI.trash, color: V.maroon),
              title: Text('Remove', style: ts(13.5)),
              onTap: () => Navigator.pop(c, 'remove')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (a == null) return;
    try {
      if (a == 'remove') {
        setState(() => _media = _media.where((x) => x.id != m.id).toList());
        await _repo.removeMedia(m);
      } else if (a == 'cover') {
        final ordered = [m, ..._media.where((x) => x.id != m.id)];
        setState(() => _media = ordered);
        await _repo.reorderMedia(ordered);
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  String? get _shownColour => _colourFree.text.trim().isNotEmpty ? _colourFree.text.trim() : _colour;

  Widget _colourField() {
    final name = _shownColour;
    final c = swatchColor(name);
    return GestureDetector(
      onTap: _pickColour,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(25)),
        child: Row(children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: c ?? Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: V.chipBorder),
            ),
            child: c == null ? const Icon(Icons.palette_outlined, size: 14, color: V.maroon) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name ?? 'Choose colour',
                style: ts(13, w: name == null ? FontWeight.w300 : FontWeight.w500, color: name == null ? V.muted : V.ink)),
          ),
          const Icon(Icons.keyboard_arrow_down_rounded, color: V.maroon),
        ]),
      ),
    );
  }

  Future<void> _pickColour() async {
    final tc = TextEditingController(text: _colourFree.text);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: V.chipBorder, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text('CHOOSE COLOUR', style: ts(13, w: FontWeight.w700, ls: 3, color: V.maroon)),
            const SizedBox(height: 16),
            Wrap(spacing: 14, runSpacing: 14, children: [
              for (final sw in kSwatches)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _colour = sw.name;
                      _colourFree.clear();
                    });
                    _dirty();
                    Navigator.pop(c);
                  },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: sw.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: _colour == sw.name ? V.maroon : V.chipBorder, width: _colour == sw.name ? 2.5 : 1),
                      ),
                      child: _colour == sw.name
                          ? Icon(Icons.check, size: 18, color: sw.color.computeLuminance() > 0.6 ? V.maroon : Colors.white)
                          : null,
                    ),
                    const SizedBox(height: 4),
                    SizedBox(width: 52, child: Text(sw.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(8.5, w: FontWeight.w400, color: V.muted))),
                  ]),
                ),
            ]),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: VField(controller: tc, hint: 'Or type your own colour')),
              const SizedBox(width: 10),
              TextLink('USE', onTap: () {
                final v = tc.text.trim();
                if (v.isEmpty) return;
                setState(() {
                  _colourFree.text = v;
                  _colour = null;
                });
                _dirty();
                Navigator.pop(c);
              }),
            ]),
            if (_shownColour != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextLink('CLEAR COLOUR', color: V.muted, onTap: () {
                  setState(() {
                    _colour = null;
                    _colourFree.clear();
                  });
                  _dirty();
                  Navigator.pop(c);
                }),
              ),
          ]),
        ),
      ),
    );
    tc.dispose();
  }

  bool _locating = false;

  Future<void> _useLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final p = await detectPlace();
      if (!mounted) return;
      setState(() {
        if ((p.city ?? '').isNotEmpty) _city.text = p.city!;
        if ((p.area ?? '').isNotEmpty) _area.text = p.area!;
        final parts = [p.street, p.area, p.city].where((x) => (x ?? '').isNotEmpty).join(', ');
        _pickup.text = parts.isEmpty ? 'Near my location' : parts;
        _pickupDirty = true;
      });
      _dirty();
      toast(context, (p.area ?? p.city) == null ? 'Location saved. Please type your area.' : 'Area and city filled from your location.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _openMap() {
    final m = mapsLinkRe.firstMatch(_pickup.text);
    if (m != null) launchUrl(Uri.parse(m.group(0)!), mode: LaunchMode.externalApplication);
  }

  // ---------- ui helpers ----------
  Widget _label(String t, {String? hint}) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 22, 0, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.toUpperCase(), style: ts(12.5, w: FontWeight.w700, ls: 2, color: V.maroon)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(hint, style: ts(11, w: FontWeight.w300, color: V.muted))),
        ]),
      );

  /// Ek line me horizontal scroll (Explore jaisa), chhote chips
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

  Widget _single(Map<String, String> items, String? value, ValueChanged<String?> on) => _hRow([
        for (final e in items.entries)
          VChip(e.value, compact: true, selected: value == e.key, onTap: () {
            on(value == e.key ? null : e.key);
            _dirty();
          }),
      ]);

  Widget _modeCard(String title, String sub, bool on, VoidCallback tap) => Expanded(
        child: GestureDetector(
          onTap: () {
            tap();
            _dirty();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: on ? V.pinkCard : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? V.maroon : V.chipBorder, width: on ? 1.5 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(title.toUpperCase(), style: ts(12, w: FontWeight.w600, ls: 2, color: V.maroon)),
                const Spacer(),
                Icon(on ? Icons.check_circle : Icons.circle_outlined, size: 20, color: on ? V.maroon : V.chipBorder),
              ]),
              const SizedBox(height: 6),
              Text(sub, style: ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.4)),
            ]),
          ),
        ),
      );

  Widget _money(TextEditingController c, String hint) => VField(
        controller: c,
        hint: hint,
        keyboard: TextInputType.number,
        prefixText: 'Rs ',
        onChanged: (_) => _dirty(),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: V.maroon)));
    }
    final photos = _media.where((m) => !m.isVideo).toList();
    final video = _media.where((m) => m.isVideo).toList();
    final tiles = <Widget>[
      for (final m in photos) _mediaTile(m, cover: m.id == _media.first.id),
      for (final u in _uploading.where((u) => !u.video)) _uploadingTile(u),
      for (final m in video) _mediaTile(m),
      for (final u in _uploading.where((u) => u.video)) _uploadingTile(u),
    ];

    return PopScope(
      canPop: true,
      onPopInvoked: (_) {
        if (!_editingLive && (_id != null || _title.text.isNotEmpty)) _save();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            ScreenTitle(widget.editId != null ? 'Edit listing' : 'New listing', actions: [
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text(_saveState, style: ts(10.5, w: FontWeight.w300, color: V.muted)),
              ),
            ]),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _label('I want to', hint: 'Choose Rent, Sell or both'),
                  Row(children: [
                    _modeCard('Rent', 'Earn per day', _rent, () => setState(() => _rent = !_rent)),
                    const SizedBox(width: 12),
                    _modeCard('Sell', 'One-time price', _sale, () => setState(() => _sale = !_sale)),
                  ]),
                  _label('Photos & video', hint: 'Up to 8 photos and 1 short video. First photo is the cover.'),
                  GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: [
                      ...tiles,
                      _addTile(VI.camera, 'PHOTO', _addPhotos),
                      _addTile(VI.video, 'VIDEO', _addVideo),
                    ],
                  ),
                  _label('Title'),
                  VField(controller: _title, hint: 'e.g. Maroon bridal lehenga', maxLength: 80, caps: TextCapitalization.sentences, onChanged: (_) => _dirty()),
                  _label('Description'),
                  VField(
                      controller: _desc,
                      hint: 'Fabric, fit, work, what is included, any flaws',
                      maxLines: 5,
                      minLines: 4,
                      maxLength: 800,
                      caps: TextCapitalization.sentences,
                      onChanged: (_) => _dirty()),
                  _label('Category'),
                  _single(kCategories, _category, (v) => setState(() {
                        _category = v;
                        if (_size != null && !sizesFor(v).contains(_size)) _size = null;
                      })),
                  _label('Style'),
                  _single(kStyles, _style, (v) => setState(() => _style = v)),
                  _label('Occasion', hint: 'Pick all that fit'),
                  _hRow([
                    for (final e in kOccasions.entries)
                      VChip(e.value, compact: true, selected: _occasions.contains(e.key), onTap: () {
                        setState(() => _occasions.contains(e.key) ? _occasions.remove(e.key) : _occasions.add(e.key));
                        _dirty();
                      }),
                  ]),
                  _label('Brand'),
                  _single(kBrandTypes, _brandType, (v) => setState(() => _brandType = v ?? 'named')),
                  if (_brandType == 'named') ...[
                    const SizedBox(height: 10),
                    VField(controller: _brand, hint: 'Brand name', caps: TextCapitalization.words, onChanged: (_) => _dirty()),
                  ],
                  _label('Size'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in sizesFor(_category))
                      VChip(s, selected: _size == s, onTap: () {
                        setState(() => _size = _size == s ? null : s);
                        _dirty();
                      }),
                  ]),
                  if (_category != 'bags' && _category != 'women_accessories') ...[
                    _label('Measurements', hint: 'Optional, helps renters pick the right fit'),
                    VField(
                        controller: _meas,
                        hint: 'e.g. Bust 36", waist 30", length 52"',
                        maxLines: 2,
                        minLines: 1,
                        maxLength: 300,
                        onChanged: (_) => _dirty()),
                  ],
                  _label('Colour'),
                  _colourField(),
                  _label('Condition'),
                  _single(kConditions, _condition, (v) => setState(() => _condition = v)),
                  _label('City'),
                  VField(controller: _city, hint: 'e.g. Islamabad', caps: TextCapitalization.words, onChanged: (_) => _dirty()),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextLink(_locating ? 'FINDING YOUR LOCATION...' : 'USE MY CURRENT LOCATION', onTap: _useLocation),
                  ),
                  _label('Area', hint: 'Shown to everyone, e.g. F-10 or Gulberg. Not your exact address.'),
                  VField(controller: _area, hint: 'e.g. F-10', caps: TextCapitalization.words, onChanged: (_) => _dirty()),
                  _label('Pickup address (private)', hint: 'Only you see this. It is shared with the renter after you accept their request.'),
                  VField(controller: _pickup, hint: 'House, street (optional)', maxLines: 2, minLines: 1, radius: 18, onChanged: (_) {
                    _pickupDirty = true;
                    _dirty();
                  }),
                  if (mapsLinkRe.hasMatch(_pickup.text))
                    Align(alignment: Alignment.centerLeft, child: TextLink('OPEN IN MAPS TO CHECK', onTap: _openMap)),
                  if (_rent) ...[
                    _label('Rent price per day'),
                    _money(_rentPrice, 'Price per day'),
                    _label('Deposit', hint: 'Optional. Shown as information only, you and the renter handle it directly.'),
                    _money(_deposit, 'Deposit amount'),
                    _label('Minimum days'),
                    Row(children: [
                      _stepper(Icons.remove, () {
                        if (_minDays > 1) setState(() => _minDays--);
                        _dirty();
                      }),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: Text('$_minDays', style: ts(16, w: FontWeight.w500)),
                      ),
                      _stepper(Icons.add, () {
                        if (_minDays < 30) setState(() => _minDays++);
                        _dirty();
                      }),
                    ]),
                    _label('Handover'),
                    _single(kDelivery, _delivery, (v) => setState(() => _delivery = v)),
                  ],
                  if (_sale) ...[
                    _label('Sale price'),
                    _money(_salePrice, 'Selling price'),
                    _label('Original price', hint: 'Optional'),
                    _money(_origPrice, 'What it cost new'),
                  ],
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(16)),
                    child: Text(
                      'Veloure does not take part in payments. Buyers and renters will message you, and you agree on payment between yourselves.',
                      style: ts(11, w: FontWeight.w300, h: 1.55),
                    ),
                  ),
                  const SizedBox(height: 22),
                  PillButton(_status == 'draft' ? 'PUBLISH' : 'SAVE CHANGES', loading: _publishing, onPressed: _publish),
                  if (_status == 'draft' && _id != null)
                    Center(
                      child: TextLink('SAVE AS DRAFT & EXIT', color: V.muted, onTap: () async {
                        await _save();
                        if (mounted) {
                          ref.invalidate(countsP);
                          context.canPop() ? context.pop() : context.go('/home');
                        }
                      }),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _stepper(IconData i, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: V.fill, shape: BoxShape.circle),
            child: Icon(i, size: 20, color: V.maroon)),
      );

  Widget _addTile(IconData i, String t, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, color: V.maroon, size: 24),
            const SizedBox(height: 4),
            Text(t, style: ts(8.5, w: FontWeight.w600, ls: 1.5, color: V.maroon)),
          ]),
        ),
      );

  Widget _mediaTile(MediaItem m, {bool cover = false}) => GestureDetector(
        onTap: () => _mediaMenu(m),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(fit: StackFit.expand, children: [
            m.isVideo
                ? Container(color: Colors.black, child: const Icon(VI.play, color: Colors.white, size: 26))
                : NetImage(m.url),
            if (cover)
              Positioned(
                left: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: V.maroon, borderRadius: BorderRadius.circular(10)),
                  child: Text('COVER', style: ts(7, w: FontWeight.w600, ls: 1, color: Colors.white)),
                ),
              ),
            if (m.isVideo)
              Positioned(
                left: 4,
                bottom: 4,
                child: Text('VIDEO', style: ts(7.5, w: FontWeight.w600, ls: 1, color: Colors.white)),
              ),
          ]),
        ),
      );

  Widget _uploadingTile(_Up u) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(fit: StackFit.expand, children: [
          u.video ? Container(color: Colors.black12) : Image.memory(u.pick.bytes, fit: BoxFit.cover),
          Container(color: Colors.white.withOpacity(0.55)),
          const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: V.maroon))),
        ]),
      );
}
