import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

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

    final apk = Uri.parse(
        'https://github.com/$repo/releases/latest/download/pegasus.apk');
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Ada update'),
        content: const Text('Versi baru Pegasus sudah tersedia.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () =>
                launchUrl(apk, mode: LaunchMode.externalApplication),
            child: const Text('Unduh'),
          ),
        ],
      ),
    );
  } catch (_) {
    // Tidak ada internet: abaikan.
  } finally {
    http.close();
  }
}
