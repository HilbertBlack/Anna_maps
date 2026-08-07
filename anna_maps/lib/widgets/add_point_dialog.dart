import 'package:flutter/material.dart';
import '../models/user_point.dart';
import '../helpers/db_helper.dart';

Future<void> showAddPointDialog(BuildContext context, double lat, double lng, Function onSaved) async {
  final nameController = TextEditingController();
  final categoryController = TextEditingController();

  return showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text("Add Custom Location"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameController,
            decoration: const InputDecoration(labelText: "Location Name"),
          ),
          TextField(
            controller: categoryController,
            decoration: const InputDecoration(labelText: "Category (e.g., Food, Study)"),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: () async {
            if (nameController.text.isNotEmpty) {
              final newPoint = UserPoint(
                name: nameController.text,
                category: categoryController.text.isEmpty ? "General" : categoryController.text,
                latitude: lat,
                longitude: lng,
              );
              await DatabaseHelper.instance.insertPoint(newPoint);
              onSaved();
              Navigator.pop(context);
            }
          },
          child: const Text("Add"),
        ),
      ],
    ),
  );
}