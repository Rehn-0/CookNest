import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CommentsSection extends StatefulWidget {
  final int recipeId;
  const CommentsSection({super.key, required this.recipeId});

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> {
  final _controller = TextEditingController();
  bool _sending = false;

  CollectionReference<Map<String, dynamic>> get _comments => FirebaseFirestore
      .instance
      .collection('recipe_data')
      .doc('${widget.recipeId}')
      .collection('comments');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final user = FirebaseAuth.instance.currentUser;
    if (text.isEmpty || user == null) return;

    setState(() => _sending = true);
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final username = (profile.data()?['username'] as String?) ?? 'anonymous';

      await _comments.add({
        'text': text,
        'username': username,
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _controller.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not post comment: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Comments',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  hintText: 'Write a comment...',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _comments.orderBy('createdAt', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Could not load comments: ${snapshot.error}');
            }
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const Text('No comments yet. Be the first!');
            }
            return Column(
              children: docs.map((d) {
                final data = d.data();
                final ts = data['createdAt'];
                final time = ts is Timestamp
                    ? DateFormat.MMMd().add_jm().format(ts.toDate())
                    : 'sending...';
                return Card(
                  child: ListTile(
                    title: Text(data['username'] ?? 'anonymous'),
                    subtitle: Text(data['text'] ?? ''),
                    trailing: Text(time, style: const TextStyle(fontSize: 12)),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
