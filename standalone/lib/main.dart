import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'inline_qc/inline_qc_inspection_form.dart';
import 'inline_qc/inline_qc_report_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const InlineQcApp());
}

class InlineQcApp extends StatelessWidget {
  const InlineQcApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Garment Inline QC Inspection',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff123B5D)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xffF1F5F9),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff123B5D), foregroundColor: Colors.white),
    ),
    home: const QcAuthGate(),
  );
}

class QcAuthGate extends StatelessWidget {
  const QcAuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, auth) {
      if (auth.connectionState == ConnectionState.waiting) {
        return const _Loading();
      }
      if (auth.data == null) return const QcLoginPage();
      return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseFirestore.instance.collection('users').doc(auth.data!.uid).get(),
        builder: (context, profile) {
          if (!profile.hasData) return const _Loading();
          final data = profile.data?.data();
          final role = (data?['role'] ?? '').toString().toLowerCase();
          if (data == null || data['active'] != true ||
              (role != 'qc' && role != 'admin')) {
            return _AccessDenied(onExit: () => FirebaseAuth.instance.signOut());
          }
          return const QcHomePage();
        },
      );
    },
  );
}

class QcLoginPage extends StatefulWidget {
  const QcLoginPage({super.key});
  @override
  State<QcLoginPage> createState() => _QcLoginPageState();
}
class _QcLoginPageState extends State<QcLoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  Future<void> login() async {
    setState(() => busy = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.text.trim(), password: password.text);
    } on FirebaseAuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Login gagal')));
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Card(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.fact_check, size: 62, color: Color(0xff123B5D)),
            const SizedBox(height: 12),
            const Text('GARMENT INLINE QC',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
            const Text('INSPECTION SYSTEM'),
            const SizedBox(height: 24),
            TextField(controller: email, keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email QC',
                prefixIcon: Icon(Icons.email_outlined))),
            const SizedBox(height: 12),
            TextField(controller: password, obscureText: true,
              decoration: const InputDecoration(labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline)),
              onSubmitted: (_) => busy ? null : login()),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: busy ? null : login,
              child: busy ? const CircularProgressIndicator()
                : const Text('LOGIN QC'))),
          ]),
        )),
      ),
    )),
  );
}

class QcHomePage extends StatefulWidget {
  const QcHomePage({super.key});
  @override
  State<QcHomePage> createState() => _QcHomePageState();
}
class _QcHomePageState extends State<QcHomePage> {
  int index = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GARMENT INLINE QC'),
      actions: [IconButton(onPressed: () => FirebaseAuth.instance.signOut(),
        icon: const Icon(Icons.logout), tooltip: 'Keluar')]),
    body: index == 0
        ? const InlineQcInspectionForm()
        : index == 1 ? const _HistoryPage() : const InlineQcReportPage(),
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (v) => setState(() => index = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.fact_check_outlined), label: 'Inspection'),
        NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat QC'),
        NavigationDestination(icon: Icon(Icons.file_download_outlined), label: 'Laporan'),
      ]),
  );
}

class _HistoryPage extends StatelessWidget {
  const _HistoryPage();
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance.collection('inline_qc_inspections')
      .orderBy('inspectedAt', descending: true).limit(100).snapshots(),
    builder: (context, snap) {
      if (snap.hasError) return Center(child: Text('Gagal memuat riwayat: ${snap.error}'));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final docs = snap.data!.docs;
      if (docs.isEmpty) return const Center(child: Text('Belum ada pemeriksaan QC.'));
      return ListView.separated(
        padding: const EdgeInsets.all(12), itemCount: docs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final d = docs[i].data();
          final status = (d['qualityStatus'] ?? 'open').toString();
          final defects = (d['defectQty'] as num? ?? 0).toInt();
          final color = status == 'good' ? const Color(0xff15966A)
            : status == 'warning' ? const Color(0xffD49B13)
            : status == 'critical' ? const Color(0xffD64545)
            : const Color(0xff202124);
          return Card(child: ListTile(
            leading: Icon(Icons.fact_check, color: color),
            title: Text('${d['line'] ?? '-'} • ${d['operatorName'] ?? '-'}'),
            subtitle: Text('ID: ${d['operatorId'] ?? '-'} • Style: ${d['style'] ?? '-'}\n'
              'Proses: ${d['process'] ?? '-'} • Defect: $defects / 7 pcs'),
            isThreeLine: true,
            trailing: Text(status.toUpperCase(),
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ));
        },
      );
    },
  );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: CircularProgressIndicator()));
}
class _AccessDenied extends StatelessWidget {
  final VoidCallback onExit;
  const _AccessDenied({required this.onExit});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.lock_outline, size: 48),
        const SizedBox(height: 12),
        const Text('Akun ini belum memiliki akses Inline QC. Hubungi administrator.',
          textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: onExit, child: const Text('KELUAR')),
      ]))),
  );
}
