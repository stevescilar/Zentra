import 'package:flutter/material.dart';

import 'app/zentra_app.dart';
import 'data/repositories/finance_repository.dart';
import 'data/services/database_service.dart';
import 'data/services/sms_parser_service.dart';
import 'data/services/sms_platform_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = FinanceRepository(
    databaseService: DatabaseService(),
    smsParserService: const SmsParserService(),
    smsPlatformService: SmsPlatformService(),
  );
  await repository.initialize();

  runApp(ZentraApp(repository: repository));
}
