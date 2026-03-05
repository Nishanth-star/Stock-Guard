import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; // 👈 IMPORT ADDED
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart';

import 'notification_service.dart';

class AddProductPage extends StatefulWidget {
  const AddProductPage({super.key});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  // Controllers
  final TextEditingController _barcodeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _expiryController = TextEditingController();

  bool isLoading = false;
  final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  @override
  void dispose() {
    textRecognizer.close();
    super.dispose();
  }

  // 🔍 LOOKUP PRODUCT IN DATABASE (User Specific Fix 🔒)
  Future<void> _checkProductInDB(String barcode) async {
    setState(() => isLoading = true);

    // 1. Current User-a edu
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => isLoading = false);
      return;
    }

    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('products')
          .doc(barcode)
          .get();

      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

        // 👇 CHECK: Indha product UNNUDHU thaana?
        if (data['userId'] == user.uid) {
          setState(() {
            _nameController.text = data['name'] ?? '';
            _priceController.text = (data['price'] ?? 0).toString();
            _qtyController.text = (data['qty'] ?? 1).toString();
            _expiryController.text = data['expiryDate'] ?? '';
          });

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Product found! Details autofilled. ✅"),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          // Product irukku, aana adhu vera yarodathu. So New Entry ah create pannalam.
          // (Note: In future, duplicate barcode logic venumna inga handle pannanum)
          debugPrint("Product exists but belongs to another user.");
        }
      }
    } catch (e) {
      debugPrint("Error checking DB: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  // 🔥 1. BARCODE SCANNER
  void _scanBarcode() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        content: SizedBox(
          height: 300,
          width: 300,
          child: MobileScanner(
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  setState(() {
                    _barcodeController.text = barcode.rawValue!;
                  });
                  Navigator.pop(ctx);
                  _checkProductInDB(barcode.rawValue!);
                  break;
                }
              }
            },
          ),
        ),
      ),
    );
  }

  // 📅 2. CALENDAR PICKER
  Future<void> _selectDateFromCalendar() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (pickedDate != null) {
      setState(() {
        _expiryController.text = DateFormat('dd/MM/yyyy').format(pickedDate);
      });
    }
  }

  // 📸 3. OCR SCANNER
  Future<void> _scanExpiryDate() async {
    final ImagePicker picker = ImagePicker();
    final XFile? photo = await picker.pickImage(source: ImageSource.camera);

    if (!mounted) return;

    if (photo != null) {
      setState(() => isLoading = true);
      try {
        final inputImage = InputImage.fromFile(File(photo.path));
        final RecognizedText recognizedText =
            await textRecognizer.processImage(inputImage);

        if (!mounted) return;

        String foundDate = "";
        for (TextBlock block in recognizedText.blocks) {
          for (TextLine line in block.lines) {
            String text = line.text;
            if (RegExp(r'\d{1,2}[/-]\d{1,2}[/-]\d{2,4}').hasMatch(text)) {
              foundDate = text;
              foundDate = foundDate.replaceAll(RegExp(r'[a-zA-Z:]'), '').trim();
              break;
            }
          }
        }

        if (foundDate.isNotEmpty) {
          setState(() {
            _expiryController.text = foundDate;
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text("Date scan aagala. Calendar use pannunga.")),
          );
        }
      } catch (e) {
        debugPrint("Error: $e");
      } finally {
        if (mounted) setState(() => isLoading = false);
      }
    }
  }

  // 💾 4. SAVE TO DATABASE (With User ID 🔒)
  Future<void> _saveProduct() async {
    if (_barcodeController.text.isEmpty) {
      _showErrorDialog("Barcode scan pannunga mapla!");
      return;
    }
    if (_nameController.text.isEmpty) {
      _showErrorDialog("Product Name fill pannunga!");
      return;
    }
    if (_priceController.text.isEmpty) {
      _showErrorDialog("Price podama epdi vikka mudiyum?");
      return;
    }

    // 👇 GET CURRENT USER
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showErrorDialog("Login pannama save panna mudiyadhu!");
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('products')
          .doc(_barcodeController.text)
          .set({
        'barcode': _barcodeController.text.trim(),
        'name': _nameController.text.trim(),
        'price': double.tryParse(_priceController.text) ?? 0.0,
        'qty': int.tryParse(_qtyController.text) ?? 1,
        'expiryDate': _expiryController.text.trim(),
        'addedAt': Timestamp.now(),

        // 👇 INDHA LINE MUKKIYAM (Owner Seal)
        'userId': user.uid,
      });

      // Notification Call
      await NotificationService().showNotification(
        title: "New Stock Added! 📦",
        body: "${_nameController.text} has been added to inventory.",
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Product Saved Successfully! ✅"),
        backgroundColor: Colors.green,
      ));

      _clearFields();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // 🗑️ 5. DELETE PRODUCT (With Notification 🔥)
  Future<void> _deleteProduct() async {
    if (_barcodeController.text.isEmpty) {
      _showErrorDialog("Delete panna Barcode irukanum!");
      return;
    }

    // Confirmation Dialog
    bool confirm = await showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text("Delete Product? 🗑️"),
                  content: Text(
                      "Are you sure you want to delete '${_nameController.text}'?"),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text("Cancel")),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text("Delete",
                            style: TextStyle(color: Colors.red))),
                  ],
                )) ??
        false;

    if (!confirm) return;

    setState(() => isLoading = true);

    try {
      // Delete from Firebase
      await FirebaseFirestore.instance
          .collection('products')
          .doc(_barcodeController.text)
          .delete();

      // 🔥 Trigger Delete Notification
      await NotificationService().showNotification(
        title: "Product Deleted 🗑️",
        body: "${_nameController.text} removed from inventory.",
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Product Deleted Successfully!"),
        backgroundColor: Colors.red,
      ));

      _clearFields();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _clearFields() {
    _barcodeController.clear();
    _nameController.clear();
    _priceController.clear();
    _qtyController.clear();
    _expiryController.clear();
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Wait Mapla! ✋", style: TextStyle(color: Colors.red)),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("OK")),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;

    return Scaffold(
      appBar: AppBar(title: const Text("Manage Inventory")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // BARCODE FIELD
            TextField(
              controller: _barcodeController,
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                labelText: "Barcode ID",
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner, color: Colors.orange),
                  onPressed: _scanBarcode,
                ),
              ),
            ),
            const SizedBox(height: 15),

            // NAME FIELD
            TextField(
              controller: _nameController,
              style: TextStyle(color: textColor),
              decoration: const InputDecoration(
                  labelText: "Product Name",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.shopping_bag_outlined)),
            ),
            const SizedBox(height: 15),

            // PRICE & QTY ROW
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: textColor),
                    decoration: const InputDecoration(
                        labelText: "Price (₹)",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.currency_rupee)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _qtyController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: textColor),
                    decoration: const InputDecoration(
                        labelText: "Qty",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.numbers)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),

            // EXPIRY DATE FIELD
            TextField(
              controller: _expiryController,
              readOnly: true,
              onTap: _selectDateFromCalendar,
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                labelText: "Expiry Date",
                hintText: "Select Date or Scan",
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.calendar_today),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.camera_alt, color: Colors.blue),
                  onPressed: _scanExpiryDate,
                ),
              ),
            ),
            const SizedBox(height: 30),

            // SAVE BUTTON
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isLoading ? null : _saveProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("SAVE / UPDATE",
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),

            const SizedBox(height: 15),

            // 👇 DELETE BUTTON (New Addition)
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isLoading ? null : _deleteProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade400,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text("DELETE PRODUCT",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
