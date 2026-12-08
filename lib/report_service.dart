import 'package:cloud_firestore/cloud_firestore.dart';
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

    double total = 0;
    for (final d in ratingsSnap.docs) {
      total += (d.data()['stars'] as num?)?.toDouble() ?? 0;
    }
    final ratingCount = ratingsSnap.docs.length;
    final average = ratingCount == 0 ? 0.0 : total / ratingCount;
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

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'CookNest Recipe Report',
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.deepOrange,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Generated on ${DateFormat.yMMMMd().add_jm().format(DateTime.now())}',
            style: const pw.TextStyle(color: PdfColors.grey700),
          ),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text(
            _clean(recipe.title),
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          pw.Text('Recipe details', style: bold),
          pw.SizedBox(height: 6),
          table([
            ['Category', recipe.category],
            ['Difficulty', recipe.difficulty],
            ['Cooking time', '${recipe.cookTime} minutes'],
          ]),
          pw.SizedBox(height: 16),
          pw.Text('Community feedback', style: bold),
          pw.SizedBox(height: 6),
          table([
            [
              'Average rating',
              ratingCount == 0
                  ? 'No ratings yet'
                  : '${average.toStringAsFixed(1)} / 5 from $ratingCount rating(s)',
            ],
            ['Likes', '$likes'],
            ['Dislikes', '$dislikes'],
            ['Comments', '${commentsSnap.docs.length}'],
          ]),
          pw.SizedBox(height: 16),
          pw.Text('Comments', style: bold),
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
