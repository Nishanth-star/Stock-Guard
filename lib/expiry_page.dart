import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ExpiryPage extends StatelessWidget {
  const ExpiryPage({super.key});

  // 👇 DATE CHECKING LOGIC (With extra safety)
  bool _isExpiringSoon(dynamic expiryValue) {
    if (expiryValue == null || expiryValue.toString().isEmpty) return false;

    try {
      String expiryString = expiryValue.toString();
      // Date Format Clean Pannanum
      String cleanDate =
          expiryString.replaceAll('.', '/').replaceAll('-', '/').trim();

      DateTime expiryDate;
      try {
        expiryDate = DateFormat('dd/MM/yyyy').parse(cleanDate);
      } catch (e) {
        // Oruvelai vera format-a iruntha
        return false;
      }

      // Time parts zero panna thaan comparison correct-ah irukkum
      final DateTime now = DateTime.now();
      final DateTime today = DateTime(now.year, now.month, now.day);

      final difference = expiryDate.difference(today).inDays;

      // Logic: 5 naalukku kulla expire aana or Already Expire aagiyiruntha TRUE
      return difference <= 5;
    } catch (e) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("⚠️ Critical Alerts"),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('products').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading data 😢"));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final allProducts = snapshot.data?.docs ?? [];

          // 👇 FILTER: Safety check added for each field
          final expiringProducts = allProducts.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            // "expiryDate" field irukkannu check pannrom
            return _isExpiringSoon(data['expiryDate']);
          }).toList();

          if (expiringProducts.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle,
                      color: Colors.green.shade400, size: 80),
                  const SizedBox(height: 20),
                  const Text(
                    "Safe Zone!",
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.green),
                  ),
                  const Text("No products are expiring soon."),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: expiringProducts.length,
            itemBuilder: (context, index) {
              var data = expiringProducts[index].data() as Map<String, dynamic>;

              // Safe access with default values
              String pName =
                  data['productName'] ?? data['name'] ?? "Unknown Item";
              String expDate = data['expiryDate'] ?? "No Date";

              return Card(
                color: Colors.red.shade50,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: Colors.redAccent)),
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_rounded,
                      color: Colors.red, size: 30),
                  title: Text(pName,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.red)),
                  subtitle: Text("Expires on: $expDate"),
                  trailing: ElevatedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Marked for Action!")));
                    },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white),
                    child: const Text("Action"),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
