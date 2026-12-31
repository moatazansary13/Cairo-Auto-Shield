import 'package:material_ui/material_ui.dart';

Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String action,
  required String label,
}) {
  final formKey = GlobalKey<FormState>();
  var reason = '';
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          maxLines: 3,
          onChanged: (value) => reason = value,
          decoration: InputDecoration(labelText: label),
          validator: (value) => (value?.trim().length ?? 0) < 3
              ? 'Enter at least 3 characters.'
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.pop(dialogContext, reason.trim());
            }
          },
          child: Text(action),
        ),
      ],
    ),
  );
}
