import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xlsio;
import 'package:syncfusion_officechart/officechart.dart';

class InlineQcReportPage extends StatefulWidget {
  const InlineQcReportPage({super.key});
  @override
  State<InlineQcReportPage> createState() => _InlineQcReportPageState();
}

class _InlineQcReportPageState extends State<InlineQcReportPage> {
  bool _busy = false;

  Future<void> _exportExcel() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('inline_qc_inspections')
          .orderBy('inspectedAt', descending: true)
          .get();
      final rows = snapshot.docs.map((d) => d.data()).toList();
      if (rows.isEmpty) {
        throw Exception('Belum ada data pemeriksaan untuk dibuat laporan.');
      }

      final defectTotals = <String, int>{};
      final lineTotals = <String, int>{};
      final operatorTotals = <String, int>{};
      var totalInspected = 0;
      var totalDefects = 0;
      var good = 0, warning = 0, critical = 0, stop = 0;

      for (final row in rows) {
        final qty = (row['defectQty'] as num? ?? 0).toInt();
        totalInspected += (row['inspectedQty'] as num? ?? 7).toInt();
        totalDefects += qty;
        final status = (row['qualityStatus'] ?? '').toString();
        if (status == 'good') good++;
        if (status == 'warning') warning++;
        if (status == 'critical') critical++;
        if (status == 'stop') stop++;
        final line = (row['line'] ?? 'Unknown').toString();
        lineTotals[line] = (lineTotals[line] ?? 0) + qty;
        final operator = '${row['operatorId'] ?? ''} - ${row['operatorName'] ?? 'Unknown'}';
        operatorTotals[operator] = (operatorTotals[operator] ?? 0) + qty;
        final defects = Map<String, dynamic>.from(row['defects'] ?? {});
        defects.forEach((name, value) {
          defectTotals[name] = (defectTotals[name] ?? 0) + (value as num? ?? 0).toInt();
        });
      }

      final book = xlsio.Workbook(3);
      final detail = book.worksheets[0]..name = 'QC Detail';
      final defect = book.worksheets[1]..name = 'Defect Summary';
      final line = book.worksheets[2]..name = 'Line Summary';

      final headers = ['Tanggal','Line','Operator ID','Nama Operator','Style',
        'Proses','QC Checker','Sample Qty','Defect Qty','Defect Rate (%)',
        'Jenis Defect','Status','Catatan'];
      for (var c = 0; c < headers.length; c++) {
        detail.getRangeByIndex(1,c+1).setText(headers[c]);
      }
      for (var i = 0; i < rows.length; i++) {
        final r = rows[i];
        final defects = Map<String, dynamic>.from(r['defects'] ?? {});
        final defectText = defects.entries.map((e) => '${e.key}: ${e.value}').join(', ');
        final inspected = (r['inspectedQty'] as num? ?? 7).toInt();
        final defectQty = (r['defectQty'] as num? ?? 0).toInt();
        final values = [
          (r['inspectedAt'] ?? '').toString(),
          (r['line'] ?? '').toString(),
          (r['operatorId'] ?? '').toString(),
          (r['operatorName'] ?? '').toString(),
          (r['style'] ?? '').toString(),
          (r['process'] ?? '').toString(),
          (r['qcCheckerName'] ?? '').toString(),
          inspected, defectQty,
          inspected == 0 ? 0 : defectQty / inspected * 100,
          defectText,
          (r['qualityStatus'] ?? '').toString().toUpperCase(),
          (r['remarks'] ?? '').toString(),
        ];
        for (var c = 0; c < values.length; c++) {
          final cell = detail.getRangeByIndex(i+2,c+1);
          final v = values[c];
          if (v is int) { cell.setNumber(v.toDouble()); }
          else if (v is double) { cell.setNumber(v); }
          else { cell.setText(v.toString()); }
        }
      }
      detail.getRangeByName('A1:M1').cellStyle.bold = true;
      detail.getRangeByName('A1:M1').cellStyle.backColor = '#123B5D';
      detail.getRangeByName('A1:M1').cellStyle.fontColor = '#FFFFFF';
      detail.getRangeByName('A:M').autoFitColumns();

      defect.getRangeByName('A1:B1').setText('Jenis Defect');
      defect.getRangeByName('B1').setText('Total');
      final defectEntries = defectTotals.entries.toList()
        ..sort((a,b) => b.value.compareTo(a.value));
      for (var i=0; i<defectEntries.length; i++) {
        defect.getRangeByIndex(i+2,1).setText(defectEntries[i].key);
        defect.getRangeByIndex(i+2,2).setNumber(defectEntries[i].value.toDouble());
      }
      defect.getRangeByName('A1:B1').cellStyle.bold = true;
      defect.getRangeByName('A1:B1').cellStyle.backColor = '#123B5D';
      defect.getRangeByName('A1:B1').cellStyle.fontColor = '#FFFFFF';
      defect.getRangeByName('A1:B30').autoFitColumns();
      if (defectEntries.isNotEmpty) {
        final charts = ChartCollection(defect);
        final chart = charts.add();
        chart.chartType = ExcelChartType.column;
        chart.dataRange = defect.getRangeByIndex(1,1,defectEntries.length+1,2);
        chart.topRow = 1; chart.bottomRow = 19; chart.leftColumn = 3; chart.rightColumn = 12;
        defect.charts = charts;
        chart.chartTitle = 'Defect by Type';
      }

      line.getRangeByName('A1').setText('Production Line');
      line.getRangeByName('B1').setText('Total Defect');
      final lineEntries = lineTotals.entries.toList()
        ..sort((a,b) => a.key.compareTo(b.key));
      for (var i=0; i<lineEntries.length; i++) {
        line.getRangeByIndex(i+2,1).setText(lineEntries[i].key);
        line.getRangeByIndex(i+2,2).setNumber(lineEntries[i].value.toDouble());
      }
      line.getRangeByName('A1:B1').cellStyle.bold = true;
      line.getRangeByName('A1:B1').cellStyle.backColor = '#123B5D';
      line.getRangeByName('A1:B1').cellStyle.fontColor = '#FFFFFF';
      line.getRangeByName('A1:B30').autoFitColumns();
      final lineCharts = ChartCollection(line);
      if (lineEntries.isNotEmpty) {
        final charts = lineCharts;
        final chart = charts.add();
        chart.chartType = ExcelChartType.column;
        chart.dataRange = line.getRangeByIndex(1,1,lineEntries.length+1,2);
        chart.topRow = 1; chart.bottomRow = 19; chart.leftColumn = 3; chart.rightColumn = 12;
        chart.chartTitle = 'Defect by Production Line';
      }
      line.getRangeByName('G1').setText('Operator');
      line.getRangeByName('H1').setText('Total Defect');
      final operatorEntries = operatorTotals.entries.toList()
        ..sort((a,b) => b.value.compareTo(a.value));
      for (var i=0; i<operatorEntries.length; i++) {
        line.getRangeByIndex(i+2,7).setText(operatorEntries[i].key);
        line.getRangeByIndex(i+2,8).setNumber(operatorEntries[i].value.toDouble());
      }
      line.getRangeByName('G1:H1').cellStyle.bold = true;
      line.getRangeByName('G1:H1').cellStyle.backColor = '#123B5D';
      line.getRangeByName('G1:H1').cellStyle.fontColor = '#FFFFFF';
      line.getRangeByName('G1:H100').autoFitColumns();
      if (operatorEntries.isNotEmpty) {
        final operatorChart = lineCharts.add();
        operatorChart.chartType = ExcelChartType.bar;
        operatorChart.dataRange = line.getRangeByIndex(1,7,operatorEntries.length+1,8);
        operatorChart.topRow = 21; operatorChart.bottomRow = 40;
        operatorChart.leftColumn = 6; operatorChart.rightColumn = 15;
        operatorChart.chartTitle = 'Defect by Operator';
      }
      line.charts = lineCharts;
      line.getRangeByName('D22').setText('QC INSPECTION SUMMARY');
      line.getRangeByName('D23').setText('Total inspections');
      line.getRangeByName('E23').setNumber(rows.length.toDouble());
      line.getRangeByName('D24').setText('Total inspected pcs');
      line.getRangeByName('E24').setNumber(totalInspected.toDouble());
      line.getRangeByName('D25').setText('Total defects');
      line.getRangeByName('E25').setNumber(totalDefects.toDouble());
      line.getRangeByName('D26').setText('GOOD');
      line.getRangeByName('E26').setNumber(good.toDouble());
      line.getRangeByName('D27').setText('WARNING');
      line.getRangeByName('E27').setNumber(warning.toDouble());
      line.getRangeByName('D28').setText('CRITICAL');
      line.getRangeByName('E28').setNumber(critical.toDouble());
      line.getRangeByName('D29').setText('STOP');
      line.getRangeByName('E29').setNumber(stop.toDouble());
      line.getRangeByName('D22:E22').cellStyle.bold = true;
      line.getRangeByName('D22:E22').cellStyle.backColor = '#123B5D';
      line.getRangeByName('D22:E22').cellStyle.fontColor = '#FFFFFF';

      final bytes = book.saveAsStream();
      book.dispose();
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().toIso8601String().replaceAll(':','-').split('.').first;
      final file = File('${dir.path}/Garment_Inline_QC_Report_$stamp.xlsx');
      await file.writeAsBytes(bytes, flush: true);
      final savedPath = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(
          sourceFilePath: file.path,
          fileName: 'Garment_Inline_QC_Report_$stamp.xlsx',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(savedPath == null
              ? 'Penyimpanan laporan dibatalkan.'
              : 'Laporan Excel berhasil disimpan ke HP.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat laporan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.assessment_outlined, size: 58, color: Color(0xff123B5D)),
            const SizedBox(height: 12),
            const Text('LAPORAN INLINE QC',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Unduh data pemeriksaan, rekap defect, rekap per line, dan grafik Excel.',
              textAlign: TextAlign.center),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _busy ? null : _exportExcel,
              icon: _busy
                ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
                : const Icon(Icons.file_download),
              label: Text(_busy ? 'MENYIAPKAN EXCEL...' : 'DOWNLOAD LAPORAN EXCEL'),
            )),
            const SizedBox(height: 12),
            const Text('Laporan mengambil seluruh data pemeriksaan yang tersimpan di Firebase.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
              textAlign: TextAlign.center),
          ]),
        ),
      ),
    ),
  );
}
