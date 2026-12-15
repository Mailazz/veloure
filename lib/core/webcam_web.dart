// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'media.dart';
import 'theme.dart';

int _viewCount = 0;

/// Mac/PC ke Chrome mein webcam: photo ya video record. Front/back camera badal sakte hain
/// (laptop mein aksar sirf ek webcam hota hai). Cancel karne par null.
Future<Picked?> captureFromWebcam(BuildContext context, {bool video = false, bool front = false}) async {
  final cam = _Cam(front);
  await cam.start(audio: video);
  final viewType = 'veloure-webcam-${_viewCount++}';
  ui_web.platformViewRegistry.registerViewFactory(viewType, (int id) => cam.video);
  try {
    if (!context.mounted) return null;
    return await showDialog<Picked>(
      context: context,
      barrierDismissible: false,
      builder: (c) => _CamDialog(cam: cam, viewType: viewType, video: video),
    );
  } finally {
    cam.stop();
  }
}

class _Cam {
  _Cam(this.front) {
    video
      ..autoplay = true
      ..muted = true;
    video.setAttribute('playsinline', 'true');
    video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'cover';
  }

  bool front;
  html.MediaStream? stream;
  final html.VideoElement video = html.VideoElement();

  Future<void> start({required bool audio}) async {
    stop();
    final devices = html.window.navigator.mediaDevices;
    if (devices == null) throw Exception('Camera is not available in this browser.');
    final facing = front ? 'user' : 'environment';
    try {
      stream = await devices.getUserMedia({'video': {'facingMode': facing}, 'audio': audio});
    } catch (_) {
      try {
        stream = await devices.getUserMedia({'video': {'facingMode': facing}, 'audio': false});
      } catch (_) {
        try {
          stream = await devices.getUserMedia({'video': true, 'audio': false});
        } catch (_) {
          throw Exception('Camera permission is off. Allow the camera for this site in Chrome and try again.');
        }
      }
    }
    video.srcObject = stream;
  }

  void stop() {
    final s = stream;
    if (s == null) return;
    for (final t in s.getTracks()) {
      t.stop();
    }
    stream = null;
  }
}

class _CamDialog extends StatefulWidget {
  final _Cam cam;
  final String viewType;
  final bool video;
  const _CamDialog({required this.cam, required this.viewType, required this.video});

  @override
  State<_CamDialog> createState() => _CamDialogState();
}

class _CamDialogState extends State<_CamDialog> {
  static const _maxSeconds = 20;
  bool _rec = false;
  bool _cancelled = false;
  int _secs = 0;
  Timer? _timer;
  html.MediaRecorder? _recorder;
  final List<html.Blob> _chunks = [];
  String? _err;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _flip() async {
    if (_rec) return;
    widget.cam.front = !widget.cam.front;
    try {
      await widget.cam.start(audio: widget.video);
      if (mounted) setState(() => _err = null);
    } catch (e) {
      if (mounted) setState(() => _err = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _photo() {
    final v = widget.cam.video;
    final w = v.videoWidth;
    final h = v.videoHeight;
    if (w == 0 || h == 0) {
      setState(() => _err = 'Camera is not ready yet. Please try again.');
      return;
    }
    // 1280 px chaudai tak chhota (upload halka rahe)
    final scale = w > 1280 ? 1280 / w : 1.0;
    final cw = (w * scale).round();
    final ch = (h * scale).round();
    final canvas = html.CanvasElement(width: cw, height: ch);
    canvas.context2D.drawImageScaled(v, 0, 0, cw, ch);
    final url = canvas.toDataUrl('image/jpeg', 0.8);
    Navigator.pop(context, Picked(base64Decode(url.substring(url.indexOf(',') + 1)), 'jpg'));
  }

  void _startRec() {
    final stream = widget.cam.stream;
    if (stream == null) return;
    try {
      final mime = html.MediaRecorder.isTypeSupported('video/webm;codecs=vp8,opus') ? 'video/webm;codecs=vp8,opus' : 'video/webm';
      final rc = html.MediaRecorder(stream, {'mimeType': mime});
      _chunks.clear();
      rc.addEventListener('dataavailable', (html.Event e) {
        final d = (e as html.BlobEvent).data;
        if (d != null && d.size > 0) _chunks.add(d);
      });
      rc.addEventListener('stop', (html.Event e) => _finishRec());
      rc.start();
      _recorder = rc;
      _secs = 0;
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _secs++);
        if (_secs >= _maxSeconds) _stopRec();
      });
      setState(() {
        _rec = true;
        _err = null;
      });
    } catch (_) {
      setState(() => _err = 'Video recording is not supported in this browser.');
    }
  }

  void _stopRec() {
    _timer?.cancel();
    final rc = _recorder;
    if (rc != null && rc.state != 'inactive') rc.stop();
  }

  Future<void> _finishRec() async {
    if (_cancelled || !mounted) return;
    final blob = html.Blob(_chunks, 'video/webm');
    if (blob.size > 15 * 1024 * 1024) {
      setState(() {
        _rec = false;
        _err = 'Video is too large (max 15 MB). Record a shorter clip.';
      });
      return;
    }
    final reader = html.FileReader()..readAsArrayBuffer(blob);
    await reader.onLoadEnd.first;
    final r = reader.result;
    final bytes = r is Uint8List ? r : Uint8List.view(r as ByteBuffer);
    if (mounted) Navigator.pop(context, Picked(bytes, 'webm'));
  }

  void _cancel() {
    _cancelled = true;
    _timer?.cancel();
    final rc = _recorder;
    if (rc != null && rc.state != 'inactive') rc.stop();
    Navigator.pop(context);
  }

  String get _mm => '00:${_secs.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final front = widget.cam.front;
    return AlertDialog(
      backgroundColor: Colors.white,
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(height: 320, child: HtmlElementView(viewType: widget.viewType)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(front ? 'Front camera' : 'Back camera', style: ts(12, w: FontWeight.w500, color: V.muted))),
            TextButton.icon(
              onPressed: _rec ? null : _flip,
              icon: const Icon(Icons.flip_camera_android_outlined, size: 18, color: V.maroon),
              label: Text('SWITCH', style: ts(11.5, w: FontWeight.w600, ls: 1.5, color: V.maroon)),
            ),
          ]),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(_err!, style: ts(12, w: FontWeight.w500, color: Colors.red.shade800)),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: _cancel, child: Text('CANCEL', style: ts(12, w: FontWeight.w600, ls: 1.5, color: V.muted))),
        if (!widget.video)
          TextButton(onPressed: _photo, child: Text('TAKE PHOTO', style: ts(12, w: FontWeight.w600, ls: 1.5, color: V.maroon)))
        else if (!_rec)
          TextButton(onPressed: _startRec, child: Text('START RECORDING', style: ts(12, w: FontWeight.w600, ls: 1.5, color: V.maroon)))
        else
          TextButton(onPressed: _stopRec, child: Text('STOP  $_mm', style: ts(12, w: FontWeight.w600, ls: 1.5, color: Colors.red.shade800))),
      ],
    );
  }
}
