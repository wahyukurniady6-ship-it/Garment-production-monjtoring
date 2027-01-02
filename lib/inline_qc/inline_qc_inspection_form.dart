import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'inline_qc_models.dart';

class InlineQcInspectionForm extends StatefulWidget {
  const InlineQcInspectionForm({super.key});

  @override
  State<InlineQcInspectionForm> createState() => _InlineQcInspectionFormState();
}

class _InlineQcInspectionFormState extends State<InlineQcInspectionForm> {
  final _formKey = GlobalKey<FormState>();
  final _operatorId = TextEditingController();
  final _operatorName = TextEditingController();
  final _style = TextEditingController();
  final _process = TextEditingController();
  final _remarks = TextEditingController();

  static const List<String> _defectOptions = [
    'Puckering', 'Hi-Low', 'Broken', 'Loose Stitch', 'Tight Stitch',
    'Unfollow Numbering', 'Skip Stitch', 'Uneven Margin', 'Wrong SPI',
    'Uncenter', 'Slanted', 'Uneven Shirring', 'Pleated', 'Wavy', 'Poor Shape',
  ];

  String _line = 'Line 1';
  final Set<String> _selectedDefects = {};
  int _defectQty = 0;
  bool _saving = false;

  @override
  void dispose() {
    _operatorId.dispose();
    _operatorName.dispose();
    _style.dispose();
    _process.dispose();
    _remarks.dispose();
    super.dispose();
  }

  void _changeDefectQty(int? value) {
    final qty = value ?? 0;
    setState(() {
      _defectQty = qty;
      while (_selectedDefects.length > qty) {
        _selectedDefects.remove(_selectedDefects.last);
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    if (_selectedDefects.length != _defectQty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pilih tepat $_defectQty jenis defect.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      final status = InlineQcRules.statusFor(_defectQty);
      final checkerName = user?.displayName?.trim().isNotEmpty == true
          ? user!.displayName!.trim()
          : (user?.email?.split('@').first ?? 'QC');
      final defectMap = <String, int>{
        for (final name in _selectedDefects) name: 1,
      };

      final inspection = InlineQcInspection(
        id: '',
        inspectedAt: DateTime.now(),
        line: _line,
        operatorId: _operatorId.text.trim(),
        operatorName: _operatorName.text.trim(),
        style: _style.text.trim(),
        process: _process.text.trim(),
        qcCheckerId: user?.uid ?? '',
        qcCheckerName: checkerName,
        inspectedQty: InlineQcRules.sampleSize,
        defectQty: _defectQty,
        defects: defectMap,
        remarks: _remarks.text.trim(),
        status: status == InlineQcStatus.stop ? 'STOP - REPAIR REQUIRED' : 'OPEN',
        processStopped: status.processMustStop,
      );

      await FirebaseFirestore.instance
          .collection('inline_qc_inspections')
          .add(inspection.toMap());

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pemeriksaan tersimpan: ${status.label}')),
      );
      setState(() {
        _defectQty = 0;
        _selectedDefects.clear();
      });
      _remarks.clear();
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan data: ${e.message ?? e.code}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = InlineQcRules.statusFor(_defectQty);
    final statusColor = Color(int.parse(status.colorHex.substring(1), radix: 16) + 0xFF000000);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('DATA PEMERIKSAAN',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _line,
                    decoration: const InputDecoration(labelText: 'Production Line'),
                    items: List.generate(22, (i) => 'Line ${i + 1}')
                        .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setState(() => _line = v ?? _line),
                  ),
                  const SizedBox(height: 10),
                  _field(_operatorId, 'Operator ID'),
                  _field(_operatorName, 'Nama Operator'),
                  _field(_style, 'Style'),
                  _field(_process, 'Proses / Operation'),
                  const Divider(height: 28),
                  const Text('HASIL PEMERIKSAAN 7 PCS',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    value: _defectQty,
                    decoration: const InputDecoration(labelText: 'Jumlah pcs defect (dari 7 pcs)'),
                    items: List.generate(8, (i) => i)
                        .map((v) => DropdownMenuItem(value: v, child: Text('$v defect'))).toList(),
                    onChanged: _changeDefectQty,
                  ),
                  if (_defectQty > 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      'PILIH JENIS DEFECT (${_selectedDefects.length}/$_defectQty dipilih)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text('Pilih satu jenis untuk setiap pcs defect. Jumlah pilihan harus sama dengan jumlah defect.'),
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: _defectOptions.map((name) {
                          final checked = _selectedDefects.contains(name);
                          final limitReached = _selectedDefects.length >= _defectQty;
                          return CheckboxListTile(
                            dense: true,
                            value: checked,
                            title: Text(name),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (!checked && limitReached) ? null : (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedDefects.add(name);
                                } else {
                                  _selectedDefects.remove(name);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                    if (_selectedDefects.length != _defectQty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Masih perlu memilih ${_defectQty - _selectedDefects.length} jenis defect.',
                          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ] else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text('Tidak ada defect.'),
                    ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      border: Border.all(color: statusColor, width: 1.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(children: [
                      Text(status.label, style: TextStyle(color: statusColor,
                          fontSize: 22, fontWeight: FontWeight.w900)),
                      Text('$_defectQty defect dari 7 pcs • ${InlineQcRules.defectRate(_defectQty).toStringAsFixed(1)}%'),
                      if (status.processMustStop)
                        const Text('STOP PROSES - WAJIB PERBAIKAN DAN VERIFIKASI QC',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _field(_remarks, 'Catatan QC', required: false, maxLines: 3),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save),
                    label: Text(_saving ? 'MENYIMPAN...' : 'SIMPAN PEMERIKSAAN'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(TextEditingController controller, String label,
      {bool required = true, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
        validator: required ? (value) => value == null || value.trim().isEmpty
          ? 'Mohon isi $label' : null : null,
      ),
    );
  }
}
