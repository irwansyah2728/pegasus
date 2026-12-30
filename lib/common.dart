import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

const port = 8765;

/// Teks acak untuk kata sandi dan nonce.
String randomText(int length) {
  const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
  final r = Random.secure();
  return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
}

/// Bukti tahu kata sandi, tanpa mengirim kata sandinya.
String proof(String password, String nonce) =>
    Hmac(sha256, utf8.encode(password)).convert(utf8.encode(nonce)).toString();

/// Tunggu semua alamat ICE terkumpul supaya cukup sekali kirim SDP.
Future<RTCSessionDescription> localSdp(
    RTCPeerConnection pc, RTCSessionDescription sdp) async {
  final done = Completer<void>();
  pc.onIceGatheringState = (state) {
    if (state == RTCIceGatheringState.RTCIceGatheringStateComplete &&
        !done.isCompleted) {
      done.complete();
    }
  };
  await pc.setLocalDescription(sdp);
  await done.future.timeout(const Duration(seconds: 3), onTimeout: () {});
  return (await pc.getLocalDescription())!;
}
