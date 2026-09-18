import 'package:flutter/material.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/product_primitives.dart';

void showCommunityAuthRequiredSnackbar(BuildContext context) {
  _showMessageSnackbar(
    context,
    context.l10n.tr('community_auth_required'),
  );
}

void showCommunityActionFailedSnackbar(BuildContext context, Object error) {
  final publicError = _publicErrorLabel(error);
  _showMessageSnackbar(
    context,
    context.l10n.tr('community_action_failed', {'error': publicError}),
  );
  assert(() {
    debugPrint('Community action failed: $error');
    return true;
  }());
}

void showCommunityMessageSnackbar(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  _showMessageSnackbar(context, message, action: action);
}

Future<T?> runCommunityAction<T>({
  required BuildContext context,
  required Future<T> Function() action,
  void Function(Object error)? onError,
}) async {
  try {
    return await action();
  } catch (error) {
    if (!context.mounted) {
      return null;
    }
    if (onError != null) {
      onError(error);
    } else {
      showCommunityActionFailedSnackbar(context, error);
    }
    return null;
  }
}

void _showMessageSnackbar(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  showAppMessageSnackBar(context, message, action: action);
}

String _publicErrorLabel(Object error) {
  final typeName = error.runtimeType.toString();
  if (typeName.isEmpty) {
    return 'unknown_error';
  }
  return typeName;
}
