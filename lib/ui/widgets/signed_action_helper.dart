import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../domain/ptw_engine.dart';
import '../../state/ptw_controller.dart';
import 'signature_dialog.dart';

/// Ensures a signer name is set (prompting on mobile if empty), then prompts
/// for hand signature + 4-digit PIN when [action] is in `PtwEngine.signActs`.
Future<HandSignResult?> ensureSignedForAction({
  required BuildContext context,
  required WidgetRef ref,
  required String action,
}) async {
  final ctrl = ref.read(ptwControllerProvider.notifier);
  var state = ref.read(ptwControllerProvider);

  if (state.currentUserName.isEmpty) {
    final enteredName = await _askNameDialog(context, state.role.label);
    if (enteredName == null || enteredName.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter your name first')),
        );
      }
      return null;
    }
    await ctrl.setCurrentUserName(enteredName.trim());
    state = ref.read(ptwControllerProvider);
  }

  if (!PtwEngine.requiresSignature(action)) {
    return const HandSignResult(imageBase64: '', isHandDrawn: false, pin: '');
  }

  if (!context.mounted) return null;
  final name = state.currentUserName;
  final existing = state.signatures[name];
  final fresh = PtwEngine.requiresFreshSignature(action);

  final result = await showAlstomSignatureDialog(
    context: context,
    signerName: name,
    roleCode: state.role.code,
    existingProfile: existing,
    forceFresh: fresh,
    onPersistProfile: (img, pin, {overwritePinIfExists = false}) =>
        ctrl.saveSignatureProfile(
      name: name,
      imageBase64: img,
      pin: pin,
      overwritePinIfExists: overwritePinIfExists,
    ),
  );

  if (result == null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Not signed – nothing was saved')),
    );
  }
  return result;
}

Future<String?> _askNameDialog(BuildContext context, String roleLabel) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Enter your name'),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Name for $roleLabel',
          hintText: 'e.g. A. Samir',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
}
