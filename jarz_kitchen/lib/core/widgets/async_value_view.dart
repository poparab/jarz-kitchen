import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Renders loading / error / data for a Riverpod [AsyncValue].
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({super.key, required this.value, required this.data, this.loading, this.onRetry});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget? loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // Keep showing previous data while refreshing.
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 40, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: AppSpace.s),
              Text(context.tr('Something went wrong', 'حصلت مشكلة'), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpace.xs),
              Text('${value.error}',
                  style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center, maxLines: 4),
              if (onRetry != null) ...[
                const SizedBox(height: AppSpace.m),
                OutlinedButton(onPressed: onRetry, child: Text(context.tr('Try again', 'حاول تاني'))),
              ],
            ],
          ),
        ),
      );
    }
    return loading ?? const Center(child: CircularProgressIndicator());
  }
}
