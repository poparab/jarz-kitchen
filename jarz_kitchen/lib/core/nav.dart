import 'package:flutter/material.dart';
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

/// Back arrow of a detail page (R5-U10): pops when something is under it, else goes to [fallback], so a page opened by
/// its address (a refresh, a copied link) still leads back to its parent.
Widget deepLinkBack(BuildContext context, String fallback) => BackButton(onPressed: () => popOrGo(context, fallback));
