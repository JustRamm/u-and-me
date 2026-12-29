import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../services/supabase_service.dart';
import '../../services/user_preferences_store.dart';

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({super.key});

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  bool _isLoading = true;
  List<Map<String, String>> _rows = [];
  String _companyName = 'U & ME Workspace';

  @override
  void initState() {
    super.initState();
    _loadRealShiftReport();
  }

  Future<void> _loadRealShiftReport() async {
    setState(() => _isLoading = true);
    try {
      _companyName = UserPreferencesStore.getCompany().trim();
      if (_companyName.isEmpty) _companyName = 'U & ME Workspace';

      final teammates = await SupabaseService.instance.getCompanyTeammates();
      final userIds = teammates
          .map((e) => e['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      final sessionsMap =
          await SupabaseService.instance.getCompanyWorkSessionsByUser(userIds);

      final List<Map<String, String>> built = [];
      final now = DateTime.now();
      for (final emp in teammates) {
        final uid = emp['id']?.toString() ?? '';
        final name = (emp['name'] ?? 'Teammate').toString();
        final role = (emp['job_title'] ?? emp['role'] ?? 'Member').toString();
        final sessions = sessionsMap[uid] ?? const [];

        int totalMinutes = 0;
        for (final s in sessions) {
          final rawIn = s['clock_in_time']?.toString();
          final rawOut = s['clock_out_time']?.toString();
          final cIn = rawIn != null ? DateTime.tryParse(rawIn)?.toLocal() : null;
          if (cIn == null) continue;
          final cOut =
              rawOut != null ? DateTime.tryParse(rawOut)?.toLocal() : now;
          if (cOut != null && cOut.isAfter(cIn)) {
            totalMinutes += cOut.difference(cIn).inMinutes;
          }
        }
        final hrs = totalMinutes ~/ 60;
        final mins = totalMinutes % 60;
        final hoursStr = hrs > 0 ? '${hrs}h ${mins}m' : '${mins}m';
        final status = emp['is_clocked_in'] == true ? 'Active' : 'Offline';

        built.add({
          'name': name,
          'role': role,
          'shifts': '${sessions.length}',
          'hours': hoursStr,
          'status': status,
        });
      }
      if (mounted) {
        setState(() {
          _rows = built;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading PDF shift report: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<Uint8List> _buildPdfBytes(PdfPageFormat format) async {
    final doc = pw.Document();
    final now = DateTime.now();
    final dateLabel =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    _companyName,
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#AB3500'),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Team Shift & Attendance Report (Last 14 Days)',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                ],
              ),
              pw.Text(
                'Generated: $dateLabel',
                style: pw.TextStyle(
                  fontSize: 10,
                  color: PdfColor.fromHex('#6B7280'),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headers: const ['Team Member', 'Role', 'Shifts', 'Hours Logged', 'Status'],
            data: _rows.isEmpty
                ? const [
                    ['No shifts recorded yet', '-', '0', '0m', '-'],
                  ]
                : _rows
                    .map((r) => [
                          r['name']!,
                          r['role']!,
                          r['shifts']!,
                          r['hours']!,
                          r['status']!,
                        ])
                    .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 10,
            ),
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#171B2B'),
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  Future<void> _printPdf() async {
    await Printing.layoutPdf(
      name: 'Shift_Report_${_companyName.replaceAll(' ', '_')}.pdf',
      onLayout: _buildPdfBytes,
    );
  }

  Future<void> _shareOrSavePdf() async {
    final bytes = await _buildPdfBytes(PdfPageFormat.a4);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Shift_Report_${_companyName.replaceAll(' ', '_')}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF525659),
      appBar: AppBar(
        backgroundColor: const Color(0xFF323639),
        elevation: 1,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Shift_Report.pdf',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Print Report',
            icon: const Icon(Icons.print_rounded, color: Colors.white, size: 20),
            onPressed: _isLoading ? null : _printPdf,
          ),
          IconButton(
            tooltip: 'Download / Share PDF',
            icon: const Icon(
              Icons.download_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: _isLoading ? null : _shareOrSavePdf,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.white),
            )
          : PdfPreview(
              build: _buildPdfBytes,
              allowPrinting: true,
              allowSharing: true,
              canChangePageFormat: false,
              canChangeOrientation: false,
            ),
    );
  }
}
