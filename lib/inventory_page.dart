import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart'; // Lottie Animation-ku
import 'package:shimmer/shimmer.dart'; // Shimmer effect-ku
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart'; // List animation-ku

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final TextEditingController searchController = TextEditingController();
  String searchQuery = "";

  // --- DELETE FUNCTION ---
  void _deleteProduct(String docId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("Delete Product?",
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        content: const Text("Are you sure you want to remove this item?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('products')
                  .doc(docId)
                  .delete();
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- EDIT PRODUCT DIALOG ---
  void _editProduct(String docId, Map<String, dynamic> data) {
    final nameCtrl = TextEditingController(text: data['productName']);
    final priceCtrl = TextEditingController(text: data['price'].toString());
    final qtyCtrl = TextEditingController(text: data['quantity'].toString());
    final expiryCtrl = TextEditingController(text: data['expiryDate'] ?? "");

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Edit Product ✏️",
            style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildEditField(nameCtrl, "Product Name", Icons.shopping_bag),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                      child: _buildEditField(
                          priceCtrl, "Price", Icons.currency_rupee,
                          isNum: true)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _buildEditField(qtyCtrl, "Qty", Icons.layers,
                          isNum: true)),
                ],
              ),
              const SizedBox(height: 15),
              _buildDateField(context, expiryCtrl),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('products')
                  .doc(docId)
                  .update({
                'productName': nameCtrl.text.trim(),
                'price': double.tryParse(priceCtrl.text) ?? 0.0,
                'quantity': int.tryParse(qtyCtrl.text) ?? 0,
                'expiryDate': expiryCtrl.text,
              });
              if (mounted) Navigator.pop(context);
            },
            child: const Text("Update", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- SHOW PRODUCT DETAILS DIALOG ---
  void _showProductDetails(Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.teal, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  data['productName'] ?? 'Unknown Product',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 20),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(),
                _buildDetailRow(Icons.qr_code, "Barcode",
                    data['barcode']?.toString() ?? "N/A"),
                const SizedBox(height: 10),
                _buildDetailRow(
                    Icons.currency_rupee, "Price", "₹${data['price'] ?? 0}"),
                const SizedBox(height: 10),
                _buildDetailRow(Icons.layers, "Quantity Available",
                    "${data['quantity'] ?? 0} items"),
                const SizedBox(height: 10),
                _buildDetailRow(
                    Icons.calendar_today,
                    "Expiry Date",
                    data['expiryDate']?.toString().isNotEmpty == true
                        ? data['expiryDate']
                        : "N/A"),
                const SizedBox(height: 10),
                _buildDetailRow(Icons.access_time, "Added On",
                    _formatTimestamp(data['addedAt'])),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
              onPressed: () => Navigator.pop(context),
              child: const Text("Close", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  // --- SHIMMER LOADING UI ---
  Widget _buildShimmerLoading() {
    return ListView.builder(
      itemCount: 6,
      padding: const EdgeInsets.all(16),
      itemBuilder: (context, index) => Shimmer.fromColors(
        baseColor: Colors.grey.shade300,
        highlightColor: Colors.grey.shade100,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 80,
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(15)),
        ),
      ),
    );
  }

  // Helper for details row
  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.grey.shade600, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 16)),
            ],
          ),
        ),
      ],
    );
  }

  // Helper to format Firestore timestamp
  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return "Unknown";
    if (timestamp is Timestamp) {
      return DateFormat('dd MMM yyyy, hh:mm a').format(timestamp.toDate());
    }
    return timestamp.toString();
  }

  Widget _buildEditField(
      TextEditingController ctrl, String label, IconData icon,
      {bool isNum = false}) {
    return TextField(
      controller: ctrl,
      keyboardType: isNum ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.teal, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildDateField(BuildContext context, TextEditingController ctrl) {
    return TextFormField(
      controller: ctrl,
      readOnly: true,
      decoration: InputDecoration(
        labelText: "Expiry Date",
        prefixIcon:
            const Icon(Icons.calendar_today, color: Colors.teal, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onTap: () async {
        DateTime? picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) ctrl.text = DateFormat('dd/MM/yyyy').format(picked);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.grey.shade50,
      appBar: AppBar(
        title: const Text("Inventory 📦",
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // --- SEARCH BAR ---
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: TextField(
                controller: searchController,
                onChanged: (val) =>
                    setState(() => searchQuery = val.toLowerCase()),
                decoration: InputDecoration(
                  hintText: "Search products...",
                  prefixIcon: const Icon(Icons.search, color: Colors.teal),
                  suffixIcon: searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            searchController.clear();
                            setState(() => searchQuery = "");
                          })
                      : null,
                  filled: true,
                  fillColor: isDark ? Colors.grey.shade900 : Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
          ),

          // --- PRODUCT LIST ---
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('products')
                  .orderBy('addedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _buildShimmerLoading(); // Shimmer Effect inga varum
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Lottie Animation for empty state
                        Lottie.network(
                          'https://assets9.lottiefiles.com/packages/lf20_ghfp7z1f.json',
                          height: 200,
                        ),
                        const Text("No items found.",
                            style: TextStyle(color: Colors.grey, fontSize: 16)),
                      ],
                    ),
                  );
                }

                var docs = snapshot.data!.docs.where((doc) {
                  var data = doc.data() as Map<String, dynamic>;
                  return data['productName']
                      .toString()
                      .toLowerCase()
                      .contains(searchQuery);
                }).toList();

                // Staggered Animation integration
                return AnimationLimiter(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      var data = docs[index].data() as Map<String, dynamic>;
                      String docId = docs[index].id;
                      int quantity = data['quantity'] ?? 0;
                      bool isLowStock = quantity < 5;

                      return AnimationConfiguration.staggeredList(
                        position: index,
                        duration: const Duration(milliseconds: 500),
                        child: SlideAnimation(
                          verticalOffset: 50.0,
                          child: FadeInAnimation(
                            child: Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15)),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(15),
                                onTap: () => _showProductDetails(data),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: isLowStock
                                        ? Colors.red.shade100
                                        : Colors.teal.shade100,
                                    child: Icon(
                                        isLowStock
                                            ? Icons.warning
                                            : Icons.fastfood,
                                        color: isLowStock
                                            ? Colors.red
                                            : Colors.teal),
                                  ),
                                  title: Text(data['productName'] ?? "Unknown",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  subtitle: Text(
                                      "Price: ₹${data['price']}  •  Qty: $quantity"),
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (val) {
                                      if (val == 'edit')
                                        _editProduct(docId, data);
                                      if (val == 'delete')
                                        _deleteProduct(docId);
                                    },
                                    itemBuilder: (ctx) => [
                                      const PopupMenuItem(
                                          value: 'edit', child: Text("Edit")),
                                      const PopupMenuItem(
                                          value: 'delete',
                                          child: Text("Delete",
                                              style: TextStyle(
                                                  color: Colors.red))),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
