import 'package:flutter/material.dart';
import '../models/user_point.dart';
import '../helpers/db_helper.dart';

void showSavedPointsSheet(BuildContext context, Function onListChanged) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.6,
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Saved Locations", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Expanded(
                  child: FutureBuilder<List<UserPoint>>(
                    future: DatabaseHelper.instance.getAllPoints(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                      final points = snapshot.data!;
                      if (points.isEmpty) return const Center(child: Text("No saved points yet."));

                      return ListView.builder(
                        itemCount: points.length,
                        itemBuilder: (context, index) {
                          final point = points[index];
                          return ListTile(
                            title: Text(point.name),
                            subtitle: Text("${point.category} • (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})"),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                await DatabaseHelper.instance.deletePoint(point.id!);
                                setState(() {});
                                onListChanged();
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}