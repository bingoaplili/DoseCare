import 'package:flutter/material.dart';
import 'empty_state_card.dart';

/// Centred spinner shown while a screen loads its data.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(top: 56),
        child: Center(child: CircularProgressIndicator()),
      );
}

/// Friendly error card with a retry button.
class ErrorBlock extends StatelessWidget {
  final String message;
  final String title;
  final VoidCallback onRetry;

  const ErrorBlock({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = "We couldn't load this",
  });

  @override
  Widget build(BuildContext context) => EmptyStateCard(
        icon: Icons.cloud_off_rounded,
        title: title,
        message: message,
        actionLabel: 'Try again',
        actionIcon: Icons.refresh_rounded,
        onAction: onRetry,
      );
}
