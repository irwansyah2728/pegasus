import 'dart:io';
import 'package:flutter/material.dart';
import 'host_page.dart';
import 'viewer_page.dart';

void main() => runApp(const PegasusApp());

class PegasusApp extends StatelessWidget {
  const PegasusApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pegasus',
        theme: ThemeData(colorSchemeSeed: Colors.indigo),
        // Laptop membagikan layar, HP menonton.
        home: Platform.isWindows ? const HostPage() : const ViewerPage(),
      );
}
