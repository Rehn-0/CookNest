import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LikeButtons extends StatelessWidget {
  final int recipeId;
  const LikeButtons({super.key, required this.recipeId});

  CollectionReference<Map<String, dynamic>> get _votes => FirebaseFirestore
      .instance
      .collection('recipe_data')
      .doc('$recipeId')
      .collection('votes');

  // One vote per user: tapping the same button again removes the vote,
  // tapping the other button switches it.
  Future<void> _vote(String type, String? current) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final ref = _votes.doc(uid);
    if (current == type) {
      await ref.delete();
    } else {
      await ref.set({'type': type});
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _votes.snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final likes = docs.where((d) => d.data()['type'] == 'like').length;
        final dislikes =
            docs.where((d) => d.data()['type'] == 'dislike').length;
        String? mine;
        for (final d in docs) {
          if (d.id == uid) mine = d.data()['type'] as String?;
        }

        return Row(
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _vote('like', mine),
              icon: Icon(mine == 'like'
                  ? Icons.thumb_up
                  : Icons.thumb_up_outlined),
              label: Text('$likes'),
            ),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              onPressed: () => _vote('dislike', mine),
              icon: Icon(mine == 'dislike'
                  ? Icons.thumb_down
                  : Icons.thumb_down_outlined),
              label: Text('$dislikes'),
            ),
          ],
        );
      },
    );
  }
}