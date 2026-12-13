import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/db/database.dart';
import '../../core/l10n/fmt.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tap_guard.dart';
import 'freezer_logic.dart';
import 'freezer_repository.dart' show BagArabic, bagArabicProvider, proteinArabic;


/// Printable label: text lines + QR code of the bag id.
class BagLabelCard extends StatelessWidget {
  final FreezerBag bag;

  /// The label is never wider than [maxWidth] and never wider than the space it is given, so it fits a
  /// 360 px phone without overflow (C36). It is not a fixed width.
  final double maxWidth;
  const BagLabelCard({super.key, required this.bag, this.maxWidth = 360});

  @override
  Widget build(BuildContext context) {
    String d(DateTime x, {bool short = false}) => fmtDate(context, short ? 'd MMM' : 'EEE d MMM', x);
    // R8-U6: in the Arabic app the label is Arabic too (name, protein, split, thaw note) when the dish has the text.
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: context.isArabic
          ? Consumer(builder: (c, ref, _) => _card(c, d, ar: ref.watch(bagArabicProvider(bag)).value))
          : _card(context, d),
    );
  }

  Widget _card(BuildContext context, String Function(DateTime, {bool short}) d, {BagArabic? ar}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black87, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              ar?.dishName ?? bag.treatment ?? bag.label,
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 15),
            ),
            if (bag.protein != null) Text((ar != null ? proteinArabic(bag.protein) : null) ?? bag.protein!, style: const TextStyle(color: Colors.black87)),
            if (bag.split != null) Text(ar?.split ?? bag.split!, style: const TextStyle(color: Colors.black87, fontSize: 12)),
            const SizedBox(height: 4),
            if (bag.cookDay != null)
              Text(context.tr('COOK ${d(bag.cookDay!).toUpperCase()}', 'الطهي ${d(bag.cookDay!)}'),
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
            Text(context.tr('Packed ${d(bag.packedOn, short: true)}', 'تم التغليف ${d(bag.packedOn, short: true)}'), style: const TextStyle(color: Colors.black54, fontSize: 12)),
            if (bag.useBy != null)
              Text(context.tr('Use by ${d(bag.useBy!, short: true)}', 'يُستخدم قبل ${d(bag.useBy!, short: true)}'), style: const TextStyle(color: Colors.black54, fontSize: 12)),
            if (bag.atThaw != null && bag.atThaw!.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 4),
                child: Text(context.tr('AT THAW: ${atThawBody(bag.atThaw!)}', 'عند فك التجميد: ${atThawBody(ar?.note ?? bag.atThaw!)}'),
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
          ]),
        ),
        const SizedBox(width: 8),
        QrImageView(
          data: qrPayload(bag.id),
          size: 84,
          padding: EdgeInsets.zero,
          backgroundColor: Colors.white,
        ),
      ]),
    );
  }
}

/// A sheet of labels that can be shared as an image or as text.
class LabelSheetPage extends StatefulWidget {
  final List<FreezerBag> bags;
  const LabelSheetPage({super.key, required this.bags});

  @override
  State<LabelSheetPage> createState() => _LabelSheetPageState();
}

class _LabelSheetPageState extends State<LabelSheetPage> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'image/png', name: 'jarz_labels.png')],
        text: context.tr('Freezer labels', 'ملصقات الفريزر'),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('Could not share the image: $e', 'تعذرت مشاركة الصورة: $e'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareText() async {
    await SharePlus.instance.share(ShareParams(text: labelsAsText(widget.bags, arabic: context.isArabic), subject: context.tr('Freezer labels', 'ملصقات الفريزر')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Labels', 'الملصقات'))),
      body: widget.bags.isEmpty
          ? Center(child: Text(context.tr('No bags to label yet.', 'مفيش أكياس للملصقات لسه.')))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpace.m),
              child: RepaintBoundary(
                key: _key,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [for (final b in widget.bags) BagLabelCard(bag: b)]),
                ),
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _busy || widget.bags.isEmpty ? null : _shareImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(context.tr('Share image', 'مشاركة كصورة')),
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: widget.bags.isEmpty ? null : _shareText,
                icon: const Icon(Icons.notes),
                label: Text(context.tr('Share text', 'مشاركة كنص')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Scans a bag QR code and pops with the bag id. Not available on web.
class ScanBagPage extends StatefulWidget {
  const ScanBagPage({super.key});

  @override
  State<ScanBagPage> createState() => _ScanBagPageState();
}

class _ScanBagPageState extends State<ScanBagPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Scan a bag label', 'مسح ملصق الكيس'))),
      body: kIsWeb
          ? Center(child: Text(context.tr('Scanning is not available in the browser.', 'المسح غير متاح في المتصفح.')))
          : MobileScanner(
              onDetect: (capture) {
                if (_done) return;
                for (final b in capture.barcodes) {
                  final id = parseQrPayload(b.rawValue);
                  if (id != null) {
                    _done = true;
                    popOnce(context, id);
                    return;
                  }
                }
              },
            ),
    );
  }
}
