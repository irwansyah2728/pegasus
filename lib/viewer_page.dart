import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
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

  Future<void> connect() async {
    setState(() {
      busy = true;
      status = 'Menghubungkan...';
    });
    try {
      await ready;
      final ws = await WebSocket.connect('ws://${ip.text.trim()}:$port')
          .timeout(const Duration(seconds: 10));
      socket = ws;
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
      }));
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

  Future<void> disconnect([String message = '']) async {
    final ws = socket;
    final peer = pc;
    socket = null;
    pc = null;
    // Sudah diputus sebelumnya: jangan timpa pesannya.
    if (ws == null && !busy) return;
    busy = false;
    if (mounted) {
      setState(() {
        video.srcObject = null;
        status = message;
      });
    }
    await ws?.close();
    await peer?.close();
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
            child: const Text('Hubungkan'),
          ),
          const SizedBox(height: 16),
          Text(status),
        ],
      ),
    );
  }
}
