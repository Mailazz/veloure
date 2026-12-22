import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../icons.dart';

void toast(BuildContext context, String msg, {bool error = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg, style: ts(12, color: Colors.white, w: FontWeight.w400)),
    backgroundColor: error ? const Color(0xFF8A1D2F) : V.brand,
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 110),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    duration: const Duration(seconds: 3),
  ));
}

Future<bool> confirmDialog(BuildContext context,
    {required String title,
    required String message,
    String yes = 'YES',
    String no = 'CANCEL'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: ts(15, w: FontWeight.w600)),
      content: Text(message, style: ts(12.5, w: FontWeight.w300, h: 1.5)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(no, style: ts(11, w: FontWeight.w600, color: V.muted, ls: 1.5))),
        TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes, style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5))),
      ],
    ),
  );
  return r ?? false;
}

class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool outline;
  final double height;
  const PillButton(this.label,
      {super.key, this.onPressed, this.loading = false, this.outline = false, this.height = 54});

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;
    return Opacity(
      opacity: onPressed == null && !loading ? 0.5 : 1,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: outline
              ? null
              : [BoxShadow(color: V.brand.withOpacity(0.25), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Material(
          color: outline ? V.bg : V.brand,
          shape: StadiumBorder(side: outline ? BorderSide(color: V.maroon, width: 1) : BorderSide.none),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: disabled ? null : onPressed,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: outline ? V.maroon : Colors.white))
                  : Text(label,
                      style: ts(12, w: FontWeight.w600, ls: 3, color: outline ? V.maroon : Colors.white)),
            ),
          ),
        ),
      ),
    );
  }
}

class TextLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  const TextLink(this.label, {super.key, this.onTap, this.color});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Text(label, style: ts(11, w: FontWeight.w600, ls: 2, color: color ?? V.maroon)),
        ),
      );
}

class VField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final Widget? prefix;
  final Widget? suffix;
  final bool obscure;
  final TextInputType? keyboard;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final double radius;
  final double? height;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? action;
  final String? error;
  final bool readOnly;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final TextCapitalization caps;
  final String? prefixText;

  /// Kya type ho sakta hai, jaise sirf digits (FilteringTextInputFormatter.digitsOnly).
  final List<TextInputFormatter>? formatters;
  const VField(
      {super.key,
      this.controller,
      required this.hint,
      this.prefix,
      this.suffix,
      this.obscure = false,
      this.keyboard,
      this.maxLines = 1,
      this.minLines,
      this.maxLength,
      this.radius = 14,
      this.height,
      this.onChanged,
      this.onSubmitted,
      this.action,
      this.error,
      this.readOnly = false,
      this.onTap,
      this.focusNode,
      this.caps = TextCapitalization.none,
      this.prefixText,
      this.formatters});

  @override
  Widget build(BuildContext context) {
    final multi = maxLines > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: BoxConstraints(minHeight: height ?? 50),
          decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(radius)),
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: multi ? 10 : 0),
          child: Row(
            crossAxisAlignment: multi ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              if (prefix != null) ...[Padding(padding: EdgeInsets.only(top: multi ? 4 : 0), child: prefix!), const SizedBox(width: 12)],
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure,
                  keyboardType: keyboard,
                  maxLines: obscure ? 1 : maxLines,
                  minLines: minLines,
                  maxLength: maxLength,
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  textInputAction: action,
                  readOnly: readOnly,
                  onTap: onTap,
                  focusNode: focusNode,
                  textCapitalization: caps,
                  inputFormatters: formatters,
                  style: ts(13, w: FontWeight.w400),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: ts(12.5, w: FontWeight.w300, color: V.muted),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isCollapsed: false,
                    counterText: '',
                    prefixText: prefixText,
                    prefixStyle: ts(13, w: FontWeight.w500),
                    contentPadding: EdgeInsets.symmetric(vertical: multi ? 6 : 15),
                  ),
                ),
              ),
              if (suffix != null) suffix!,
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(left: 14, top: 5),
            child: Text(error!, style: ts(10.5, color: V.maroon, w: FontWeight.w400)),
          ),
      ],
    );
  }
}

class VChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool compact;
  const VChip(this.label, {super.key, this.selected = false, this.onTap, this.compact = false});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 16, vertical: compact ? 7 : 9),
          decoration: BoxDecoration(
            color: selected ? V.brand : V.bg,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: selected ? V.brand : V.chipBorder),
          ),
          child: Text(label,
              style: ts(compact ? 11 : 11.5, w: FontWeight.w500, color: selected ? Colors.white : V.ink)),
        ),
      );
}

class Heading extends StatelessWidget {
  final String text;
  final String? trailing;
  final EdgeInsets padding;
  const Heading(this.text,
      {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 10)});
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(text.toUpperCase(), style: ts(11, w: FontWeight.w600, ls: 2, color: V.maroon)),
            if (trailing != null) Text(trailing!, style: ts(11, w: FontWeight.w300, color: V.muted)),
          ],
        ),
      );
}

class ScreenTitle extends StatelessWidget {
  final String title;
  final bool back;
  final List<Widget> actions;
  const ScreenTitle(this.title, {super.key, this.back = true, this.actions = const []});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Row(
          children: [
            if (back)
              IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(VI.back, color: V.maroon, size: 24))
            else
              const SizedBox(width: 12),
            Expanded(
                child: Text(title.toUpperCase(),
                    style: ts(15, w: FontWeight.w600, ls: 5, color: V.maroon))),
            ...actions,
          ],
        ),
      );
}

class EmptyState extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;
  const EmptyState(this.text, {super.key, this.action, this.onAction, this.icon});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) Icon(icon, size: 40, color: V.chipBorder),
              if (icon != null) const SizedBox(height: 14),
              Text(text,
                  textAlign: TextAlign.center,
                  style: ts(12.5, w: FontWeight.w300, color: V.muted, h: 1.6)),
              if (action != null) ...[
                const SizedBox(height: 18),
                SizedBox(width: 200, child: PillButton(action!, outline: true, height: 44, onPressed: onAction)),
              ],
            ],
          ),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorState(this.message, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message,
                  textAlign: TextAlign.center,
                  style: ts(12.5, w: FontWeight.w300, color: V.muted, h: 1.6)),
              const SizedBox(height: 16),
              SizedBox(width: 160, child: PillButton('TRY AGAIN', outline: true, height: 42, onPressed: onRetry)),
            ],
          ),
        ),
      );
}

class Skeleton extends StatefulWidget {
  final double? width;
  final double? height;
  final double radius;
  const Skeleton({super.key, this.width, this.height, this.radius = 0});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: V.dark
                ? Color.lerp(const Color(0xFF221B1E), const Color(0xFF2E2529), _c.value)
                : Color.lerp(const Color(0xFFF3EDEF), const Color(0xFFE9DEE2), _c.value),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      );
}

class Avatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;
  const Avatar({super.key, this.url, required this.name, this.size = 48});
  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? '?'
        : name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0].toUpperCase()).join();
    if (url != null && url!.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _fallback(initials),
          placeholder: (_, __) => Container(width: size, height: size, color: V.pinkCard),
        ),
      );
    }
    return _fallback(initials);
  }

  Widget _fallback(String initials) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: V.overlay, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(initials, style: ts(size * 0.34, w: FontWeight.w500, color: V.maroon)),
      );
}

class NetImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height});
  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return Container(width: width, height: height, color: V.pinkCard, child: Icon(VI.image, color: V.chipBorder));
    }
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      width: width,
      height: height,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, __) => Container(color: V.pinkCard),
      errorWidget: (_, __, ___) => Container(color: V.pinkCard, child: Icon(VI.image, color: V.chipBorder)),
    );
  }
}

class StarRow extends StatelessWidget {
  final double rating;
  final double size;
  const StarRow(this.rating, {super.key, this.size = 13});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
            5,
            (i) => Icon(i < rating.round() ? VI.starFill : VI.star, size: size, color: V.maroon)),
      );
}

class CountBadge extends StatelessWidget {
  final int count;
  const CountBadge(this.count, {super.key});
  @override
  Widget build(BuildContext context) => count <= 0
      ? const SizedBox.shrink()
      : Container(
          constraints: const BoxConstraints(minWidth: 20),
          height: 20,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(color: V.brand, borderRadius: BorderRadius.circular(10)),
          alignment: Alignment.center,
          child: Text(count > 99 ? '99+' : '$count', style: ts(10.5, w: FontWeight.w600, color: Colors.white)),
        );
}


// ---------------- Paise wale fields ----------------

/// Sirf digits likhne deta hai aur saath saath comma lagata hai: 3000 -> 3,000.
/// Letters, minus, point sab rok deta hai. maxDigits = 7 matlab Rs 9,999,999 tak.
class ThousandsFormatter extends TextInputFormatter {
  final int maxDigits;
  const ThousandsFormatter({this.maxDigits = 7});

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    // Cursor se pehle kitne digits the (taake beech me likhne par cursor na bhage)
    final cut = newValue.selection.end.clamp(0, newValue.text.length);
    var before = newValue.text.substring(0, cut).replaceAll(RegExp(r'[^0-9]'), '').length;
    // Shuru ke zero hatao (0500 -> 500)
    final lead = digits.length - digits.replaceFirst(RegExp(r'^0+'), '').length;
    if (lead > 0) {
      digits = digits.substring(lead);
      before = (before - lead).clamp(0, digits.length);
    }
    if (digits.length > maxDigits) return oldValue; // had se zyada: purana hi rehne do
    final text = formatThousands(digits);
    var pos = 0, seen = 0;
    while (pos < text.length && seen < before) {
      if (text[pos] != ',') seen++;
      pos++;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: pos));
  }
}

/// "3000" -> "3,000"
String formatThousands(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  return b.toString();
}

/// "3,000" -> 3000. Khali ya ghalat ho to null.
int? parseMoney(String text) {
  final d = text.replaceAll(RegExp(r'[^0-9]'), '');
  return d.isEmpty ? null : int.tryParse(d);
}

/// Edit karte waqt purani value comma ke saath dikhane ke liye.
String moneyText(num? v) => v == null ? '' : formatThousands(v.round().toString());

/// Rupay wala field: hamesha "Rs" aage (khali field me bhi), sirf digits, comma khud lagta hai,
/// aur chahein to peeche "/ day" jaisa label.
class MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? unit;
  final ValueChanged<String>? onChanged;
  final String? error;
  final double? height;
  final int maxDigits;
  const MoneyField(
      {super.key,
      required this.controller,
      required this.hint,
      this.unit,
      this.onChanged,
      this.error,
      this.height,
      this.maxDigits = 7});

  @override
  Widget build(BuildContext context) => VField(
        controller: controller,
        hint: hint,
        height: height,
        error: error,
        keyboard: TextInputType.number,
        formatters: [ThousandsFormatter(maxDigits: maxDigits)],
        onChanged: onChanged,
        prefix: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Rs', style: ts(13, w: FontWeight.w600, color: V.maroon)),
          const SizedBox(width: 10),
          Container(width: 1, height: 18, color: V.chipBorder),
        ]),
        suffix: unit == null ? null : Text(unit!, style: ts(12, w: FontWeight.w400, color: V.muted)),
      );
}
