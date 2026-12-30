import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'common.dart';
import 'input.dart';
import 'phone.dart';

class HostPage extends StatefulWidget {
  const HostPage({super.key});

  @override
  State<HostPage> createState() => _HostPageState();
}

class _HostPageState extends State<HostPage> {
  static const runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  String password = '';
  bool autoStart = false;
  String status = 'Menyiapkan...';
  List<String> addresses = [];
  HttpServer? server;
  WebSocket? client;
  RTCPeerConnection? pc;
  MediaStream? stream;
  final video = RTCVideoRenderer(); // layar HP
  late final Future<void> ready = video.initialize();

  @override
  void initState() {
    super.initState();
    start();
  }

  void show(String text) {
    if (mounted) setState(() => status = text);
  }

  Future<void> newPassword() async {
    final prefs = await SharedPreferences.getInstance();
    final value = randomText(10);
    await prefs.setString('password', value);
    await client?.close();
    if (mounted) setState(() => password = value);
  }

  Future<void> setAutoStart(bool on) async {
    final result = await Process.run('reg', [
      if (on) ...[
        'add', runKey, '/v', 'Pegasus', '/t', 'REG_SZ',
        '/d', '"${Platform.resolvedExecutable}"', '/f',
      ] else ...['delete', runKey, '/v', 'Pegasus', '/f'],
    ]);
    if (result.exitCode != 0) return show('Gagal mengubah auto-start');
    if (mounted) setState(() => autoStart = on);
  }

  Future<void> start() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      password = prefs.getString('password') ?? '';
      if (password.isEmpty) {
        password = randomText(10);
        await prefs.setString('password', password);
      }
      final query =
          await Process.run('reg', ['query', runKey, '/v', 'Pegasus']);
      autoStart = query.exitCode == 0;
      final nets =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      addresses = [
        for (final n in nets)
          for (final a in n.addresses) '${a.address}  (${n.name})'
      ];
      server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      show('Menunggu HP...');
      server!.listen(handle);
    } catch (e) {
      show('Gagal mulai: $e');
    }
  }

  Future<void> handle(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request) || client != null) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(request);
    if (client != null) {
      await socket.close();
      return;
    }
    client = socket;
    // Sambungan yang putus mendadak ikut terdeteksi dan dilepas.
    socket.pingInterval = const Duration(seconds: 10);
    final nonce = randomText(32);
    var trusted = false;
    var mode = 'view';
    socket.add(jsonEncode({'type': 'challenge', 'nonce': nonce}));
    // Putuskan kalau tidak login dalam 10 detik.
    Future.delayed(const Duration(seconds: 10), () {
      if (!trusted) socket.close();
    });

    socket.listen((data) async {
      try {
        final msg = jsonDecode(data as String);
        if (!trusted) {
          if (msg['type'] != 'auth' ||
              msg['proof'] != proof(password, nonce)) {
            // Jeda supaya tebakan kata sandi jadi lambat.
            await Future.delayed(const Duration(seconds: 3));
            await socket.close();
            return;
          }
          trusted = true;
          mode = msg['mode'] == 'share' ? 'share' : 'view';
          if (mode == 'share') {
            socket.add(jsonEncode({'type': 'ready'}));
          } else {
            await share(socket);
          }
        } else if (msg['type'] == 'offer' && mode == 'share') {
          await receive(socket, msg['sdp']);
        } else if (msg['type'] == 'answer') {
          await pc?.setRemoteDescription(
              RTCSessionDescription(msg['sdp'], 'answer'));
          await tune(pc!);
          show('HP tersambung');
        } else if (mode == 'view') {
          runInput(msg as Map<String, dynamic>);
        }
      } catch (e) {
        show('Error: $e');
        await socket.close();
      }
    }, onDone: stop, onError: (_) => stop());
  }

  Future<void> share(WebSocket socket) async {
    final screens =
        await desktopCapturer.getSources(types: [SourceType.Screen]);
    stream = await navigator.mediaDevices.getDisplayMedia({
      'video': {
        'deviceId': {'exact': screens.first.id},
        'mandatory': {'frameRate': 30.0},
      },
      'audio': false,
    });
    pc = await createPeerConnection({'iceServers': []});
    for (final track in stream!.getTracks()) {
      await pc!.addTrack(track, stream!);
    }
    final offer = await localSdp(pc!, await pc!.createOffer());
    socket.add(jsonEncode({'type': 'offer', 'sdp': offer.sdp}));
  }

  /// Terima layar dari HP.
  Future<void> receive(WebSocket socket, String sdp) async {
    await ready;
    final peer = await createPeerConnection({'iceServers': []});
    pc = peer;
    peer.onTrack = (event) {
      if (mounted && event.streams.isNotEmpty) {
        setState(() => video.srcObject = event.streams.first);
      }
    };
    await peer.setRemoteDescription(RTCSessionDescription(sdp, 'offer'));
    final answer = await localSdp(peer, await peer.createAnswer());
    socket.add(jsonEncode({'type': 'answer', 'sdp': answer.sdp}));
    show('Menerima layar HP');
  }

  Future<void> stop() async {
    if (mounted) setState(() => video.srcObject = null);
    for (final track in stream?.getTracks() ?? <MediaStreamTrack>[]) {
      await track.stop();
    }
    await stream?.dispose();
    await pc?.close();
    stream = null;
    pc = null;
    client = null;
    show('Menunggu HP...');
  }

  @override
  void dispose() {
    client?.close();
    server?.close(force: true);
    video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => video.srcObject != null
      ? PhoneView(
          video: video,
          send: (msg) => client?.add(jsonEncode(msg)),
          onClose: () => client?.close(),
        )
      : Scaffold(
        appBar: AppBar(title: const Text('Pegasus - Laptop')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(status, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              const Text('Kata sandi:'),
              SelectableText(password,
                  style: Theme.of(context).textTheme.headlineMedium),
              TextButton(
                onPressed: newPassword,
                child: const Text('Ganti kata sandi'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jalankan otomatis saat masuk Windows'),
                value: autoStart,
                onChanged: setAutoStart,
              ),
              const SizedBox(height: 16),
              const Text('Alamat IP laptop (pakai IP Tailscale, 100.x.x.x):'),
              for (final a in addresses) SelectableText(a),
            ],
          ),
        ),
      );
}
