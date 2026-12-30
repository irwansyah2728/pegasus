import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Layar HP di laptop, bisa diklik dan digeser.
class PhoneView extends StatefulWidget {
  const PhoneView({
    super.key,
    required this.video,
    required this.send,
    required this.onClose,
  });

  final RTCVideoRenderer video;
  final void Function(Map<String, dynamic>) send;
  final VoidCallback onClose;

  @override
  State<PhoneView> createState() => _PhoneViewState();
}

class _PhoneViewState extends State<PhoneView> {
  Offset from = Offset.zero;
  Offset to = Offset.zero;
  DateTime started = DateTime.now();
  DateTime scrolled = DateTime.now();

  void gesture(Offset a, Offset b, Size size, int ms) => widget.send({
        'type': 'gesture',
        'x1': a.dx / size.width,
        'y1': a.dy / size.height,
        'x2': b.dx / size.width,
        'y2': b.dy / size.height,
        'ms': ms,
      });

  void scroll(PointerScrollEvent e, Size size) {
    final now = DateTime.now();
    if (now.difference(scrolled).inMilliseconds < 250) return;
    scrolled = now;
    final dy = size.height * (e.scrollDelta.dy > 0 ? -0.25 : 0.25);
    gesture(e.localPosition, e.localPosition + Offset(0, dy), size, 200);
  }

  Widget button(IconData icon, String hint, String action) => IconButton(
        color: Colors.white,
        tooltip: hint,
        onPressed: () => widget.send({'type': 'global', 'action': action}),
        icon: Icon(icon),
      );

  Widget screen() => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        return Listener(
          onPointerSignal: (e) {
            if (e is PointerScrollEvent) scroll(e, size);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) =>
                gesture(d.localPosition, d.localPosition, size, 50),
            onLongPressStart: (d) =>
                gesture(d.localPosition, d.localPosition, size, 700),
            onSecondaryTap: () =>
                widget.send({'type': 'global', 'action': 'back'}),
            onPanStart: (d) {
              from = to = d.localPosition;
              started = DateTime.now();
            },
            onPanUpdate: (d) => to = d.localPosition,
            onPanEnd: (_) => gesture(from, to, size,
                DateTime.now().difference(started).inMilliseconds),
            child: RTCVideoView(widget.video),
          ),
        );
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Column(
          children: [
            Expanded(
              // Area klik dibuat pas seukuran gambar HP.
              child: ValueListenableBuilder<RTCVideoValue>(
                valueListenable: widget.video,
                builder: (context, value, _) => Center(
                  child: AspectRatio(
                    aspectRatio: value.aspectRatio,
                    child: screen(),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                button(Icons.arrow_back, 'Kembali', 'back'),
                button(Icons.circle_outlined, 'Home', 'home'),
                button(Icons.crop_square, 'Aplikasi terakhir', 'recents'),
                const SizedBox(width: 32),
                IconButton(
                  color: Colors.white,
                  tooltip: 'Putuskan',
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ],
        ),
      );
}
