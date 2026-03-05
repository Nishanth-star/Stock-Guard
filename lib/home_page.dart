import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'billing_page.dart';
import 'inventory_page.dart';
import 'expiry_page.dart';
import 'sales_page.dart';
import 'notification_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  User? get user => FirebaseAuth.instance.currentUser;
  bool isDarkModeManual = false;

  @override
  void initState() {
    super.initState();
    NotificationService().scheduleDailyNotification();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkExpiryOnStartup();
    });
  }

  Future<String> _fetchProductNameOnline(String barcode) async {
    final url = Uri.parse(
        "https://world.openfoodfacts.org/api/v2/product/$barcode.json");
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 1 && data['product'] != null) {
          String? name = data['product']['product_name'];
          return name ?? "Unknown Product";
        }
      }
    } catch (e) {
      debugPrint("API Error: $e");
    }
    return "Not Found (Enter Manually)";
  }

  void _showProfileDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 25, horizontal: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.teal.shade100,
                          backgroundImage: user?.photoURL != null
                              ? NetworkImage(user!.photoURL!)
                              : null,
                          child: user?.photoURL == null
                              ? const Icon(Icons.person,
                                  size: 50, color: Colors.teal)
                              : null,
                        ),
                        const CircleAvatar(
                          radius: 15,
                          backgroundColor: Colors.green,
                          child:
                              Icon(Icons.check, size: 15, color: Colors.white),
                        )
                      ],
                    ),
                    const SizedBox(height: 15),
                    Text(user?.email ?? "Guest User",
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const Text("Store Manager",
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                    const Divider(height: 40),
                    ListTile(
                      leading: Icon(
                          isDarkModeManual ? Icons.dark_mode : Icons.light_mode,
                          color: Colors.teal),
                      title: const Text("Display Mode"),
                      trailing: Switch(
                        activeColor: Colors.teal,
                        value: isDarkModeManual,
                        onChanged: (value) {
                          setDialogState(() => isDarkModeManual = value);
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await FirebaseAuth.instance.signOut();
                          if (mounted) Navigator.pop(context);
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text("Logout Account"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddProductDialog(BuildContext context) {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController barcodeController = TextEditingController();
    final TextEditingController priceController = TextEditingController();
    final TextEditingController qtyController = TextEditingController();
    final TextEditingController expiryController = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.add_business_rounded,
                        color: Colors.teal, size: 28),
                    SizedBox(width: 10),
                    Text('Add New Product',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.teal)),
                  ],
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildStylishTextField(
                          controller: nameController,
                          label: "Product Name",
                          icon: Icons.shopping_bag_outlined,
                          validatorMsg: "Required"),
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          Expanded(
                              child: _buildStylishTextField(
                                  controller: barcodeController,
                                  label: "Barcode",
                                  icon: Icons.qr_code,
                                  validatorMsg: "Required")),
                          const SizedBox(width: 8),
                          IconButton(
                            style: IconButton.styleFrom(
                                backgroundColor: Colors.teal.shade50),
                            icon: const Icon(Icons.center_focus_weak,
                                color: Colors.teal),
                            onPressed: () async {
                              final result = await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          const SimpleScannerPage()));
                              if (result != null && result is String) {
                                barcodeController.text = result;
                                nameController.text = "Searching database...";
                                String fetchedName =
                                    await _fetchProductNameOnline(result);
                                setState(() {
                                  nameController.text = fetchedName;
                                });
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          Expanded(
                              child: _buildStylishTextField(
                                  controller: priceController,
                                  label: "Price",
                                  icon: Icons.currency_rupee,
                                  isNumber: true,
                                  validatorMsg: "!")),
                          const SizedBox(width: 10),
                          Expanded(
                              child: _buildStylishTextField(
                                  controller: qtyController,
                                  label: "Qty",
                                  icon: Icons.layers_outlined,
                                  isNumber: true,
                                  validatorMsg: "!")),
                        ],
                      ),
                      const SizedBox(height: 15),
                      TextFormField(
                        controller: expiryController,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: "Expiry Date",
                          prefixIcon: const Icon(Icons.calendar_month,
                              color: Colors.teal),
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none),
                        ),
                        onTap: () async {
                          DateTime? pickedDate = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate: DateTime(2100),
                          );
                          if (pickedDate != null) {
                            expiryController.text =
                                DateFormat('dd/MM/yyyy').format(pickedDate);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white),
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      _saveProductToFirebase(
                          name: nameController.text,
                          barcode: barcodeController.text,
                          price: priceController.text,
                          qty: qtyController.text,
                          expiry: expiryController.text);
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark =
        isDarkModeManual || Theme.of(context).brightness == Brightness.dark;
    Color buttonColor = isDark ? const Color(0xFF2C2C2C) : Colors.grey.shade100;
    Color textColor = isDark ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      body: Column(
        children: [
          Container(
            padding:
                const EdgeInsets.only(top: 50, left: 20, right: 20, bottom: 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [Color(0xFF00695C), Color(0xFF4DB6AC)]),
              borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(children: [
                      Icon(Icons.security, color: Colors.white, size: 28),
                      SizedBox(width: 12),
                      Text("StockGuard",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.white)),
                    ]),
                    InkWell(
                      onTap: () => _showProfileDialog(context),
                      borderRadius: BorderRadius.circular(30),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: Colors.white24,
                          backgroundImage: user?.photoURL != null
                              ? NetworkImage(user!.photoURL!)
                              : null,
                          child: user?.photoURL == null
                              ? const Icon(Icons.person, color: Colors.white)
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 25),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    const Icon(Icons.waving_hand, color: Colors.orange),
                    const SizedBox(width: 15),
                    Text("Welcome, ${user?.email?.split('@')[0] ?? 'Manager'}",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87)),
                  ]),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                children: [
                  _buildMenuCard(
                      "Billing",
                      Icons.qr_code_scanner,
                      Colors.orange,
                      buttonColor,
                      textColor,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const BillingPage()))),
                  _buildMenuCard(
                      "Sales",
                      Icons.bar_chart_rounded,
                      Colors.purple,
                      buttonColor,
                      textColor,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SalesPage()))),
                  _buildMenuCard(
                      "Add Product",
                      Icons.add_circle_outline,
                      Colors.blue,
                      buttonColor,
                      textColor,
                      () => _showAddProductDialog(context)),
                  _buildMenuCard(
                      "Inventory",
                      Icons.inventory_2_outlined,
                      Colors.teal,
                      buttonColor,
                      textColor,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const InventoryPage()))),
                  _buildMenuCard(
                      "Expiry",
                      Icons.warning_amber_rounded,
                      Colors.red,
                      buttonColor,
                      textColor,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ExpiryPage()))),
                  _buildMenuCard(
                      "Clearance",
                      Icons.discount,
                      Colors.green,
                      buttonColor,
                      textColor,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const RecipesPage()))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard(String title, IconData icon, Color iconColor,
      Color btnColor, Color txtColor, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: btnColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 5))
          ],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 32, color: iconColor),
          const SizedBox(height: 15),
          Text(title,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.bold, color: txtColor)),
        ]),
      ),
    );
  }

  Widget _buildStylishTextField(
      {required TextEditingController controller,
      required String label,
      required IconData icon,
      required String validatorMsg,
      bool isNumber = false}) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.teal),
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
      ),
      validator: (value) =>
          (value == null || value.isEmpty) ? validatorMsg : null,
    );
  }

  // 👇 The crucial fix for accurate saves
  Future<void> _saveProductToFirebase(
      {required String name,
      required String barcode,
      required String price,
      required String qty,
      required String expiry}) async {
    try {
      String cleanBarcode = barcode.trim().replaceAll(RegExp(r'\s+'), '');
      String cleanName = name.trim();

      if (cleanBarcode.isEmpty || cleanName.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Barcode and Name cannot be empty!")));
        return;
      }

      // Saving document using Barcode as ID
      await FirebaseFirestore.instance
          .collection('products')
          .doc(cleanBarcode)
          .set({
        'productName': cleanName,
        'barcode': cleanBarcode,
        'price': double.tryParse(price) ?? 0.0,
        'quantity': int.tryParse(qty) ?? 0,
        'addedAt': Timestamp.now(),
        'expiryDate': expiry,
      });
      NotificationService().showNotification(
          title: "Stock Added! 📦", body: "$cleanName added.");
    } catch (e) {
      debugPrint("Save Error: ${e.toString()}");
    }
  }

  Future<void> _checkExpiryOnStartup() async {
    final prefs = await SharedPreferences.getInstance();
    final String todayDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('products').get();
      final today = DateTime.now();
      List<String> expiringItems = [];

      for (var doc in snapshot.docs) {
        var data = doc.data();
        String expiryStr = data['expiryDate'] ?? '';

        try {
          DateTime expDate = DateFormat('dd/MM/yyyy').parse(expiryStr);
          int daysLeft = expDate.difference(today).inDays;

          if (daysLeft >= 0 && daysLeft <= 7) {
            expiringItems.add("${data['productName']} ($daysLeft days left)");
          }
        } catch (e) {}
      }

      if (expiringItems.isNotEmpty && mounted) {
        showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15)),
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.red),
                  SizedBox(width: 8),
                  Text("Expiring Soon!",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: expiringItems.length,
                  itemBuilder: (context, index) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.circle,
                          size: 12, color: Colors.orange),
                      title: Text(expiringItems[index],
                          style: const TextStyle(fontSize: 14)),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child:
                      const Text("Later", style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ExpiryPage()));
                  },
                  child: const Text("Check Items"),
                ),
              ],
            );
          },
        );
        prefs.setString('last_warning_date', todayDate);
      }
    } catch (e) {
      debugPrint("Error fetching expiry data: $e");
    }
  }
}

// --- SCANNER PAGE ---
class SimpleScannerPage extends StatefulWidget {
  const SimpleScannerPage({super.key});
  @override
  State<SimpleScannerPage> createState() => _SimpleScannerPageState();
}

class _SimpleScannerPageState extends State<SimpleScannerPage> {
  final MobileScannerController controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool isScanned = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Scan Barcode"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, state, child) {
              final bool isTorchOn = state.torchState == TorchState.on;
              return IconButton(
                icon: Icon(
                  isTorchOn ? Icons.flash_on : Icons.flash_off,
                  color: isTorchOn ? Colors.yellow : Colors.white,
                ),
                onPressed: () => controller.toggleTorch(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch, color: Colors.white),
            onPressed: () => controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: (capture) {
              if (!isScanned) {
                final List<Barcode> barcodes = capture.barcodes;
                if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                  isScanned = true;
                  Navigator.pop(context, barcodes.first.rawValue!.trim());
                }
              }
            },
          ),
          Center(
            child: Container(
              width: 250,
              height: 120,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.teal, width: 4),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- SMART CLEARANCE / OFFERS PAGE ---
class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  DateTime? _parseDate(String dateStr) {
    try {
      return DateFormat('dd/MM/yyyy').parse(dateStr);
    } catch (e) {
      return null;
    }
  }

  Map<String, dynamic> _calculateSmartOffer(
      double originalPrice, DateTime expiryDate) {
    final now = DateTime.now();
    final difference = expiryDate.difference(now).inDays;

    double discountPercent = 0;
    String status = "Fresh";
    Color color = Colors.green;

    if (difference <= 7) {
      discountPercent = 50;
      status = "Critical Sale! (Expiring < 7 Days)";
      color = Colors.red;
    } else if (difference <= 15) {
      discountPercent = 30;
      status = "Urgent Sale (Expiring < 15 Days)";
      color = Colors.orange;
    } else if (difference <= 30) {
      discountPercent = 15;
      status = "Clearance (Expiring < 30 Days)";
      color = Colors.amber;
    }

    double newPrice = originalPrice - (originalPrice * discountPercent / 100);

    return {
      "newPrice": newPrice,
      "percent": discountPercent.toInt(),
      "status": status,
      "color": color,
      "daysLeft": difference
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Smart Clearance Offers 🏷️"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('products').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allProducts = snapshot.data!.docs;
          final today = DateTime.now();
          final warningDate = today.add(const Duration(days: 30));

          List<Map<String, dynamic>> offerItems = [];

          for (var doc in allProducts) {
            var data = doc.data() as Map<String, dynamic>;
            DateTime? expDate = _parseDate(data['expiryDate'] ?? '');

            if (expDate != null &&
                expDate.isBefore(warningDate) &&
                expDate.isAfter(today)) {
              data['id'] = doc.id;
              data['expiryObj'] = expDate;
              offerItems.add(data);
            }
          }

          if (offerItems.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.thumb_up_alt_outlined,
                      size: 80, color: Colors.indigo.shade200),
                  const SizedBox(height: 20),
                  const Text("No Expiring Stock!",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Text("Everything is fresh. Great job!",
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: offerItems.length,
            itemBuilder: (context, index) {
              final item = offerItems[index];
              final double price = (item['price'] as num).toDouble();
              final DateTime expDate = item['expiryObj'];

              final offerDetails = _calculateSmartOffer(price, expDate);

              return Card(
                elevation: 4,
                margin: const EdgeInsets.only(bottom: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                child: Container(
                  decoration: BoxDecoration(
                      border: Border(
                          left: BorderSide(
                              color: offerDetails['color'], width: 6)),
                      borderRadius: BorderRadius.circular(15)),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(item['productName'],
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 18)),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border:
                                      Border.all(color: Colors.red.shade200)),
                              child: Text(
                                  "${offerDetails['daysLeft']} Days Left",
                                  style: const TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(offerDetails['status'],
                            style: TextStyle(
                                color: offerDetails['color'],
                                fontSize: 12,
                                fontStyle: FontStyle.italic)),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Original Price",
                                    style: TextStyle(
                                        color: Colors.grey, fontSize: 12)),
                                Text("₹${item['price']}",
                                    style: const TextStyle(
                                        decoration: TextDecoration.lineThrough,
                                        color: Colors.grey,
                                        fontSize: 16)),
                              ],
                            ),
                            const Icon(Icons.arrow_right_alt,
                                color: Colors.grey),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Offer Price",
                                    style: TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12)),
                                Text(
                                    "₹${offerDetails['newPrice'].toStringAsFixed(0)}",
                                    style: const TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 22)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: offerDetails['color'],
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text("${offerDetails['percent']}% OFF",
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold)),
                            )
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                content: Text(
                                    "Offer Applied! Sell '${item['productName']}' for ₹${offerDetails['newPrice'].toStringAsFixed(0)}"),
                                backgroundColor: Colors.green,
                              ));
                            },
                            icon: const Icon(Icons.sell),
                            label: const Text("Apply Offer & Sell"),
                          ),
                        )
                      ],
                    ),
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
