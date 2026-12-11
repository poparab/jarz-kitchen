// Pure mapping from a notification payload to an app route. Payload formats in use:
//   '/track', '/plan', '/' (already routes) · 'freezer:<bagId>' · 'prep' · 'marinade[:...]' ·
//   'breakfast' (night-before steps).

/// Route to open for a notification [payload], or null when it is not understood.
String? routeForPayload(String? payload) {
  final p = payload?.trim() ?? '';
  if (p.isEmpty) return null;
  if (p.startsWith('/')) return p;
  final head = p.split(':').first.toLowerCase();
  switch (head) {
    case 'freezer':
      return '/freezer';
    case 'prep':
    case 'marinade':
      return '/prep';
    case 'breakfast':
    case 'rate':
      return '/';
  }
  return null;
}
