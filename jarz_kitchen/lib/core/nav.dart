import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Leaves the page: pops when something is under it, else goes to [fallback]. A page reached by its address
/// (a refresh or a link, since the address follows pushed pages on the web) has an empty stack; `pop()` there throws.
void popOrGo(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}
