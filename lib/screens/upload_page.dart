import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// 🔹 Disease info database
final Map<String, Map<String, String>> diseaseInfo = {
  "Early Blight": {
    "symptoms": "Dark spots with concentric rings on leaves, yellowing around spots, reduced yield.",
    "treatment": "Apply fungicides like Chlorothalonil or Copper-based sprays. Remove infected leaves.",
    "precaution": "Avoid overhead watering, rotate crops, and maintain proper spacing."
  },
  "Late Blight": {
    "symptoms": "Large dark blotches on leaves, white fungal growth under leaves, brown lesions on stems.",
    "treatment": "Spray with Mancozeb or Metalaxyl-based fungicides. Remove infected plants immediately.",
    "precaution": "Plant resistant varieties, avoid wet conditions, ensure good air circulation."
  },
  "Healthy": {
    "symptoms": "Leaves are green with no visible spots or damage.",
    "treatment": "No treatment needed.",
    "precaution": "Continue proper watering, fertilization, and pest control."
  }
};

class UploadPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback toggleDarkMode;

  const UploadPage({
    super.key,
    required this.isDarkMode,
    required this.toggleDarkMode,
  });

  @override
  State<UploadPage> createState() => _UploadPageState();
}

class _UploadPageState extends State<UploadPage> {
  File? _image;
  bool _loading = false;
  String _prediction = "";
  String _confidence = "";
  String _symptoms = "";
  String _treatment = "";
  String _precaution = "";

  final picker = ImagePicker();

  // Colors based on theme
  Color get _primaryColor => widget.isDarkMode ? Colors.lightGreen : Color(0xFF2E7D32);
  Color get _backgroundColor => widget.isDarkMode ? Color(0xFF121212) : Color(0xFFF8FDF8);
  Color get _cardColor => widget.isDarkMode ? Color(0xFF1E1E1E) : Colors.white;
  Color get _textColor => widget.isDarkMode ? Colors.white : Colors.black87;

  Future<void> _pickImage() async {
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        _resetResults();
      });
    }
  }

  Future<void> _takePhoto() async {
    final pickedFile = await picker.pickImage(source: ImageSource.camera);
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        _resetResults();
      });
    }
  }

  void _resetResults() {
    setState(() {
      _prediction = "";
      _confidence = "";
      _symptoms = "";
      _treatment = "";
      _precaution = "";
    });
  }

  Future<void> _savePredictionToFirestore(
      String base64Image,
      String diseaseName,
      String symptoms,
      String treatment,
      String precaution,
      String confidence,
      ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final imageDataUrl = "data:image/jpeg;base64,$base64Image";

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('history')
        .add({
      'imageBase64': base64Image,
      'imageUrl': imageDataUrl,
      'diseaseName': diseaseName,
      'symptoms': symptoms,
      'treatment': treatment,
      'precaution': precaution,
      'confidence': confidence,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _uploadAndPredict() async {
    if (_image == null) {
      _showSnackBar("Please select an image first.", Colors.orange);
      return;
    }

    setState(() => _loading = true);

    try {
      var uri = Uri.parse("https://potato-classifier-n5mt.onrender.com/predict/image");

      var request = http.MultipartRequest('POST', uri)
        ..files.add(await http.MultipartFile.fromPath(
          'file',
          _image!.path,
          contentType: MediaType('image', 'jpeg'),
        ));

      var response = await request.send();

      if (response.statusCode == 200) {
        final respStr = await response.stream.bytesToString();
        final jsonResp = json.decode(respStr);

        String predictedClass = jsonResp['prediction'] ?? "Unknown";
        double confVal = (jsonResp['confidence'] ?? 0.0).toDouble();
        String confidence = (confVal * 100).toStringAsFixed(2);

        var details = diseaseInfo[predictedClass] ??
            {
              "symptoms": "No data available",
              "treatment": "No data available",
              "precaution": "No data available"
            };

        String base64Image = base64Encode(_image!.readAsBytesSync());

        await _savePredictionToFirestore(
          base64Image,
          predictedClass,
          details["symptoms"]!,
          details["treatment"]!,
          details["precaution"]!,
          "$confidence%",
        );

        setState(() {
          _prediction = predictedClass;
          _confidence = "$confidence%";
          _symptoms = details["symptoms"]!;
          _treatment = details["treatment"]!;
          _precaution = details["precaution"]!;
        });

        _showSnackBar("Analysis completed successfully!", Colors.green);
      } else {
        _showSnackBar("Prediction failed (${response.statusCode})", Colors.red);
      }
    } catch (e) {
      _showSnackBar("Error: $e", Colors.red);
    }

    setState(() => _loading = false);
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _infoCard(String title, String content, IconData icon, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _textColor.withOpacity(0.7),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  content,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: _textColor,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _getStatusIcon() {
    if (_prediction.isEmpty) return SizedBox();

    Color statusColor;
    IconData statusIcon;

    if (_prediction == "Healthy") {
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else {
      statusColor = Colors.orange;
      statusIcon = Icons.warning;
    }

    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(statusIcon, color: statusColor, size: 32),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(
          "Potato Disease Detector",
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: _textColor,
          ),
        ),
        backgroundColor: _cardColor,
        elevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        actions: [
          IconButton(
            icon: Icon(widget.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                color: _textColor),
            onPressed: widget.toggleDarkMode,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Section
            Text(
              "Plant Health Analysis",
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: _textColor,
                height: 1.2,
              ),
            ),
            SizedBox(height: 8),
            Text(
              "Upload a photo of potato leaves to detect diseases and get treatment recommendations",
              style: TextStyle(
                fontSize: 16,
                color: _textColor.withOpacity(0.7),
                height: 1.4,
              ),
            ),
            SizedBox(height: 30),

            // Image Preview Section
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    height: 200,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _backgroundColor,
                      border: Border.all(
                        color: _textColor.withOpacity(0.1),
                        width: 1,
                      ),
                    ),
                    child: _image != null
                        ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(_image!, fit: BoxFit.cover),
                    )
                        : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.photo_library_outlined,
                            size: 50, color: _textColor.withOpacity(0.3)),
                        SizedBox(height: 12),
                        Text(
                          "No image selected",
                          style: TextStyle(
                            color: _textColor.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickImage,
                          icon: Icon(Icons.photo_library,
                              color: _primaryColor),
                          label: Text(
                            "Gallery",
                            style: TextStyle(color: _primaryColor),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            side: BorderSide(color: _primaryColor),
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _takePhoto,
                          icon: Icon(Icons.camera_alt,
                              color: _primaryColor),
                          label: Text(
                            "Camera",
                            style: TextStyle(color: _primaryColor),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            side: BorderSide(color: _primaryColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 24),

            // Analysis Button
            Container(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _loading ? null : _uploadAndPredict,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: EdgeInsets.symmetric(vertical: 12),
                ),
                child: _loading
                    ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
                    : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.analytics_outlined, size: 20),
                    SizedBox(width: 8),
                    Text(
                      "ANALYZE PLANT HEALTH",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 30),

            // Results Section
            if (_prediction.isNotEmpty) ...[
              Text(
                "Analysis Results",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: _textColor,
                ),
              ),
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _getStatusIcon(),
                        SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _prediction,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: _textColor,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                "Confidence: $_confidence",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: _textColor.withOpacity(0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    _infoCard("Symptoms", _symptoms, Icons.medical_services, Colors.red),
                    _infoCard("Treatment", _treatment, Icons.medication, Colors.green),
                    _infoCard("Precaution", _precaution, Icons.shield, Colors.blue),
                  ],
                ),
              ),
            ] else if (_loading) ...[
              Container(
                padding: EdgeInsets.all(40),
                child: Column(
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
                      ),
                    ),
                    SizedBox(height: 20),
                    Text(
                      "Analyzing your plant...",
                      style: TextStyle(
                        fontSize: 16,
                        color: _textColor.withOpacity(0.7),
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      "This may take a few seconds",
                      style: TextStyle(
                        fontSize: 14,
                        color: _textColor.withOpacity(0.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}