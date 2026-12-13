// Slice 3 of 3 of the week-invariant audit (see week_invariants_lib.dart): weeks with index % 3 == 2.
@Timeout(Duration(minutes: 40))
library;

import 'package:flutter_test/flutter_test.dart' show Timeout;

import 'week_invariants_lib.dart';

void main() => runWeekInvariants(part: 2, parts: 3, minWeeks: 100);
