import 'package:flutter/material.dart';

import '../data/repositories/finance_repository.dart';
import '../data/services/pdf_export_service.dart';
import '../ui/core/theme/zentra_theme.dart';
import '../ui/features/home/views/app_shell.dart';

class ZentraApp extends StatefulWidget {
  const ZentraApp({
    super.key,
    required this.repository,
    this.pdfExportService = const PdfExportService(),
  });

  final FinanceRepository repository;
  final PdfExportService pdfExportService;

  @override
  State<ZentraApp> createState() => _ZentraAppState();
}

class _ZentraAppState extends State<ZentraApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zentra Finance',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ZentraTheme.light(),
      darkTheme: ZentraTheme.dark(),
      home: AppShell(
        repository: widget.repository,
        pdfExportService: widget.pdfExportService,
        themeMode: _themeMode,
        onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
      ),
    );
  }
}
