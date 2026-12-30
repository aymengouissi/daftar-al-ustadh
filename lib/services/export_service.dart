import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/formatters.dart';

class ReportTableData {
  final String title;
  final String subtitle;
  final String fileBaseName;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> summaryLines;

  const ReportTableData({
    required this.title,
    required this.subtitle,
    required this.fileBaseName,
    required this.headers,
    required this.rows,
    this.summaryLines = const [],
  });
}

/// Offline export generator for PDF (with Arabic RTL support), CSV (UTF-8 BOM),
/// and Excel-compatible SpreadsheetML (.xls).
class ExportService {
  ExportService._();

  static Future<File> generateCsvFile(ReportTableData data) async {
    final buffer = StringBuffer();
    // UTF-8 BOM so Microsoft Excel / LibreOffice open Arabic text cleanly.
    buffer.write('\uFEFF');
    buffer.writeln(_csvRow([data.title, data.subtitle]));
    buffer.writeln(_csvRow(data.headers));
    for (final row in data.rows) {
      buffer.writeln(_csvRow(row));
    }
    if (data.summaryLines.isNotEmpty) {
      buffer.writeln();
      for (final line in data.summaryLines) {
        buffer.writeln(_csvRow([line]));
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final stamp = AppFormatters.toIsoDate();
    final file = File('${dir.path}/${data.fileBaseName}_$stamp.csv');
    await file.writeAsString(buffer.toString());
    return file;
  }

  static Future<File> generateExcelFile(ReportTableData data) async {
    final b = StringBuffer();
    b.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    b.writeln('<?mso-application progid="Excel.Sheet"?>');
    b.writeln(
      '<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" '
      'xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">',
    );
    b.writeln('<Worksheet ss:Name="Report" ss:RightToLeft="1"><Table>');

    void writeRow(List<String> cells) {
      b.write('<Row>');
      for (final cell in cells) {
        b.write('<Cell><Data ss:Type="String">${_xmlEscape(cell)}</Data></Cell>');
      }
      b.writeln('</Row>');
    }

    writeRow([data.title]);
    writeRow([data.subtitle]);
    writeRow(data.headers);
    for (final row in data.rows) {
      writeRow(row);
    }
    if (data.summaryLines.isNotEmpty) {
      writeRow([]);
      for (final s in data.summaryLines) {
        writeRow([s]);
      }
    }

    b.writeln('</Table></Worksheet></Workbook>');

    final dir = await getApplicationDocumentsDirectory();
    final stamp = AppFormatters.toIsoDate();
    final file = File('${dir.path}/${data.fileBaseName}_$stamp.xls');
    await file.writeAsString(b.toString());
    return file;
  }

  static Future<File> generatePdfFile({
    required ReportTableData data,
    required String teacherName,
    String centerName = '',
    bool isRtl = true,
  }) async {
    final regularData = await rootBundle.load('assets/fonts/DejaVuSans.ttf');
    final boldData = await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf');
    final logoBytes = await rootBundle.load('assets/images/app_logo.png');

    final regularFont = pw.Font.ttf(regularData);
    final boldFont = pw.Font.ttf(boldData);
    final logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
    );

    final today = AppFormatters.toIsoDate();
    final headerBrand = centerName.trim().isNotEmpty
        ? 'دفتر الأستاذ • $centerName'
        : 'Daftar Al Ustadh – دفتر الأستاذ';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        margin: const pw.EdgeInsets.all(24),
        header: (_) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                children: [
                  pw.Image(logoImage, width: 32, height: 32),
                  pw.SizedBox(width: 8),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        headerBrand,
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 13,
                          color: PdfColors.teal800,
                        ),
                      ),
                      if (teacherName.trim().isNotEmpty)
                        pw.Text(
                          teacherName,
                          style: pw.TextStyle(
                            font: regularFont,
                            fontSize: 10,
                            color: PdfColors.grey700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              pw.Text(
                today,
                style: pw.TextStyle(
                  font: regularFont,
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.center,
          child: pw.Text(
            '${ctx.pageNumber} / ${ctx.pagesCount} • Daftar Al Ustadh',
            style: pw.TextStyle(font: regularFont, fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (_) => [
          pw.SizedBox(height: 12),
          pw.Text(
            data.title,
            style: pw.TextStyle(font: boldFont, fontSize: 16, color: PdfColors.teal900),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            data.subtitle,
            style: pw.TextStyle(font: regularFont, fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 12),
          if (data.rows.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Text('لا توجد بيانات حالياً / Aucune donnée'),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: data.headers,
              data: data.rows,
              headerStyle: pw.TextStyle(
                font: boldFont,
                fontSize: 9,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.teal700),
              cellStyle: pw.TextStyle(font: regularFont, fontSize: 8.5),
              cellAlignment: pw.Alignment.centerRight,
              headerAlignment: pw.Alignment.centerRight,
              oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            ),
          if (data.summaryLines.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.teal50,
                border: pw.Border.all(color: PdfColors.teal200),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: data.summaryLines
                    .map(
                      (line) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 3),
                        child: pw.Text(
                          line,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontSize: 10,
                            color: PdfColors.teal900,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${data.fileBaseName}_$today.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static String _csvRow(List<String> values) {
    return values
        .map((v) => '"${v.replaceAll('"', '""').replaceAll('\n', ' ')}"')
        .join(',');
  }

  static String _xmlEscape(String s) {
    return s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}
