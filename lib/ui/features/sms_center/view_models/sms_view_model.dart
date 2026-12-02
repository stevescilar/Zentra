import 'package:flutter/foundation.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../data/services/sms_parser_service.dart';
import '../../../../domain/models/account_wallet.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/sms_inbox_item.dart';
import '../../../../domain/models/sms_rule.dart';
import '../../../../domain/models/transaction_item.dart';

class SmsViewModel extends ChangeNotifier {
  SmsViewModel({required this._repository}) {
    _repository.addListener(_onRepoChanged);
  }

  final FinanceRepository _repository;

  bool _isSyncing = false;
  bool _hasPermission = false;
  SmsSyncSummary? _lastSyncSummary;
  int _selectedTab = 0;

  bool get isSyncing => _isSyncing;
  bool get hasPermission => _hasPermission;
  SmsSyncSummary? get lastSyncSummary => _lastSyncSummary;
  int get selectedTab => _selectedTab;

  void setSelectedTab(int index) {
    if (_selectedTab == index) return;
    _selectedTab = index;
    notifyListeners();
  }

  bool get isAndroidSupported => _repository.isAndroidSmsSupported;
  bool get smsMonitorEnabled => _repository.smsMonitorEnabled;
  bool get autoAllocateSms => _repository.autoAllocateSms;
  String get currency => _repository.currency;

  List<SmsInboxItem> get allSms => _repository.smsInbox;
  List<SmsInboxItem> get pendingSms => _repository.smsInbox
      .where((s) => s.status == SmsAllocationStatus.pendingReview)
      .toList();
  List<SmsInboxItem> get processedSms => _repository.smsInbox
      .where((s) => s.status != SmsAllocationStatus.pendingReview)
      .toList();
  List<SmsRule> get rules => _repository.smsRules;
  List<FinanceCategory> get categories => _repository.categories;
  List<AccountWallet> get wallets => _repository.wallets;
  Map<String, FinanceCategory> get categoriesById => _repository.categoriesById;
  Map<String, AccountWallet> get walletsById => _repository.walletsById;

  Future<void> refreshPermissionStatus() async {
    _hasPermission = await _repository.hasSmsPermissions();
    notifyListeners();
  }

  Future<bool> requestPermissions() async {
    _hasPermission = await _repository.requestSmsPermissionsAndStart();
    notifyListeners();
    return _hasPermission;
  }

  Future<void> setSmsMonitorEnabled(bool value) =>
      _repository.setSetting('sms_monitor_enabled', value ? '1' : '0');

  Future<void> setAutoAllocateSms(bool value) =>
      _repository.setSetting('auto_allocate_sms', value ? '1' : '0');

  Future<SmsSyncSummary> syncAndroidInbox() async {
    _isSyncing = true;
    notifyListeners();
    try {
      final summary = await _repository.syncAndroidInbox();
      _lastSyncSummary = summary;
      return summary;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<SmsSyncSummary> clearDataAndScanSms() async {
    _isSyncing = true;
    notifyListeners();
    try {
      final summary = await _repository.clearDataAndScanSms();
      _lastSyncSummary = summary;
      return summary;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<SmsInboxItem?> testOrIngestRawSms({
    required String sender,
    required String body,
  }) {
    return _repository.ingestSmsMessage(
      RawSmsMessage(
        platformMessageId: 'manual_${DateTime.now().microsecondsSinceEpoch}',
        sender: sender.trim().isEmpty ? 'MPESA' : sender.trim(),
        body: body.trim(),
        receivedAt: DateTime.now(),
      ),
    );
  }

  String? suggestRuleKeyword(SmsInboxItem item) =>
      _repository.suggestRuleKeyword(item);

  Future<SmsRule?> approveSms(
    SmsInboxItem item, {
    TransactionType? type,
    String? categoryId,
    String? walletId,
    String? title,
    bool learnRule = true,
    String? customRuleKeyword,
  }) =>
      _repository.approveSmsItem(
        item,
        type: type,
        categoryId: categoryId,
        walletId: walletId,
        title: title,
        learnRule: learnRule,
        customRuleKeyword: customRuleKeyword,
      );

  Future<void> ignoreSms(String smsId) => _repository.ignoreSmsItem(smsId);

  Future<void> undoAutoAllocated(SmsInboxItem item) =>
      _repository.undoAutoAllocatedSms(item);

  Future<void> saveRule(SmsRule rule) => _repository.saveSmsRule(rule);

  Future<void> deleteRule(String id) => _repository.deleteSmsRule(id);

  void _onRepoChanged() => notifyListeners();

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}
