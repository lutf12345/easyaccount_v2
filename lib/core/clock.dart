import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Current time, injectable so tests can pin "today".
typedef Clock = DateTime Function();

final clockProvider = Provider<Clock>((ref) => DateTime.now);

/// Calendar date with the time stripped (business dates in the ledger).
DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);
