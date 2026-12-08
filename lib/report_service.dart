import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'recipe.dart';

class ReportService {
  // The built-in PDF fonts only support basic characters, so anything else becomes "?"
  static String _clean(String s) => s.replaceAll(RegExp(r'[^\x00-\x7F]'), '?');

  static Future<void> exportRecipeReport(Recipe recipe) async {
    final base = FirebaseFirestore.instance
        .collection('recipe_data')
        .doc('${recipe.id}');

    final ratingsSnap = await base.collection('ratings').get();
    final votesSnap = await base.collection('votes').get();
    final commentsSnap = await base
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .get();

    // The signed-in user's planned cooking date for this recipe
    String planned = 'Not planned yet';
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final plan = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('meal_plan')
          .doc('${recipe.id}')
          .get();
      final ts = plan.data()?['date'];
      if (ts is Timestamp) planned = DateFormat.yMMMMd().format(ts.toDate());
    }

    // Rating statistics: counts per star (half stars are rounded)
    final counts = List<int>.filled(5, 0);
    double total = 0;
    for (final d in ratingsSnap.docs) {
      final s = (d.data()['stars'] as num?)?.toDouble() ?? 0;
      if (s <= 0) continue;
      total += s;
      counts[s.round().clamp(1, 5).toInt() - 1]++;
    }
    final ratingCount = ratingsSnap.docs.length;
    final average = ratingCount == 0 ? 0.0 : total / ratingCount;
    final maxCount = counts.fold<int>(0, (a, b) => b > a ? b : a);

    final likes = votesSnap.docs
        .where((d) => d.data()['type'] == 'like')
        .length;
    final dislikes = votesSnap.docs
        .where((d) => d.data()['type'] == 'dislike')
        .length;

    final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);

    pw.Widget table(List<List<String>> rows) {
      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey400),
        columnWidths: {
          0: const pw.FlexColumnWidth(1),
          1: const pw.FlexColumnWidth(2),
        },
        children: [
          for (final r in rows)
            pw.TableRow(
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text(r[0], style: bold),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text(_clean(r[1])),
                ),
              ],
            ),
        ],
      );
    }

    pw.Widget tile(String label, String value) {
      return pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.orange50,
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    }

    pw.Widget ratingChart() {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          for (var star = 5; star >= 1; star--)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Row(
                children: [
                  pw.SizedBox(width: 48, child: pw.Text('$star star')),
                  pw.Container(
                    width: maxCount == 0
                        ? 0
                        : 220 * counts[star - 1] / maxCount,
                    height: 12,
                    color: PdfColors.amber,
                  ),
                  pw.SizedBox(width: 8),
                  pw.Text('${counts[star - 1]}'),
                ],
              ),
            ),
        ],
      );
    }

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          pw.Container(
            color: PdfColors.deepOrange,
            padding: const pw.EdgeInsets.all(16),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'CookNest Recipe Report',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  _clean(recipe.title),
                  style: const pw.TextStyle(
                    fontSize: 16,
                    color: PdfColors.white,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Generated on ${DateFormat.yMMMMd().add_jm().format(DateTime.now())}',
            style: const pw.TextStyle(color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              tile(
                'Average rating',
                ratingCount == 0 ? '-' : '${average.toStringAsFixed(1)} / 5',
              ),
              tile('Likes', '$likes'),
              tile('Dislikes', '$dislikes'),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text('Recipe details', style: bold),
          pw.SizedBox(height: 6),
          table([
            ['Category', recipe.category],
            ['Difficulty', recipe.difficulty],
            ['Cooking time', '${recipe.cookTime} minutes'],
            ['Planned cooking date', planned],
          ]),
          pw.SizedBox(height: 20),
          pw.Text('Rating distribution ($ratingCount rating(s))', style: bold),
          pw.SizedBox(height: 6),
          if (ratingCount == 0) pw.Text('No ratings yet.') else ratingChart(),
          pw.SizedBox(height: 20),
          pw.Text('Comments (${commentsSnap.docs.length})', style: bold),
          pw.SizedBox(height: 6),
          if (commentsSnap.docs.isEmpty) pw.Text('No comments yet.'),
          for (final c in commentsSnap.docs)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Text(
                '${_clean((c.data()['username'] ?? 'anonymous').toString())}: '
                '${_clean((c.data()['text'] ?? '').toString())}',
              ),
            ),
        ],
      ),
    );

    // Opens the system print preview, where the report can be saved as a PDF.
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: 'cooknest_recipe_${recipe.id}.pdf',
    );
  }
}
