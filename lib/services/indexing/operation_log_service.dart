import 'dart:math';

import '../../persistence/fenn_db/fenn_database.dart';

class OperationLogService {
  OperationLogService({FennDatabaseManager? manager})
    : _manager = manager ?? FennDatabaseManager.instance;

  final FennDatabaseManager _manager;
  final Random _random = Random();

  Future<void> log({
    required String folderPath,
    required String actor,
    required String action,
    required String targetPath,
    String? fromPath,
    String? toPath,
    required bool success,
    String? errorCode,
    String? detail,
  }) async {
    final db = await _manager.open(folderPath);
    await db.insertOp(
      opId: _newOpId(),
      tsMs: DateTime.now().millisecondsSinceEpoch,
      actor: actor,
      action: action,
      targetPath: targetPath,
      fromPath: fromPath,
      toPath: toPath,
      status: success ? 'success' : 'error',
      errorCode: errorCode,
      detail: detail,
    );
  }

  String _newOpId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final random = _random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
    return '${now}_$random';
  }
}
