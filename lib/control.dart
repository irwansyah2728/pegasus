import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Layar laptop plus kontrolnya.
class ControlView extends StatefulWidget {
  const ControlView({
    super.key,
    required this.video,
    required this.send,
    required this.onClose,
  });

  final RTCVideoRenderer video;
  final void Function(Map<String, dynamic>) send;
  final VoidCallback onClose;

  @override
  State<ControlView> createState() => _ControlViewState();
}

class _ControlViewState extends State<ControlView> {
  final text = TextEditingController();
  bool zoom = false;
  bool keyboard = false;
  Offset rest = Offset.zero; // sisa pecahan gerakan
  double scrollRest = 0;

  void move(ScaleUpdateDetails d) {
    if (d.pointerCount >= 2) {
      scrollRest += d.focalPointDelta.dy * 4;
      final y = scrollRest.truncate();
      if (y != 0) widget.send({'type': 'scroll', 'y': y});
      scrollRest -= y;
    } else {
      rest += d.focalPointDelta * 1.5;
      final x = rest.dx.truncate();
      final y = rest.dy.truncate();
      if (x != 0 || y != 0) widget.send({'type': 'move', 'x': x, 'y': y});
      rest -= Offset(x.toDouble(), y.toDouble());
    }
  }

  void sendText() {
    if (text.text.isEmpty) return;
    widget.send({'type': 'text', 'text': text.text});
    text.clear();
  }

  Widget keyButton(String label, String key) => TextButton(
        onPressed: () => widget.send({'type': 'key', 'key': key}),
        child: Text(label),
      );

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    InteractiveViewer(
                        maxScale: 5, child: RTCVideoView(widget.video)),
                    if (!zoom)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.send({'type': 'left'}),
                        onLongPress: () => widget.send({'type': 'right'}),
                        onScaleUpdate: move,
                      ),
                  ],
                ),
              ),
              if (keyboard)
                Material(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: text,
                        autofocus: true,
                        autocorrect: false,
                        onSubmitted: (_) => sendText(),
                        decoration: InputDecoration(
                          hintText: 'Ketik lalu kirim',
                          contentPadding: const EdgeInsets.all(12),
                          suffixIcon: IconButton(
                            onPressed: sendText,
                            icon: const Icon(Icons.send),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          keyButton('Enter', 'enter'),
                          keyButton('Hapus', 'backspace'),
                          keyButton('Tab', 'tab'),
                          keyButton('Esc', 'esc'),
                        ],
                      ),
                    ],
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    color: Colors.white,
                    onPressed: () => setState(() => zoom = !zoom),
                    icon: Icon(zoom ? Icons.mouse : Icons.zoom_in),
                  ),
                  IconButton(
                    color: Colors.white,
                    onPressed: () => setState(() => keyboard = !keyboard),
                    icon: const Icon(Icons.keyboard),
                  ),
                  IconButton(
                    color: Colors.white,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}
