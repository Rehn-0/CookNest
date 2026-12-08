import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AiSuggestScreen extends StatefulWidget {
  const AiSuggestScreen({super.key});

  @override
  State<AiSuggestScreen> createState() => _AiSuggestScreenState();
}

class _AiSuggestScreenState extends State<AiSuggestScreen> {
  // 10.0.2.2 is how the Android emulator reaches your Mac's localhost
  static const baseUrl = 'http://10.0.2.2:3000';

  final _ingredients = TextEditingController();
  bool _loading = false;
  String? _suggestion;
  String? _error;

  @override
  void dispose() {
    _ingredients.dispose();
    super.dispose();
  }

  Future<void> _suggest() async {
    final text = _ingredients.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Type a few ingredients first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _suggestion = null;
    });

    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/suggest'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'ingredients': text}),
          )
          .timeout(const Duration(seconds: 40));
      final body = jsonDecode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200) {
        setState(() => _suggestion = body['suggestion'] as String?);
      } else {
        setState(
          () => _error = (body['error'] ?? 'Something went wrong').toString(),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = 'Could not reach the server. Is the backend running?',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI recipe suggestions')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Tell me what is in your kitchen and I will suggest a recipe.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ingredients,
            decoration: const InputDecoration(
              labelText: 'Ingredients (for example: eggs, rice, onion)',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _suggest(),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _suggest,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_loading ? 'Thinking...' : 'Suggest a recipe'),
          ),
          const SizedBox(height: 20),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          if (_suggestion != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  _suggestion!.replaceAll('**', '').replaceAll('* ', '• '),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
