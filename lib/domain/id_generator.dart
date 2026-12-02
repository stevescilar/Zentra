class IdGenerator {
  IdGenerator._();

  static int _counter = 0;

  static String next([String prefix = 'id']) {
    _counter = (_counter + 1) % 1000000;
    final micros = DateTime.now().microsecondsSinceEpoch;
    return '${prefix}_${micros}_$_counter';
  }
}
