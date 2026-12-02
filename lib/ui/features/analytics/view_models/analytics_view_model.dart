import 'package:flutter/foundation.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../data/services/pdf_export_service.dart';
import '../../../../domain/models/analytics_models.dart';

class AnalyticsViewModel extends ChangeNotifier {
  AnalyticsViewModel({
    required this._repository,
    required PdfExportService pdfExportService,
  }) : _pdfService = pdfExportService {
    _repository.addListener(_onRepoChanged);
  }

  final FinanceRepository _repository;
  final PdfExportService _pdfService;

  AnalyticsGranularity _granularity = AnalyticsGranularity.daily;
  DateTime _anchorDate = DateTime.now();

  AnalyticsGranularity get granularity => _granularity;
  DateTime get anchorDate => _anchorDate;
  String get currency => _repository.currency;

  AnalyticsSnapshot get snapshot => _repository.computeAnalytics(
        granularity: _granularity,
        anchorDate: _anchorDate,
      );

  void setGranularity(AnalyticsGranularity granularity) {
    if (_granularity == granularity) return;
    _granularity = granularity;
    notifyListeners();
  }

  void stepPeriod(int delta) {
    _anchorDate = switch (_granularity) {
      AnalyticsGranularity.daily =>
        DateTime(_anchorDate.year, _anchorDate.month + delta, 1),
      AnalyticsGranularity.monthly =>
        DateTime(_anchorDate.year + delta, _anchorDate.month, 1),
      AnalyticsGranularity.yearly =>
        DateTime(_anchorDate.year + delta, _anchorDate.month, 1),
    };
    notifyListeners();
  }

  void resetToCurrent() {
    _anchorDate = DateTime.now();
    notifyListeners();
  }

  Future<PdfExportResult> exportAnalyticsSummaryPdf() async {
    final snap = snapshot;
    final document = await _pdfService.buildAnalyticsSummaryPdf(
      snapshot: snap,
      currency: currency,
    );
    return _pdfService.savePdfFile(
      prefix: 'zentra_analytics_${snap.granularity.name}',
      document: document,
    );
  }

  Future<PdfExportResult> exportPeriodTransactionsPdf() async {
    final snap = snapshot;
    final document = await _pdfService.buildTransactionsPdf(
      transactions: snap.transactions,
      categoriesById: _repository.categoriesById,
      walletsById: _repository.walletsById,
      currency: currency,
      reportSubtitle: '${snap.granularity.label} Period (${snap.rangeLabel})',
    );
    return _pdfService.savePdfFile(
      prefix: 'zentra_tx_${snap.granularity.name}',
      document: document,
    );
  }

  Future<void> sharePdf(PdfExportResult result) =>
      _pdfService.shareExport(result, subject: 'Zentra Analytics PDF');

  void _onRepoChanged() => notifyListeners();

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}
