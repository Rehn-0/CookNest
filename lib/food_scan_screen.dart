import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image_picker/image_picker.dart';

class FoodScanScreen extends StatefulWidget {
  const FoodScanScreen({super.key});

  @override
  State<FoodScanScreen> createState() => _FoodScanScreenState();
}

class _FoodScanScreenState extends State<FoodScanScreen> {
  File? _image;
  List<ImageLabel> _labels = [];
  bool _busy = false;
  String? _error;

  Future<void> _pickAndScan() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() {
      _image = File(picked.path);
      _labels = [];
      _busy = true;
      _error = null;
    });

    // The model runs on the phone itself: no internet or server is used here.
    final labeler = ImageLabeler(
      options: ImageLabelerOptions(confidenceThreshold: 0.5),
    );
    try {
      final labels = await labeler.processImage(
        InputImage.fromFilePath(picked.path),
      );
      if (!mounted) return;
      setState(() => _labels = labels);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not analyse the photo: $e');
    } finally {
      await labeler.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a food photo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Pick a photo and the on-device model will tell you what it sees.',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _pickAndScan,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(_busy ? 'Analysing...' : 'Choose a photo'),
          ),
          const SizedBox(height: 16),
          if (_image != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(_image!, height: 220, fit: BoxFit.cover),
            ),
          const SizedBox(height: 16),
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          if (!_busy && _image != null && _labels.isEmpty && _error == null)
            const Text('Nothing recognised with enough confidence.'),
          for (final l in _labels)
            Card(
              child: ListTile(
                title: Text(l.label),
                trailing: Text(
                  '${(l.confidence * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
