import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'sms_parser_service.dart';

class SmsPlatformService {
  SmsPlatformService();

  static const MethodChannel _methodChannel =
      MethodChannel('com.zentra.zentra/sms');
  static const EventChannel _eventChannel =
      EventChannel('com.zentra.zentra/sms_stream');

  StreamSubscription<dynamic>? _nativeSub;
  final StreamController<RawSmsMessage> _incomingController =
      StreamController<RawSmsMessage>.broadcast();

  bool get isSupportedAndroid => !kIsWeb && Platform.isAndroid;

  Stream<RawSmsMessage> get incomingSmsStream => _incomingController.stream;

  Future<bool> hasPermissions() async {
    if (!isSupportedAndroid) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>('hasPermissions');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    if (!isSupportedAndroid) return false;
    try {
      final granted =
          await _methodChannel.invokeMethod<bool>('requestPermissions') ??
              false;
      if (granted) {
        startListening();
      }
      return granted;
    } catch (_) {
      return false;
    }
  }

  Future<List<RawSmsMessage>> readInbox({
    DateTime? since,
    int limit = 150,
  }) async {
    if (!isSupportedAndroid) return const [];
    try {
      final rawList = await _methodChannel.invokeMethod<List<dynamic>>(
        'readInbox',
        {
          'sinceMillis': since?.millisecondsSinceEpoch ?? 0,
          'limit': limit,
        },
      );
      if (rawList == null) return const [];
      return rawList
          .whereType<Map<dynamic, dynamic>>()
          .map(_mapToRawSms)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  void startListening() {
    if (!isSupportedAndroid || _nativeSub != null) return;
    _nativeSub = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is Map<dynamic, dynamic>) {
          _incomingController.add(_mapToRawSms(event));
        }
      },
      onError: (_) {},
    );
  }

  void stopListening() {
    _nativeSub?.cancel();
    _nativeSub = null;
  }

  RawSmsMessage _mapToRawSms(Map<dynamic, dynamic> map) {
    final millis = (map['date'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return RawSmsMessage(
      platformMessageId: map['id']?.toString(),
      sender: map['address']?.toString() ?? 'SMS',
      body: map['body']?.toString() ?? '',
      receivedAt: DateTime.fromMillisecondsSinceEpoch(millis),
    );
  }

  void dispose() {
    stopListening();
    _incomingController.close();
  }
}
