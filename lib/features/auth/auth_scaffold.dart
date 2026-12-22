import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// Hero photo upar, neeche white sheet. Login / signup / forgot sab yahi use karte hain.
class AuthScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final bool back;
  const AuthScaffold({super.key, required this.title, this.subtitle, required this.child, this.back = false});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final heroH = (h * 0.36).clamp(230.0, 360.0);
    return Scaffold(
      backgroundColor: V.bg,
      resizeToAvoidBottomInset: true,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            SizedBox(
              height: heroH + 28,
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 28,
                    child: Image.asset('assets/images/auth_hero.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter),
                  ),
                  Positioned.fill(
                    bottom: 28,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black.withOpacity(0.0), Colors.black.withOpacity(0.18)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      height: 30,
                      decoration: BoxDecoration(
                        color: V.bg,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                      ),
                    ),
                  ),
                  if (back)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 4,
                      left: 8,
                      child: IconButton(
                        style: IconButton.styleFrom(backgroundColor: V.bg.withOpacity(0.85)),
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: V.maroon),
                      ),
                    ),
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 18,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Text('VELOURE',
                          style: ts(20, w: FontWeight.w700, ls: 8, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 4, 26, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: ts(16, w: FontWeight.w600, ls: 5, color: V.maroon)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(subtitle!,
                        textAlign: TextAlign.center,
                        style: ts(12, w: FontWeight.w300, color: V.muted, h: 1.5)),
                  ],
                  const SizedBox(height: 22),
                  child,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(children: [
          Expanded(child: Divider(color: V.divider)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text('OR', style: ts(10, w: FontWeight.w500, ls: 3, color: V.muted)),
          ),
          Expanded(child: Divider(color: V.divider)),
        ]),
      );
}
