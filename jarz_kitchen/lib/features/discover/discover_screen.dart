import '../../core/nav.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/db/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/sync/backend.dart';
import '../../core/theme/app_theme.dart';
import '../library/library_widgets.dart';
import 'discover_i18n.dart';
import 'discover_repository.dart';
import 'import_draft.dart';
import 'import_review_screen.dart';

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: deepLinkBack(context, '/kitchen'),
          title: Text(context.tr('Discover', 'اكتشف')),
          bottom: TabBar(tabs: [Tab(text: context.tr('Import', 'استيراد')), Tab(text: context.tr('Want to try', 'عايزين نجرب')), Tab(text: context.tr('Scout', 'استكشاف'))]),
        ),
        body: const TabBarView(children: [_ImportTab(), _QueueTab(), _ScoutTab()]),
      ),
    );
  }
}

class _ConnectHint extends ConsumerWidget {
  const _ConnectHint(this.text);
  final String text;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_off_outlined),
          title: Text(text),
          trailing: TextButton(onPressed: () => context.push('/settings'), child: Text(context.tr('Settings', 'الإعدادات'))),
        ),
      );
}

// ------------------------------------------------------------------ import

class _ImportTab extends ConsumerStatefulWidget {
  const _ImportTab();
  @override
  ConsumerState<_ImportTab> createState() => _ImportTabState();
}

class _ImportTabState extends ConsumerState<_ImportTab> {
  final _input = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _readText() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final isUrl = RegExp(r'^https?://\S+$').hasMatch(text);
    await _run(isUrl ? 'url' : 'text', text);
    _input.clear();
  }

  Future<void> _run(String kind, String input, {String? photo}) async {
    setState(() => _busy = true);
    final repo = ref.read(discoverRepositoryProvider);
    final id = await repo.createJob(kind, input);
    final err = await repo.process(id, photoBase64: photo);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      _snack(localizedMessage(context, err));
    } else {
      await _open(id);
    }
  }

  Future<void> _photo() async {
    if (ref.read(backendStatusProvider) != BackendStatus.ready) {
      _snack(context.tr('Connect backend in Settings to read photos.', 'اربط السيرفر من الإعدادات علشان يقرا الصور.'));
      return;
    }
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 75);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    await _run('photo', picked.name, photo: base64Encode(bytes));
  }

  Future<void> _open(String jobId) async {
    final repo = ref.read(discoverRepositoryProvider);
    final job = await (repo.db.select(repo.db.importJobs)..where((j) => j.id.equals(jobId))).getSingle();
    final draft = await repo.draftForJob(job);
    if (draft == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImportReviewScreen(draft: draft, jobId: jobId)));
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(backendStatusProvider) == BackendStatus.ready;
    final jobs = ref.watch(importJobsProvider).value ?? const <ImportJob>[];
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      TextField(
        controller: _input,
        minLines: 2,
        maxLines: 8,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: context.tr('Paste a recipe link, or the recipe text', 'الصق لينك وصفة، أو نص الوصفة'),
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _busy ? null : _readText,
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined),
              label: Text(context.tr('Read recipe', 'اقرا الوصفة')),
            ),
          ),
        ),
        if (!kIsWeb) ...[
          const SizedBox(width: 12),
          SizedBox(height: 56, child: OutlinedButton.icon(onPressed: _busy ? null : _photo, icon: const Icon(Icons.photo_camera_outlined), label: Text(context.tr('Photo', 'صورة')))),
        ],
      ]),
      const SizedBox(height: 8),
      if (!ready) _ConnectHint(context.tr('Links with recipe data work offline. Free text and photos need the backend.', 'اللينكات اللي فيها بيانات وصفة بتشتغل من غير نت. النص الحر والصور محتاجين السيرفر.')),
      const SizedBox(height: 8),
      if (jobs.isNotEmpty) Text(context.tr('Recent imports', 'آخر الاستيرادات'), style: Theme.of(context).textTheme.titleMedium),
      for (final j in jobs)
        Card(
          child: ListTile(
            leading: Icon(switch (j.status) { 'ready' => Icons.check_circle_outline, 'failed' => Icons.error_outline, _ => Icons.hourglass_empty }),
            title: Text(j.input, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(j.error != null ? localizedMessage(context, j.error!) : importStatus(context, j.status)),
            onTap: j.status == 'ready' ? () => _open(j.id) : null,
            trailing: IconButton(
              tooltip: context.tr('Dismiss', 'إخفاء'),
              icon: const Icon(Icons.close),
              onPressed: () => ref.read(discoverRepositoryProvider).discardJob(j.id),
            ),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ queue

class _QueueTab extends ConsumerWidget {
  const _QueueTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dishes = ref.watch(wantToTryProvider).value ?? const <Dish>[];
    final repo = ref.read(discoverRepositoryProvider);
    if (dishes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.bookmark_border, size: 48),
            const SizedBox(height: 12),
            Text(context.tr('Nothing waiting to be tried. Import a recipe or scout new dishes.', 'مفيش حاجة مستنية التجربة. استورد وصفة أو استكشف أطباق جديدة.'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => DefaultTabController.of(context).animateTo(0), child: Text(context.tr('Import a recipe', 'استورد وصفة'))),
          ]),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      for (final d in dishes)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.isArabic && (d.nameAr?.isNotEmpty ?? false) ? d.nameAr! : d.name, style: Theme.of(context).textTheme.titleMedium),
              Text([if (d.tradition != null) d.tradition!, if (d.proteinType != null) tlabel(context, d.proteinType!), if (d.activeMin != null) context.tr('${d.activeMin} min active', '${d.activeMin} دقيقة شغل فعلي')].join(' · ')),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: FilledButton(onPressed: () => context.go('/plan'), child: Text(context.tr('Plan it', 'خططه')))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => repo.setDishStatus(d.id, 'drop'), child: Text(context.tr('Not for us', 'مش لينا')))),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ scout

class _ScoutTab extends ConsumerStatefulWidget {
  const _ScoutTab();
  @override
  ConsumerState<_ScoutTab> createState() => _ScoutTabState();
}

class _ScoutTabState extends ConsumerState<_ScoutTab> {
  bool _busy = false;
  String? _error;
  List<ImportDraft> _found = [];

  Future<void> _find() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(discoverRepositoryProvider).scout(count: 5);
      if (mounted) setState(() => _found = r);
    } catch (e) {
      if (mounted) setState(() => _error = localizedMessage(context, e is StateError ? e.message : e.toString()));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(backendStatusProvider) == BackendStatus.ready;
    return ListView(padding: const EdgeInsets.all(AppSpace.m), children: [
      if (!ready) _ConnectHint(context.tr('Connect backend in Settings to scout new dishes. Meanwhile, your Want to try list has the seeded ideas.', 'اربط السيرفر من الإعدادات علشان تستكشف أطباق جديدة. في الوقت ده، قايمة عايزين نجرب فيها أفكار جاهزة.')),
      SizedBox(
        height: 56,
        child: FilledButton.icon(onPressed: (!ready || _busy) ? null : _find, icon: const Icon(Icons.explore_outlined), label: Text(_busy ? context.tr('Looking...', 'بندوّر...') : context.tr('Find new dishes', 'دوّر على أطباق جديدة'))),
      ),
      if (_error != null) Padding(padding: const EdgeInsetsDirectional.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 8),
      for (final d in _found)
        Card(
          child: ListTile(
            title: Text(d.name),
            subtitle: Text([if (d.tradition != null) d.tradition!, if (d.proteinType != null) tlabel(context, d.proteinType!), if (d.summary != null) d.summary!].join(' · '), maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ImportReviewScreen(draft: d, source: 'scout')));
              if (saved == true && mounted) setState(() => _found.remove(d));
            },
          ),
        ),
    ]);
  }
}
