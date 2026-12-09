// Hosted media: dish photos (`<base>/dishes/<id>.webp`) and exercise demos (`<base>/exercises/<id>.gif`).
// Files may be missing (404); every widget here shows a friendly placeholder instead.
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../theme/app_theme.dart';

const _mediaDefine = String.fromEnvironment('MEDIA_BASE_URL');
const _supabaseDefine = String.fromEnvironment('SUPABASE_URL');
const _fallbackBase = 'https://erp.orderjarz.com/kitchen/media';

String _trimSlash(String s) => s.endsWith('/') ? s.substring(0, s.length - 1) : s;

/// `--dart-define MEDIA_BASE_URL`, else `<SUPABASE_URL>/media`, else the hosted default.
String get mediaBaseUrl {
  if (_mediaDefine.trim().isNotEmpty) return _trimSlash(_mediaDefine.trim());
  if (_supabaseDefine.trim().isNotEmpty) return '${_trimSlash(_supabaseDefine.trim())}/media';
  return _fallbackBase;
}

String dishPhotoUrl(String dishId) => '$mediaBaseUrl/dishes/${Uri.encodeComponent(dishId)}.webp';
String exerciseDemoUrl(String exerciseId) => '$mediaBaseUrl/exercises/${Uri.encodeComponent(exerciseId)}.gif';

/// Tests never touch the network: images show their placeholder.
@visibleForTesting
bool? mediaNetworkOverride;

bool get mediaNetworkEnabled {
  final o = mediaNetworkOverride;
  if (o != null) return o;
  if (kIsWeb) return true;
  try {
    return !Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return true;
  }
}

IconData proteinIcon(String? protein) => switch (protein) {
      'fish' || 'seafood' || 'shrimp' || 'shellfish' => Icons.set_meal,
      'chicken' || 'poultry' => Icons.local_dining,
      'beef' || 'lamb' || 'red_meat' || 'meat' => Icons.outdoor_grill,
      _ => Icons.restaurant,
    };

/// A network image that shows [placeholder] while loading, on any error (404) and in tests.
class RemoteImage extends StatelessWidget {
  const RemoteImage({super.key, required this.url, required this.placeholder, this.fit = BoxFit.cover});
  final String url;
  final Widget placeholder;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (!mediaNetworkEnabled) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.icon, {this.iconSize});
  final IconData icon;
  final double? iconSize;
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.saffron.withValues(alpha: 0.22),
        child: Center(child: Icon(icon, size: iconSize ?? 32, color: AppColors.ember.withValues(alpha: 0.7))),
      );
}

/// Dish photo with rounded corners. Give either a fixed [size] (square thumbnail) or an [aspectRatio]
/// (fills the available width, e.g. a 16:9 header).
class DishPhoto extends StatelessWidget {
  const DishPhoto({super.key, required this.dishId, this.proteinType, this.size, this.aspectRatio = 16 / 9, this.radius = 12});
  final String dishId;
  final String? proteinType;
  final double? size;
  final double aspectRatio;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ph = _Placeholder(proteinIcon(proteinType), iconSize: size == null ? 48 : size! * 0.45);
    final img = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: RemoteImage(url: dishPhotoUrl(dishId), placeholder: ph),
    );
    if (size != null) return SizedBox(width: size, height: size, child: img);
    return AspectRatio(aspectRatio: aspectRatio, child: img);
  }
}

/// Animated exercise demo (GIF) with a placeholder when none is hosted.
class ExerciseDemo extends StatelessWidget {
  const ExerciseDemo({super.key, required this.exerciseId, this.height = 200});
  final String exerciseId;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: RemoteImage(
          url: exerciseDemoUrl(exerciseId),
          fit: BoxFit.contain,
          placeholder: _Placeholder(Icons.fitness_center, iconSize: 56),
        ),
      ),
    );
  }
}


/// Photo credits (`dishes/credits.json`: dishId -> caption). Fetched once per run; any failure gives {}.
final dishCreditsProvider = FutureProvider<Map<String, String>>((ref) async {
  if (!mediaNetworkEnabled) return const <String, String>{};
  try {
    final res = await http.get(Uri.parse('$mediaBaseUrl/dishes/credits.json')).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return const <String, String>{};
    final d = jsonDecode(utf8.decode(res.bodyBytes));
    if (d is! Map) return const <String, String>{};
    return {for (final e in d.entries) e.key.toString(): e.value.toString()};
  } catch (_) {
    return const <String, String>{};
  }
});
