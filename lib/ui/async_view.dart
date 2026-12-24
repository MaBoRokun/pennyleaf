import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'widgets.dart';

/// Loading, error and data states of a provider, the same on every screen.
/// Old data stays visible while new data loads.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({required this.value, required this.builder, super.key});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncValue(hasValue: true, :final value) => builder(value as T),
    AsyncError() => EmptyState(
      icon: Icons.error_outline,
      title: context.l10n.loadFailedTitle,
      message: context.l10n.loadFailedText,
    ),
    _ => Center(
      child: CircularProgressIndicator(semanticsLabel: context.l10n.loading),
    ),
  };
}
