import 'package:flutter/material.dart';

class ContactPickerDialog extends StatefulWidget {
  final List contacts;

  const ContactPickerDialog({
    super.key,
    required this.contacts,
  });

  @override
  State<ContactPickerDialog> createState() =>
      _ContactPickerDialogState();
}

class _ContactPickerDialogState
    extends State<ContactPickerDialog> {

  int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        "Choose Emergency Contact",
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: widget.contacts.length,
          itemBuilder: (context, index) {

            final contact =
                widget.contacts[index];

            return RadioListTile(
              value: index,
              groupValue: selectedIndex,
              title: Text(contact['name']),
              subtitle: Text(contact['phone']),
              onChanged: (value) {
                setState(() {
                  selectedIndex = value;
                });
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: selectedIndex == null
              ? null
              : () {
                  Navigator.pop(
                    context,
                    widget.contacts[selectedIndex!],
                  );
                },
          child: const Text("Send"),
        ),
      ],
    );
  }
}