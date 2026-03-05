import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'notification_service.dart';

class BillingPage extends StatefulWidget {
  const BillingPage({super.key});

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  // Speed up scanning - only look for product barcodes
  final MobileScannerController controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );

  bool isScanning = true;
  bool isFlashOn = false;
  List<Map<String, dynamic>> cart = [];
  double totalAmount = 0.0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _calculateTotal() {
    double tempTotal = 0.0;
    for (var item in cart) {
      tempTotal += (item['price'] * item['qty']);
    }
    setState(() {
      totalAmount = tempTotal;
    });
  }

  Future<void> _fetchProduct(String barcode) async {
    setState(() => isScanning = false);

    try {
      // 1. Clean the incoming barcode
      String cleanBarcode = barcode.trim().replaceAll(RegExp(r'\s+'), '');

      if (cleanBarcode.isEmpty) {
        setState(() => isScanning = true);
        return;
      }

      // 2. Fetch directly using the Document ID
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('products')
          .doc(cleanBarcode)
          .get();

      // Fallback: Check 'barcode' field for old entries
      if (!doc.exists) {
        var query = await FirebaseFirestore.instance
            .collection('products')
            .where('barcode', isEqualTo: cleanBarcode)
            .get();

        if (query.docs.isNotEmpty) {
          doc = query.docs.first;
        }
      }

      if (doc.exists && mounted) {
        var data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        _addToCart(data);
      } else {
        if (mounted) {
          // Show the exact barcode that failed
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text("Not Found: '$cleanBarcode' ❌"),
              backgroundColor: Colors.red));
        }
      }
    } catch (e) {
      debugPrint("Fetch Error: $e");
    } finally {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => isScanning = true);
    }
  }

  void _addToCart(Map<String, dynamic> product) {
    setState(() {
      int index = cart.indexWhere((item) => item['id'] == product['id']);

      if (index != -1) {
        cart[index]['qty'] += 1;
      } else {
        cart.add({
          'id': product['id'],
          'productName': product['productName'],
          'price': product['price'],
          'qty': 1,
        });
      }
      _calculateTotal();
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${product['productName']} Added!"),
        backgroundColor: Colors.green,
        duration: const Duration(milliseconds: 500),
      ),
    );
  }

  void _showManualEntryDialog() {
    TextEditingController manualController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Enter Barcode Manually"),
        content: TextField(
          controller: manualController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: "Scan failed? Type here"),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (manualController.text.isNotEmpty) {
                Navigator.pop(context);
                _fetchProduct(manualController.text.trim());
              }
            },
            child: const Text("Add"),
          )
        ],
      ),
    );
  }

  Future<void> _processCheckout() async {
    if (cart.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();

      for (var item in cart) {
        DocumentReference ref =
            FirebaseFirestore.instance.collection('products').doc(item['id']);
        batch.update(ref, {'quantity': FieldValue.increment(-item['qty'])});
      }

      await batch.commit();

      await NotificationService().showNotification(
        title: "Bill Successful! ✅",
        body: "Total: ₹$totalAmount | Items: ${cart.length}",
      );

      if (mounted) {
        Navigator.pop(context);
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Bill Printed! 🖨️"),
            content:
                Text("Total Paid: ₹$totalAmount\nStock updated in Inventory."),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() {
                    cart.clear();
                    totalAmount = 0;
                  });
                },
                child: const Text("Next Customer"),
              )
            ],
          ),
        );
      }
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Billing Counter 🧾"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.keyboard),
            tooltip: "Manual Entry",
            onPressed: _showManualEntryDialog,
          ),
          IconButton(
            icon: Icon(
              isFlashOn ? Icons.flash_on : Icons.flash_off,
              color: Colors.white,
            ),
            onPressed: () {
              controller.toggleTorch();
              setState(() {
                isFlashOn = !isFlashOn;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 250,
            child: Stack(
              children: [
                MobileScanner(
                  controller: controller,
                  onDetect: (capture) {
                    if (!isScanning) return;
                    final List<Barcode> barcodes = capture.barcodes;
                    for (final barcode in barcodes) {
                      if (barcode.rawValue != null) {
                        _fetchProduct(barcode.rawValue!.trim());
                        break;
                      }
                    }
                  },
                ),
                Center(
                  child: Container(
                    width: 200,
                    height: 120,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.redAccent, width: 2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      isScanning ? "Scanning..." : "Processing...",
                      style: const TextStyle(
                          color: Colors.white, backgroundColor: Colors.black54),
                    ),
                  ),
                )
              ],
            ),
          ),
          Expanded(
            child: cart.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_cart_outlined,
                            size: 60, color: Colors.grey),
                        Text("Cart is Empty",
                            style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: cart.length,
                    itemBuilder: (context, index) {
                      final item = cart[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        child: ListTile(
                          title: Text(item['productName'],
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text("₹${item['price']} x ${item['qty']}"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline,
                                    color: Colors.red),
                                onPressed: () {
                                  setState(() {
                                    if (item['qty'] > 1) {
                                      item['qty']--;
                                    } else {
                                      cart.removeAt(index);
                                    }
                                    _calculateTotal();
                                  });
                                },
                              ),
                              Text("${item['qty']}",
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline,
                                    color: Colors.green),
                                onPressed: () {
                                  setState(() {
                                    item['qty']++;
                                    _calculateTotal();
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, -5))
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Total Amount",
                        style: TextStyle(color: Colors.grey)),
                    Text("₹${totalAmount.toStringAsFixed(2)}",
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal)),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: cart.isEmpty ? null : _processCheckout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 25, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.print, color: Colors.white),
                  label: const Text("PRINT BILL",
                      style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
