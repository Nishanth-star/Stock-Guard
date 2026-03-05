import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class SalesPage extends StatefulWidget {
  const SalesPage({super.key});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sales Report 📈"),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('sales')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          var sales = snapshot.data!.docs;

          if (sales.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 👇 Fixed: Changed invalid icon to a valid one
                  Icon(Icons.receipt_long, size: 80, color: Colors.grey),
                  SizedBox(height: 10),
                  Text("No Sales Yet!", style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: sales.length,
            padding: const EdgeInsets.all(10),
            itemBuilder: (context, index) {
              var sale = sales[index].data() as Map<String, dynamic>;
              Timestamp t = sale['timestamp'];
              DateTime date = t.toDate();
              String formattedDate =
                  DateFormat('dd MMM yyyy, hh:mm a').format(date);

              return Card(
                elevation: 3,
                margin: const EdgeInsets.symmetric(vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.purple.shade50,
                    child: const Icon(Icons.attach_money, color: Colors.purple),
                  ),
                  title: Text(
                    "Total: ₹${sale['totalAmount']}",
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Text(formattedDate),
                  trailing: const Icon(Icons.arrow_forward_ios,
                      size: 16, color: Colors.grey),
                  onTap: () {
                    _showBillDetails(context, sale);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  // Chinna Bill Popup
  void _showBillDetails(BuildContext context, Map<String, dynamic> sale) {
    List<dynamic> items = sale['items'] ?? [];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Bill Details",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (ctx, i) {
                    return ListTile(
                      title: Text(items[i]['name']),
                      trailing:
                          Text("x${items[i]['qty']}  = ₹${items[i]['total']}"),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
