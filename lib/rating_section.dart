import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

class RatingSection extends StatelessWidget {
  final int recipeId;
  const RatingSection({super.key, required this.recipeId});

  CollectionReference<Map<String, dynamic>> get _ratings => FirebaseFirestore
      .instance
      .collection('recipe_data')
      .doc('$recipeId')
      .collection('ratings');

  // One rating per user, stored under their user ID. Rating again replaces it.
  Future<void> _rate(double stars) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    debugPrint('RATE tapped: $stars (uid: $uid, recipe: $recipeId)');
    if (uid == null) return;
    try {
      await _ratings.doc(uid).set({'stars': stars});
      debugPrint('RATE saved');
    } catch (e) {
      debugPrint('RATE failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _ratings.snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        double total = 0;
        double mine = 0;
        for (final d in docs) {
          final s = (d.data()['stars'] as num?)?.toDouble() ?? 0;
          total += s;
          if (d.id == uid) mine = s;
        }
        final count = docs.length;
        final average = count == 0 ? 0.0 : total / count;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rate this recipe',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            KeyedSubtree(
              key: ValueKey(mine),
              child: RatingBar.builder(
                initialRating: mine,
                minRating: 1,
                allowHalfRating: true,
                itemCount: 5,
                itemBuilder: (context, _) =>
                    const Icon(Icons.star, color: Colors.amber),
                onRatingUpdate: _rate,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              count == 0
                  ? 'No ratings yet'
                  : 'Average ${average.toStringAsFixed(1)} / 5 from $count '
                        'rating${count == 1 ? '' : 's'}',
            ),
            if (mine > 0) Text('Your rating: $mine / 5'),
          ],
        );
      },
    );
  }
}
