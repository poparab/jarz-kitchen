{{flutter_js}}
{{flutter_build_config}}

// No `serviceWorkerSettings` on purpose. Flutter's own service worker is deprecated (its flutter_service_worker.js is now
// a stub that unregisters itself and reloads clients). The only service worker of this app is push_sw.js (web push), which is
// registered by the jkPush bridge in index.html at the same scope. If this loader registered flutter_service_worker.js it
// would replace push_sw.js and silently break reminders.
_flutter.loader.load();
