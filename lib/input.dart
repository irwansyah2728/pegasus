import 'dart:ffi';
import 'package:ffi/ffi.dart';

// Kirim mouse dan keyboard ke Windows lewat user32.dll.
final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');

final _mouse = _user32.lookupFunction<
    Void Function(Uint32, Int32, Int32, Int32, IntPtr),
    void Function(int, int, int, int, int)>('mouse_event');

/// Susunan struct INPUT (versi keyboard) di Windows 64-bit, 40 byte.
final class _KeyInput extends Struct {
  @Uint32()
  external int type;
  @Uint32()
  external int padding;
  @Uint16()
  external int vk;
  @Uint16()
  external int scan;
  @Uint32()
  external int flags;
  @Uint32()
  external int time;
  @IntPtr()
  external int extra;
  @Uint64()
  external int tail;
}

final _sendInput = _user32.lookupFunction<
    Uint32 Function(Uint32, Pointer<_KeyInput>, Int32),
    int Function(int, Pointer<_KeyInput>, int)>('SendInput');

void _key(int vk, int scan, int flags) {
  final p = calloc<_KeyInput>();
  p.ref
    ..type = 1
    ..vk = vk
    ..scan = scan
    ..flags = flags;
  _sendInput(1, p, sizeOf<_KeyInput>());
  calloc.free(p);
}

void _press(int vk) {
  _key(vk, 0, 0);
  _key(vk, 0, 2); // lepas
}

const _keys = {'enter': 0x0D, 'backspace': 0x08, 'tab': 0x09, 'esc': 0x1B};

/// Jalankan satu perintah dari HP.
void runInput(Map<String, dynamic> msg) {
  switch (msg['type']) {
    case 'move':
      _mouse(0x0001, msg['x'] as int, msg['y'] as int, 0, 0);
    case 'left':
      _mouse(0x0002, 0, 0, 0, 0);
      _mouse(0x0004, 0, 0, 0, 0);
    case 'right':
      _mouse(0x0008, 0, 0, 0, 0);
      _mouse(0x0010, 0, 0, 0, 0);
    case 'scroll':
      _mouse(0x0800, 0, 0, msg['y'] as int, 0);
    case 'key':
      final vk = _keys[msg['key']];
      if (vk != null) _press(vk);
    case 'text':
      for (final unit in (msg['text'] as String).codeUnits) {
        _key(0, unit, 4); // unicode tekan
        _key(0, unit, 6); // unicode lepas
      }
  }
}
