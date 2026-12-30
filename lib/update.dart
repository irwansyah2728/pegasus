import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

const repo = 'irwansyah2728/pegasus';
const build = int.fromEnvironment('BUILD');

/// Tampilkan dialog kalau ada rilis yang lebih baru di GitHub.
Future<void> checkUpdate(BuildContext context) async {
  if (build == 0) return; // flutter run biasa
  final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await http.getUrl(
        Uri.parse('https://api.github.com/repos/$repo/releases/latest'));
    request.headers.set(HttpHeaders.userAgentHeader, 'pegasus');
    final response = await request.close();
    if (response.statusCode != 200) return;
    final data = jsonDecode(await response.transform(utf8.decoder).join());
    final latest =
        int.tryParse('${data['tag_name']}'.replaceFirst('build-', ''));
    if (latest == null || latest <= build || !context.mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const UpdateDialog(),
    );
  } catch (_) {
    // Tidak ada internet: abaikan.
  } finally {
    http.close();
  }
}

/// Unduh APK di dalam aplikasi, lalu buka layar pemasangan Android.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({super.key});

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  String status = 'Versi baru Pegasus sudah tersedia.';
  double? progress; // null: tidak sedang mengunduh
  File? apk;
  HttpClient? http;

  Future<void> download() async {
    setState(() {
      progress = 0;
      status = 'Mengunduh...';
    });
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    http = client;
    try {
      final request = await client.getUrl(Uri.parse(
          'https://github.com/$repo/releases/latest/download/pegasus.apk'));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('kode ${response.statusCode}');
      }
      final folder = await getTemporaryDirectory();
      final file = File('${folder.path}/pegasus-update.apk');
      final out = file.openWrite();
      var received = 0;
      try {
        await for (final chunk
            in response.timeout(const Duration(seconds: 30))) {
          out.add(chunk);
          received += chunk.length;
          if (mounted && response.contentLength > 0) {
            setState(() => progress = received / response.contentLength);
          }
        }
      } finally {
        await out.close();
      }
      if (response.contentLength > 0 && received != response.contentLength) {
        throw const HttpException('unduhan tidak lengkap');
      }
      if (!mounted) return;
      apk = file;
      setState(() {
        progress = null;
        status = 'Selesai diunduh.';
      });
      await install();
    } catch (e) {
      if (mounted) {
        setState(() {
          progress = null;
          status = 'Gagal mengunduh: $e';
        });
      }
    } finally {
      client.close();
    }
  }

  Future<void> install() async {
    final result = await OpenFilex.open(apk!.path);
    if (mounted && result.type != ResultType.done) {
      setState(() => status = 'Izinkan pemasangan, lalu tekan Pasang. '
          '(${result.message})');
    }
  }

  @override
  void dispose() {
    http?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Ada update'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(status),
            if (progress != null) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 8),
              Text('${(progress! * 100).round()}%'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Nanti'),
          ),
          if (progress == null)
            FilledButton(
              onPressed: apk == null ? download : install,
              child: Text(apk == null ? 'Update' : 'Pasang'),
            ),
        ],
      );
}
