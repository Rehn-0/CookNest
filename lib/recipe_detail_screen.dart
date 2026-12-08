import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'rating_section.dart';
import 'rating_section.dart';
import 'report_service.dart';
import 'comments_section.dart';
import 'like_buttons.dart';

import 'recipe.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;
  const RecipeDetailScreen({super.key, required this.recipe});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  // Replace with the ID of any cooking video: the part after "v=" in a YouTube link
  static const videoId = 'aqz-KE-bpKQ';
  static const storeLocation = LatLng(22.3569, 91.7832);

  DateTime? _cookDate;
  DocumentReference<Map<String, dynamic>>? get _planDoc {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('meal_plan')
        .doc('${widget.recipe.id}');
  }

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  Future<void> _loadPlan() async {
    try {
      final snap = await _planDoc?.get();
      final ts = snap?.data()?['date'];
      if (ts is Timestamp && mounted) {
        setState(() => _cookDate = ts.toDate());
      }
    } catch (_) {}
  }

  void _openVideo() {
    final controller = YoutubePlayerController.fromVideoId(
      videoId: videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(showFullscreenButton: true),
    );
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            YoutubePlayer(controller: controller, aspectRatio: 16 / 9),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    ).then((_) => controller.close());
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final saved = _cookDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: (saved != null && !saved.isBefore(today)) ? saved : today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() => _cookDate = picked);
    try {
      await _planDoc?.set({
        'recipeId': widget.recipe.id,
        'title': widget.recipe.title,
        'date': Timestamp.fromDate(picked),
        'savedAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Planned for ${DateFormat.yMMMMd().format(picked)}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save date: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recipe;
    return Scaffold(
      appBar: AppBar(
        title: Text(r.title),
        actions: [
          IconButton(
            tooltip: 'Export PDF report',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () async {
              try {
                await ReportService.exportRecipeReport(r);
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not create report: $e')),
                );
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            r.title,
            style: Theme.of(context).textTheme.headlineMedium,
          ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.3, end: 0),
          const SizedBox(height: 4),
          Text('${r.category} • ${r.difficulty} • ${r.cookTime} min')
              .animate()
              .fadeIn(delay: 200.ms, duration: 600.ms),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: _openVideo,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  alignment: Alignment.center,
                  children: [
                    Image.network(
                      'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
                      fit: BoxFit.cover,
                    ),
                    const Center(
                      child: Icon(
                        Icons.play_circle_fill,
                        size: 64,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ).animate().fadeIn(delay: 300.ms, duration: 600.ms),
          const SizedBox(height: 16),
          LikeButtons(recipeId: r.id),
          const SizedBox(height: 24),
          RatingSection(recipeId: r.id),
          const SizedBox(height: 24),
          const Text(
            'Plan to cook on',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today),
            label: Text(
              _cookDate == null
                  ? 'Pick a date'
                  : DateFormat.yMMMMd().format(_cookDate!),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Buy ingredients nearby',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: FlutterMap(
                options: const MapOptions(
                  initialCenter: storeLocation,
                  initialZoom: 14,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.cooknest.cooknest',
                  ),
                  const MarkerLayer(
                    markers: [
                      Marker(
                        point: storeLocation,
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.location_on,
                          color: Colors.red,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          CommentsSection(recipeId: r.id),
        ],
      ),
    );
  }
}
