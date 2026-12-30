import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'common.dart';
import 'control.dart';
import 'update.dart';

class ViewerPage extends StatefulWidget {
  const ViewerPage({super.key});

  @override
  State<ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<ViewerPage> {
  final ip = TextEditingController();
  final password = TextEditingController();
  final video = RTCVideoRenderer();
  late final Future<void> ready = video.initialize();
  WebSocket? socket;
  RTCPeerConnection? pc;
  String status = '';
  bool busy = false;
  static const service = MethodChannel('pegasus/share');
  bool share = false; // true: layar HP yang dibagikan
  bool sharing = false;
  MediaStream? stream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkUpdate(context);
    });
    loadSaved();
  }

  Future<void> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    ip.text = prefs.getString('ip') ?? '';
    password.text = prefs.getString('password') ?? '';
  }

  /// Disimpan hanya setelah laptop menerima kata sandinya.
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ip', ip.text.trim());
    await prefs.setString('password', password.text.trim());
  }

  Future<void> connect({bool shareScreen = false}) async {
    share = shareScreen;
    setState(() {
      busy = true;
      status = 'Menghubungkan...';
    });
    try {
      await ready;
      final ws = await WebSocket.connect('ws://${ip.text.trim()}:$port')
          .timeout(const Duration(seconds: 10));
      socket = ws;
      ws.pingInterval = const Duration(seconds: 10);
      ws.listen((data) async {
        try {
          await onMessage(ws, jsonDecode(data as String));
        } catch (e) {
          await disconnect('Error: $e');
        }
      },
          onDone: () => disconnect('Terputus. Cek kata sandi.'),
          onError: (e) => disconnect('Error: $e'));
    } catch (e) {
      await disconnect('Gagal konek: $e');
    }
  }

  Future<void> onMessage(WebSocket ws, dynamic msg) async {
    if (msg['type'] == 'challenge') {
      ws.add(jsonEncode({
        'type': 'auth',
        'proof': proof(password.text.trim(), msg['nonce']),
        'mode': share ? 'share' : 'view',
      }));
    } else if (msg['type'] == 'ready') {
      await save();
      await shareTo(ws);
    } else if (msg['type'] == 'gesture' || msg['type'] == 'global') {
      // Kontrol hanya diterima selama layar sedang dibagikan.
      if (sharing) {
        await service.invokeMethod('input', msg as Map<String, dynamic>);
      }
    } else if (msg['type'] == 'answer') {
      await pc?.setRemoteDescription(
          RTCSessionDescription(msg['sdp'], 'answer'));
      await tune(pc!, scale: 1.5);
      await lighten();
      if (mounted) setState(() => sharing = true);
    } else if (msg['type'] == 'offer') {
      await save();
      final peer = await createPeerConnection({'iceServers': []});
      pc = peer;
      peer.onTrack = (event) {
        if (mounted && event.streams.isNotEmpty) {
          setState(() => video.srcObject = event.streams.first);
        }
      };
      await peer
          .setRemoteDescription(RTCSessionDescription(msg['sdp'], 'offer'));
      final answer = await localSdp(peer, await peer.createAnswer());
      ws.add(jsonEncode({'type': 'answer', 'sdp': answer.sdp}));
    }
  }

  Future<void> shareTo(WebSocket ws) async {
    // Urutannya penting: izin dulu, lalu service, baru rekam layar.
    if (!await Helper.requestCapturePermission()) {
      return disconnect('Izin berbagi layar ditolak');
    }
    await service.invokeMethod('start');
    final media = await navigator.mediaDevices
        .getDisplayMedia({'video': true, 'audio': false});
    stream = media;
    final peer = await createPeerConnection({'iceServers': []});
    pc = peer;
    for (final track in media.getTracks()) {
      await peer.addTrack(track, media);
    }
    final offer = await localSdp(peer, await peer.createOffer());
    ws.add(jsonEncode({'type': 'offer', 'sdp': offer.sdp}));
  }

  /// Kecilkan kiriman video supaya gerakannya lebih lancar.
  Future<void> lighten() async {
    for (final sender in await pc?.getSenders() ?? <RTCRtpSender>[]) {
      final params = sender.parameters;
      for (final e in params.encodings ?? <RTCRtpEncoding>[]) {
        e.scaleResolutionDownBy = 1.5;
        e.maxFramerate = 30;
        e.maxBitrate = 2500000;
      }
      params.degradationPreference =
          RTCDegradationPreference.MAINTAIN_FRAMERATE;
      await sender.setParameters(params);
    }
  }

  Future<void> openControl() async {
    if (await service.invokeMethod<bool>('controlOn') ?? false) {
      setState(() => status = 'Izin kontrol sudah aktif');
    } else {
      await service.invokeMethod('openSettings');
    }
  }

  Future<void> disconnect([String message = '']) async {
    final ws = socket;
    final peer = pc;
    socket = null;
    pc = null;
    // Sudah diputus sebelumnya: jangan timpa pesannya.
    if (ws == null && !busy) return;
    busy = false;
    final media = stream;
    stream = null;
    if (mounted) {
      setState(() {
        sharing = false;
        video.srcObject = null;
        status = message;
      });
    }
    await ws?.close();
    for (final track in media?.getTracks() ?? <MediaStreamTrack>[]) {
      await track.stop();
    }
    await media?.dispose();
    await peer?.close();
    if (share) await service.invokeMethod('stop');
  }

  @override
  void dispose() {
    socket?.close();
    pc?.close();
    video.dispose();
    ip.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (video.srcObject != null) {
      return ControlView(
        video: video,
        send: (msg) => socket?.add(jsonEncode(msg)),
        onClose: disconnect,
      );
    }
    if (sharing) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pegasus')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Layar HP sedang tampil di laptop'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: disconnect,
                child: const Text('Berhenti'),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Pegasus')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: ip,
            decoration: const InputDecoration(labelText: 'IP laptop'),
            keyboardType: TextInputType.url,
          ),
          TextField(
            controller: password,
            decoration: const InputDecoration(labelText: 'Kata sandi'),
            autocorrect: false,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : connect,
            child: const Text('Lihat layar laptop'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : () => connect(shareScreen: true),
            child: const Text('Bagikan layar HP ke laptop'),
          ),
          TextButton(
            onPressed: openControl,
            child: const Text('Izin kontrol dari laptop'),
          ),
          const SizedBox(height: 16),
          Text(status),
        ],
      ),
    );
  }
}
