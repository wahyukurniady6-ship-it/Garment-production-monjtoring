import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:file_saver/file_saver.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xls;
import 'package:syncfusion_officechart/officechart.dart' as office;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Jalankan `flutterfire configure`, lalu gunakan DefaultFirebaseOptions
  // sesuai petunjuk README. Inisialisasi ini memakai konfigurasi platform.
  await Firebase.initializeApp();
  runApp(const GarmentApp());
}

class GarmentApp extends StatelessWidget {
  const GarmentApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Garment Production Monitoring',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff123B5D)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xffF1F5F9),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff123B5D), foregroundColor: Colors.white,
        elevation: 2, centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white, elevation: 2, shadowColor: Color(0x220F2744),
        margin: EdgeInsets.zero, shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: Color(0xffE2E8F0)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white, indicatorColor: Color(0xffDCEBFA),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600)),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Colors.white, indicatorColor: Color(0xffDCEBFA),
      ),
    ),
    home: const AuthGate(),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child:CircularProgressIndicator()));
      }
      if (snap.data == null) return const LoginPage();
      return FutureBuilder<DocumentSnapshot<Map<String,dynamic>>>(
        future: FirebaseFirestore.instance.collection('users').doc(snap.data!.uid).get(),
        builder: (context, profileSnap) {
          if (!profileSnap.hasData) return const Scaffold(body: Center(child:CircularProgressIndicator()));
          final profile = profileSnap.data!.data();
          if (profile == null || profile['active'] != true) {
            return const Scaffold(body: Center(child:Text('Akun belum diaktifkan. Hubungi administrator.')));
          }
          return HomePage(profile: profile);
        });
    });
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy=false;
  Future<void> login() async {
    setState(()=>busy=true);
    try { await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.text.trim(), password: password.text); }
    on FirebaseAuthException catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text(e.message ?? 'Login gagal')));
    } finally { if(mounted) setState(()=>busy=false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child:ConstrainedBox(
    constraints: const BoxConstraints(maxWidth:420), child: Card(
      margin: const EdgeInsets.all(24), child: Padding(padding:const EdgeInsets.all(24),
      child: Column(mainAxisSize:MainAxisSize.min, children:[
        const Icon(Icons.factory, size:54, color:Color(0xff145a72)),
        const SizedBox(height:12), const Text('GARMENT PRODUCTION',
          style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
        const Text('MONITORING SYSTEM'),
        const SizedBox(height:24),
        TextField(controller:email, keyboardType:TextInputType.emailAddress,
          decoration:const InputDecoration(labelText:'Email',prefixIcon:Icon(Icons.email))),
        TextField(controller:password, obscureText:true,
          decoration:const InputDecoration(labelText:'Password',prefixIcon:Icon(Icons.lock))),
        const SizedBox(height:20), SizedBox(width:double.infinity,
          child:FilledButton(onPressed:busy?null:login,
            child:busy?const CircularProgressIndicator():const Text('MASUK')))
      ]))))));
}

class HomePage extends StatefulWidget {
  final Map<String,dynamic> profile;
  const HomePage({super.key, required this.profile});
  @override
  State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage> {
  int selected=0;
  @override
  Widget build(BuildContext context) {
    final role = widget.profile['role'] as String? ?? 'operator';
    final assignedLine = widget.profile['line'] as String?;
    final pages=[DashboardPage(profile:widget.profile),
      ProductionFormPage(profile:widget.profile),
      HistoryPage(profile:widget.profile),
      QcActionPage(profile:widget.profile)];
    return LayoutBuilder(builder:(context,box) {
      final wide=box.maxWidth>=760;
      return Scaffold(
        appBar:AppBar(title:const Text('GARMENT PRODUCTION MONITORING'),
          actions:[IconButton(tooltip:'Keluar',onPressed:()=>FirebaseAuth.instance.signOut(),
            icon:const Icon(Icons.logout))]),
        body:wide?Row(children:[
          NavigationRail(selectedIndex:selected,onDestinationSelected:(v)=>setState(()=>selected=v),
            labelType:NavigationRailLabelType.all,destinations:const[
              NavigationRailDestination(icon:Icon(Icons.dashboard),label:Text('Dashboard')),
              NavigationRailDestination(icon:Icon(Icons.add_chart),label:Text('Input Produksi')),
              NavigationRailDestination(icon:Icon(Icons.history),label:Text('Riwayat')),
              NavigationRailDestination(icon:Icon(Icons.fact_check),label:Text('QC Action'))]),
          const VerticalDivider(width:1), Expanded(child:pages[selected])
        ]):pages[selected],
        bottomNavigationBar:wide?null:NavigationBar(selectedIndex:selected,
          onDestinationSelected:(v)=>setState(()=>selected=v),destinations:const[
            NavigationDestination(icon:Icon(Icons.dashboard),label:'Dashboard'),
            NavigationDestination(icon:Icon(Icons.add_chart),label:'Input'),
            NavigationDestination(icon:Icon(Icons.history),label:'Riwayat'),
            NavigationDestination(icon:Icon(Icons.fact_check),label:'QC Action')]),
      );
    });
  }
}

class DashboardPage extends StatelessWidget {
  final Map<String,dynamic> profile;
  const DashboardPage({super.key, required this.profile});
  @override
  Widget build(BuildContext context) {
    final role = profile['role'] as String? ?? 'operator';
    final line = profile['line'] as String?;
    Query<Map<String,dynamic>> query = FirebaseFirestore.instance.collection('production_entries');
    if (role == 'operator') query = query.where('line', isEqualTo: line);
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream:query.orderBy('createdAt',descending:true).snapshots(),
    builder:(context,snap) {
      if(snap.hasError) return Center(child:Text('Gagal memuat data: ${snap.error}'));
      if(!snap.hasData) return const Center(child:CircularProgressIndicator());
      final docs=snap.data!.docs;
      int output=0, defects=0;
      final totals=<String,int>{};
      final partTotals=<String,int>{};
      // Rekap setiap jenis defect pada masing-masing bagian garment.
      final partDefectTotals=<String,Map<String,int>>{};
      for(final d in docs) {
        final m=d.data(); output+=(m['actualOutput'] as num? ?? 0).toInt();
        final map=Map<String,dynamic>.from(m['defects'] ?? {});
        for(final e in map.entries) {
          final n=(e.value as num? ?? 0).toInt();
          defects+=n; totals[e.key]=(totals[e.key]??0)+n;
        }
        final part=(m['garmentPart'] ?? 'Belum ditentukan').toString();
        partTotals[part]=(partTotals[part]??0)+map.values.fold<int>(
          0,(sum,value)=>sum+(value as num? ?? 0).toInt());
        final byPart=partDefectTotals.putIfAbsent(part,()=> <String,int>{});
        for(final entry in map.entries) {
          final qty=(entry.value as num? ?? 0).toInt();
          if(qty>0) byPart[entry.key]=(byPart[entry.key]??0)+qty;
        }
      }
      // Rekap output dan defect berdasarkan interval 30 menit.
      final slotOutputTotals = <String, int>{};
      final slotDefectTotals = <String, int>{};
      for (final doc in docs) {
        final data = doc.data();
        final slot = (data['timeSlot'] ?? '').toString().trim();
        if (slot.isEmpty) continue; // Data lama tanpa interval tetap ditampilkan di KPI umum.
        slotOutputTotals[slot] = (slotOutputTotals[slot] ?? 0) +
            (data['actualOutput'] as num? ?? 0).toInt();
        final defectMap = Map<String, dynamic>.from(data['defects'] ?? {});
        final slotDefects = defectMap.values.fold<int>(
            0, (sum, value) => sum + (value as num? ?? 0).toInt());
        slotDefectTotals[slot] = (slotDefectTotals[slot] ?? 0) + slotDefects;
      }
      final slotOutputChart = slotOutputTotals.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      final slotDefectChart = slotDefectTotals.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));

      final top=totals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
      final top3=top.take(3).toList();
      final pct=output+defects==0?0:100*defects/(output+defects);
      const maxDefectRate = 3.0;
      final qualityAlert = pct > maxDefectRate;

      // Ranking seluruh line berdasarkan defect rate, bukan jumlah defect mentah.
      final linePerformance = List.generate(22, (i) {
        final name = 'Line ${i + 1}';
        var lineOutput = 0;
        var lineDefects = 0;
        for (final d in docs.where((doc) => doc.data()['line'] == name)) {
          final m = d.data();
          lineOutput += (m['actualOutput'] as num? ?? 0).toInt();
          final defectMap = Map<String, dynamic>.from(m['defects'] ?? {});
          lineDefects += defectMap.values.fold<int>(
            0, (sum, value) => sum + (value as num? ?? 0).toInt());
        }
        final rate = lineOutput + lineDefects == 0
            ? 0.0 : 100 * lineDefects / (lineOutput + lineDefects);
        return {'line': name, 'output': lineOutput,
          'defects': lineDefects, 'rate': rate};
      }).where((item) => ((item['output'] as int) + (item['defects'] as int)) > 0).toList();
      final highestLines = [...linePerformance]
        ..sort((a, b) => (b['rate'] as double).compareTo(a['rate'] as double));
      final lowestLines = [...linePerformance]
        ..sort((a, b) => (a['rate'] as double).compareTo(b['rate'] as double));
      final top3HighestLines = highestLines.take(3).toList();
      final top3LowestLines = lowestLines.take(3).toList();

      // Hitung target sekali per tanggal/shift/line/style agar input per 30 menit
      // tidak menggandakan target yang sama.
      final targetByGroup = <String, int>{};
      final outputByLine = <String, int>{};
      for (final d in docs) {
        final m = d.data();
        final lineName = (m['line'] ?? '').toString();
        final groupKey = '${m['date']}|${m['shift']}|$lineName|${m['style']}';
        final targetValue = (m['target'] as num? ?? 0).toInt();
        if (targetValue > 0) targetByGroup[groupKey] = targetValue;
        outputByLine[lineName] = (outputByLine[lineName] ?? 0) +
            (m['actualOutput'] as num? ?? 0).toInt();
      }
      final targetTotal = targetByGroup.values.fold<int>(0, (sum, value) => sum + value);
      final achievement = targetTotal == 0 ? 0.0 : 100 * output / targetTotal;

      // Data grafik seluruh 22 line, termasuk line yang belum memiliki input.
      final allLineDefectChart = List.generate(22, (i) {
        final lineName = 'Line ${i + 1}';
        final item = linePerformance.where((x) => x['line'] == lineName).toList();
        return <String, dynamic>{
          'label': lineName,
          'value': item.isEmpty ? 0.0 : (item.first['rate'] as num).toDouble(),
        };
      });
      final allLineEfficiencyChart = List.generate(22, (i) {
        final lineName = 'Line ${i + 1}';
        final lineTarget = targetByGroup.entries
            .where((entry) => entry.key.split('|')[2] == lineName)
            .fold<int>(0, (sum, entry) => sum + entry.value);
        final lineOut = outputByLine[lineName] ?? 0;
        return <String, dynamic>{
          'label': lineName,
          'value': lineTarget == 0 ? 0.0 : 100 * lineOut / lineTarget,
        };
      });

      Widget lineRankingCard(String title, IconData icon,
          List<Map<String, Object>> items, {required Color accent, required Color tint}) => Card(
        child: Container(
          decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(16)),
          child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: accent),
              const SizedBox(width: 8),
              Expanded(child: Text(title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ]),
            const SizedBox(height: 8),
            if (items.isEmpty) const Text('Belum ada data produksi.'),
            ...items.asMap().entries.map((entry) {
              final item = entry.value;
              final rate = item['rate'] as double;
              return ListTile(
                dense: true,
                leading: CircleAvatar(backgroundColor: accent, foregroundColor: Colors.white,
                  child: Text('${entry.key + 1}', style: const TextStyle(fontWeight: FontWeight.bold))),
                title: Text(item['line'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Output: ${item['output']} pcs • Defect: ${item['defects']} pcs'),
                trailing: Text('${rate.toStringAsFixed(2)}%',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: accent)),
              );
            }),
          ]),
        ),
        ),
      );

      final topDefectChartItems = top3.map((e) => <String, dynamic>{
        'label': e.key, 'value': e.value,
      }).toList();
      final highestChartItems = top3HighestLines.map((e) => <String, dynamic>{
        'label': e['line'], 'value': e['rate'],
      }).toList();
      final lowestChartItems = top3LowestLines.map((e) => <String, dynamic>{
        'label': e['line'], 'value': e['rate'],
      }).toList();

      return ListView(padding:const EdgeInsets.all(16),children:[
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff123B5D), Color(0xff176B87)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PRODUCTION OVERVIEW', style: TextStyle(color: Colors.white70,
              fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
            SizedBox(height: 6),
            Text('Garment Performance Dashboard', style: TextStyle(color: Colors.white,
              fontSize: 20, fontWeight: FontWeight.bold)),
            SizedBox(height: 4),
            Text('Monitoring produksi dan kualitas secara real-time',
              style: TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
        const SizedBox(height:16),
        Wrap(spacing:12,runSpacing:12,children:[
          _metric('Total Output',output,Icons.check_circle,accent:const Color(0xff15966A),tint:const Color(0xffE8F7F0)),
          _metric('Total Defect',defects,Icons.warning_amber,accent:const Color(0xffD64545),tint:const Color(0xffFDECEC)),
          _metric('Defect Rate',double.parse(pct.toStringAsFixed(2)),Icons.percent,suffix:'%',accent:const Color(0xffD98218),tint:const Color(0xffFFF4E5)),
          _metric('Data Masuk',docs.length,Icons.receipt_long,accent:const Color(0xff2878B8),tint:const Color(0xffEAF3FC)),
          _metric('Target Achievement',double.parse(achievement.toStringAsFixed(1)),Icons.flag,suffix:'%',accent:const Color(0xff176B87),tint:const Color(0xffE7F4F8)),
        ]),
        const SizedBox(height:12),
        Card(child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: qualityAlert ? const Color(0xffffeeee) : const Color(0xffeaf7f0),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: qualityAlert ? const Color(0xffD64545) : const Color(0xff15966A)),
          ),
          child: Row(children: [
            Icon(qualityAlert ? Icons.warning_amber_rounded : Icons.verified_rounded,
              color: qualityAlert ? const Color(0xffD64545) : const Color(0xff15966A), size: 30),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(qualityAlert ? 'PERINGATAN KUALITAS: DEFECT DI ATAS 3%' : 'KUALITAS SESUAI STANDAR',
                style: TextStyle(fontWeight: FontWeight.bold,
                  color: qualityAlert ? const Color(0xffB42332) : const Color(0xff13764F))),
              const SizedBox(height: 3),
              Text('Defect rate ${pct.toStringAsFixed(2)}% • Batas maksimal 3.00%',
                style: const TextStyle(fontSize: 12, color: Color(0xff526273))),
            ])),
          ]),
        )),
        const SizedBox(height:16),
        SizedBox(width:double.infinity, child: FilledButton.icon(
          onPressed: () => exportProductionExcel(context, docs,
            isAdmin: role != 'operator', assignedLine: line),
          icon: const Icon(Icons.download),
          label: const Text('DOWNLOAD LAPORAN EXCEL + DASHBOARD'),
        )),
        const SizedBox(height:20),
        _barRankingChart('OUTPUT PER INTERVAL 30 MENIT',
          slotOutputChart.map((e) => <String, dynamic>{
            'label': e.key, 'value': e.value,
          }).toList(),
          'label', 'value', const Color(0xff16845B), ' pcs'),
        const SizedBox(height:12),
        _barRankingChart('DEFECT PER INTERVAL 30 MENIT',
          slotDefectChart.map((e) => <String, dynamic>{
            'label': e.key, 'value': e.value,
          }).toList(),
          'label', 'value', const Color(0xffD64545), ' pcs'),
        const SizedBox(height:12),
        _barRankingChart('GRAFIK 3 DEFECT TERTINGGI', topDefectChartItems,
          'label', 'value', const Color(0xffD64545), ' pcs'),
        const SizedBox(height:12),
        _pieDefectChart(totals),
        const SizedBox(height:12),
        _barRankingChart('GRAFIK DEFECT BERDASARKAN BAGIAN GARMENT',
          (partTotals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value)))
            .map((e)=><String,dynamic>{'label':e.key,'value':e.value}).toList(),
          'label','value',const Color(0xff7C5CBF),' pcs'),
        const SizedBox(height:12),
        Card(child:Padding(
          padding:const EdgeInsets.all(16),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('TOP 3 DEFECT SETIAP BAGIAN GARMENT',
              style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
            const SizedBox(height:6),
            const Text('Rekap otomatis berdasarkan data input QC yang tersimpan.'),
            const SizedBox(height:10),
            ...['Collar','Sleeve','Body','Hemming','Cuff','Placket','Pocket','Waist Band']
              .map((part) {
                final defectMap=partDefectTotals[part] ?? <String,int>{};
                final ranked=defectMap.entries.toList()
                  ..sort((a,b)=>b.value.compareTo(a.value));
                final topPart=ranked.take(3).map((e)=><String,dynamic>{
                  'label':e.key,'value':e.value,
                }).toList();
                return Padding(
                  padding:const EdgeInsets.only(bottom:12),
                  child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text(part,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15)),
                    if(topPart.isEmpty)
                      const Padding(padding:EdgeInsets.symmetric(vertical:8),
                        child:Text('Belum ada data defect untuk bagian ini.',
                          style:TextStyle(color:Color(0xff64748B)))),
                    if(topPart.isNotEmpty)
                      _barRankingChart('3 DEFECT TERTINGGI - $part',topPart,
                        'label','value',const Color(0xff7C5CBF),' pcs'),
                  ]),
                );
              }),
          ]),
        )),

        if (role != 'operator') ...[
          const SizedBox(height:12),
          _barRankingChart('GRAFIK DEFECT RATE LINE 1–22', allLineDefectChart,
            'label', 'value', const Color(0xffC83D4D), '%'),
          const SizedBox(height:8),
          _barRankingChart('GRAFIK EFFICIENCY LINE 1–22', allLineEfficiencyChart,
            'label', 'value', const Color(0xff16845B), '%'),
          const SizedBox(height:8),
          lineRankingCard('TOP 3 LINE DEFECT TERTINGGI', Icons.trending_up, top3HighestLines,
            accent: const Color(0xffC83D4D), tint: const Color(0xfffff0f1)),
          const SizedBox(height:8),
          lineRankingCard('TOP 3 LINE DEFECT TERENDAH', Icons.trending_down, top3LowestLines,
            accent: const Color(0xff16845B), tint: const Color(0xffeaf7f0)),
          const SizedBox(height: 8),
          _barRankingChart('GRAFIK LINE DEFECT TERTINGGI', highestChartItems,
            'label', 'value', const Color(0xffC83D4D), '%'),
          const SizedBox(height: 8),
          _barRankingChart('GRAFIK LINE DEFECT TERENDAH', lowestChartItems,
            'label', 'value', const Color(0xff16845B), '%'),
        ],
        if (role != 'operator') ...[
          const SizedBox(height:12),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('STATUS PRODUKSI 22 LINE',
                style: TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
              const SizedBox(height:4),
              const Text('Pencapaian target dan kualitas setiap line',
                style: TextStyle(fontSize:12,color:Color(0xff64748B))),
              const SizedBox(height:12),
              ...List.generate(22, (i) {
                final lineName = 'Line ${i + 1}';
                final lineTarget = targetByGroup.entries
                    .where((entry) => entry.key.split('|')[2] == lineName)
                    .fold<int>(0, (sum, entry) => sum + entry.value);
                final lineOut = outputByLine[lineName] ?? 0;
                final lineData = linePerformance.where((item) => item['line'] == lineName).toList();
                final lineRate = lineData.isEmpty ? 0.0 : lineData.first['rate'] as double;
                final progress = lineTarget == 0 ? 0.0 : lineOut / lineTarget;
                final efficiency = lineTarget == 0 ? 0.0 : 100 * lineOut / lineTarget;
                final statusColor = lineTarget == 0 ? const Color(0xff94A3B8)
                    : progress >= 1 ? const Color(0xff15966A)
                    : progress >= 0.8 ? const Color(0xffD98218)
                    : const Color(0xffD64545);
                final statusText = lineTarget == 0 ? 'BELUM ADA TARGET'
                    : progress >= 1 ? 'TARGET TERCAPAI'
                    : progress >= 0.8 ? 'MENDEKATI TARGET' : 'DI BAWAH TARGET';
                return Padding(padding: const EdgeInsets.only(bottom:12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(lineName,
                        style: const TextStyle(fontWeight:FontWeight.w700))),
                      Text(statusText, style: TextStyle(fontSize:10,
                        fontWeight:FontWeight.bold,color:statusColor)),
                    ]),
                    const SizedBox(height:5),
                    ClipRRect(borderRadius:BorderRadius.circular(20),
                      child: LinearProgressIndicator(value:progress.clamp(0.0,1.0),
                        minHeight:9,backgroundColor:const Color(0xffE8EDF2),color:statusColor)),
                    const SizedBox(height:3),
                    Text('Output $lineOut / Target $lineTarget pcs  •  Efficiency ${efficiency.toStringAsFixed(2)}%  •  Defect rate ${lineRate.toStringAsFixed(2)}%',
                      style: const TextStyle(fontSize:11,color:Color(0xff64748B))),
                  ]));
              }),
            ]))),
        ],
        const SizedBox(height:12),
        Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('RINGKASAN PER LINE',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
            const SizedBox(height:8),
            ...(role == 'operator' ? <String>[line ?? ''] : List.generate(22,(i) => 'Line ${i+1}')).map((line) {
              final matching=docs.where((d)=>d.data()['line']==line);
              final qty=matching.fold<int>(0,(s,d)=>s+((d.data()['actualOutput'] as num?)??0).toInt());
              final def=matching.fold<int>(0,(s,d){
                final m=Map<String,dynamic>.from(d.data()['defects']??{});
                return s+m.values.fold<int>(0,(a,v)=>a+(v as num).toInt());
              });
              return ListTile(dense:true,title:Text(line),
                subtitle:Text('Output: $qty  •  Defect: $def'),
                trailing:Text(matching.length.toString()+' input'));
            })
          ]))),
      ]);
    });
  }
  Widget _barRankingChart(String title, List<Map<String, dynamic>> items,
      String labelKey, String valueKey, Color accent, String suffix) {
    final maxValue = items.fold<double>(0, (m, item) {
      final v = (item[valueKey] as num? ?? 0).toDouble();
      return v > m ? v : m;
    });
    return Card(child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        if (items.isEmpty) const Text('Belum ada data.'),
        ...items.map((item) {
          final value = (item[valueKey] as num? ?? 0).toDouble();
          final fraction = maxValue <= 0 ? 0.0 : value / maxValue;
          return Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(item[labelKey].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w600))),
                Text('${value.toStringAsFixed(suffix == '%' ? 2 : 0)}$suffix',
                  style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(value: fraction, minHeight: 12,
                  backgroundColor: accent.withOpacity(0.12), color: accent)),
            ]),
          );
        }),
      ]),
    ));
  }

  Widget _pieDefectChart(Map<String, int> totals) {
    final sorted = totals.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final shown = sorted.take(5).toList();
    final other = sorted.skip(5).fold<int>(0, (sum, e) => sum + e.value);
    if (other > 0) shown.add(MapEntry('Other', other));
    final colors = <Color>[
      const Color(0xffD64545), const Color(0xff2878B8),
      const Color(0xff15966A), const Color(0xffD98218),
      const Color(0xff7C5CBF), const Color(0xff64748B),
    ];
    final total = shown.fold<int>(0, (sum, e) => sum + e.value);
    return Card(child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('KOMPOSISI DEFECT', style: TextStyle(fontSize:16,fontWeight:FontWeight.bold)),
        const SizedBox(height:4),
        const Text('Persentase kontribusi setiap jenis defect', style:TextStyle(color:Color(0xff64748B),fontSize:12)),
        const SizedBox(height:14),
        if (total == 0) const Center(child: Padding(
          padding: EdgeInsets.all(24), child: Text('Belum ada data defect.')))
        else Row(crossAxisAlignment:CrossAxisAlignment.center, children: [
          SizedBox(width:150,height:150,child:CustomPaint(
            painter:_DefectPiePainter(values:shown.map((e)=>e.value.toDouble()).toList(),colors:colors),
            child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
              Text('$total',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold,color:Color(0xff123B5D))),
              const Text('TOTAL PCS',style:TextStyle(fontSize:9,color:Color(0xff64748B),fontWeight:FontWeight.w700)),
            ])),
          )),
          const SizedBox(width:14),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            ...shown.asMap().entries.map((entry) {
              final e=entry.value;
              final percent=total==0?0:100*e.value/total;
              return Padding(padding:const EdgeInsets.only(bottom:9),child:Row(children:[
                Container(width:10,height:10,decoration:BoxDecoration(
                  color:colors[entry.key%colors.length],borderRadius:BorderRadius.circular(3))),
                const SizedBox(width:7),
                Expanded(child:Text(e.key,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w600),maxLines:2,overflow:TextOverflow.ellipsis)),
                Text('${percent.toStringAsFixed(1)}%',style:const TextStyle(fontSize:11,fontWeight:FontWeight.bold)),
              ]));
            }),
          ])),
        ]),
      ]),
    ));
  }

  Widget _metric(String title,num value,IconData icon,{String suffix='',
    required Color accent, required Color tint})=>SizedBox(
    width:210,child:Card(child:Container(
      decoration:BoxDecoration(color:tint,borderRadius:BorderRadius.circular(16)),
      padding:const EdgeInsets.all(16),child:Column(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        CircleAvatar(backgroundColor:accent.withOpacity(0.13),
          child:Icon(icon,color:accent)),const SizedBox(height:10),
        Text(title,style:const TextStyle(color:Color(0xff526273),fontWeight:FontWeight.w600)),
        const SizedBox(height:4),
        Text('$value$suffix',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold,color:accent))
      ]))));
}


class _DefectPiePainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  _DefectPiePainter({required this.values,required this.colors});
  @override
  void paint(Canvas canvas, Size size) {
    final total=values.fold<double>(0,(a,b)=>a+b);
    if(total<=0)return;
    final center=Offset(size.width/2,size.height/2);
    final radius=size.shortestSide/2;
    final paint=Paint()..style=PaintingStyle.stroke..strokeWidth=22..strokeCap=StrokeCap.butt;
    var start=-math.pi/2;
    for(var i=0;i<values.length;i++){
      final sweep=2*math.pi*values[i]/total;
      paint.color=colors[i%colors.length];
      canvas.drawArc(Rect.fromCircle(center:center,radius:radius-12),start,sweep,false,paint);
      start+=sweep;
    }
  }
  @override
  bool shouldRepaint(covariant _DefectPiePainter oldDelegate) =>
    oldDelegate.values!=values || oldDelegate.colors!=colors;
}

class ProductionFormPage extends StatefulWidget {
  final Map<String,dynamic> profile;
  const ProductionFormPage({super.key, required this.profile});
  @override
  State<ProductionFormPage> createState()=>_ProductionFormPageState();
}
class _ProductionFormPageState extends State<ProductionFormPage> {
  final form=GlobalKey<FormState>();
  final style=TextEditingController(), target=TextEditingController(), output=TextEditingController();
  final garmentParts=['Collar','Sleeve','Body','Hemming','Cuff','Placket','Pocket','Waist Band'];
  final defectNames=['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Oil Stain','Dirty','Uneven Stitch','Puckering','Hole','Shading','Pleat','Bubbling','Hi-Low','Poor Shape','Unbalanced Stitch','Raw Edge','Twisting','Measurement Defect','Other'];
  final partDefectMap=<String,List<String>>{
    'Collar':['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Uneven Stitch','Puckering','Shading','Dirty','Oil Stain','Poor Shape','Twisting','Measurement Defect'],
    'Sleeve':['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Uneven Stitch','Puckering','Hole','Shading','Pleat','Dirty','Oil Stain','Twisting','Measurement Defect','Poor Shape'],
    'Body':['Hole','Shading','Oil Stain','Dirty','Puckering','Pleat','Bubbling','Hi-Low','Poor Shape','Uneven Stitch','Broken Stitch','Skip Stitch','Measurement Defect','Twisting'],
    'Hemming':['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Uneven Stitch','Raw Edge','Puckering','Twisting','Measurement Defect','Dirty'],
    'Cuff':['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Uneven Stitch','Puckering','Shading','Dirty','Oil Stain','Poor Shape','Twisting','Measurement Defect'],
    'Placket':['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Uneven Stitch','Puckering','Pleat','Poor Shape','Twisting','Measurement Defect','Dirty'],
    'Pocket':['Broken Stitch','Skip Stitch','Open Seam','Uneven Stitch','Puckering','Pleat','Poor Shape','Measurement Defect','Dirty','Oil Stain','Shading'],
    'Waist Band':['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Uneven Stitch','Puckering','Pleat','Twisting','Poor Shape','Measurement Defect','Shading'],
  };
  List<String> get currentDefectNames => partDefectMap[garmentPart] ?? defectNames;
  final defectCtrls=<String,TextEditingController>{};
  String garmentPart='Collar';
  String line='Line 1', shift='A';
  String timeSlot = '';
  List<String> get timeSlots => List.generate(48, (i) {
    final start = i * 30;
    final end = start + 30;
    String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
    return '${clock(start)} - ${clock(end)}';
  });
  String _currentTimeSlot() {
    final now = DateTime.now();
    final start = now.hour * 60 + (now.minute < 30 ? 0 : 30);
    String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
    return '${clock(start)} - ${clock(start + 30)}';
  }
  bool get isOperator => (widget.profile['role'] as String? ?? 'operator') == 'operator';
  String get assignedLine => widget.profile['line'] as String? ?? 'Line 1';
  @override void didChangeDependencies() { super.didChangeDependencies(); if(isOperator) line=assignedLine; }
  DateTime date=DateTime.now();
  bool saving=false;
  @override void initState(){
    super.initState();
    timeSlot = _currentTimeSlot();
    for(final n in defectNames){
      final controller = TextEditingController(text:'0');
      controller.addListener(_refreshSummary);
      defectCtrls[n]=controller;
    }
    output.addListener(_refreshSummary);
  }
  void _refreshSummary() { if (mounted) setState(() {}); }
  @override void dispose(){style.dispose();target.dispose();output.dispose();for(final c in defectCtrls.values){c.dispose();}super.dispose();}
  int val(TextEditingController c)=>int.tryParse(c.text.trim())??0;
  Widget _liveSummary() {
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final stream = FirebaseFirestore.instance.collection('production_entries')
      .where('date', isEqualTo: dateKey)
      .where('line', isEqualTo: line)
      .where('shift', isEqualTo: shift).snapshots();
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        var accumulatedOutput = 0;
        var accumulatedDefects = 0;
        if (snapshot.hasData) {
          for (final doc in snapshot.data!.docs) {
            final data = doc.data();
            if ((data['style'] ?? '').toString().trim() != style.text.trim()) continue;
            accumulatedOutput += (data['actualOutput'] as num? ?? 0).toInt();
            final savedDefects = Map<String,dynamic>.from(data['defects'] ?? {});
            accumulatedDefects += savedDefects.values.fold<int>(
              0, (sum, value) => sum + (value as num? ?? 0).toInt());
          }
        }
        final currentOutput = val(output);
        final currentDefects = currentDefectNames.fold<int>(
          0, (sum, name) => sum + val(defectCtrls[name]!));
        final totalOutput = accumulatedOutput + currentOutput;
        final totalDefects = accumulatedDefects + currentDefects;
        final rate = totalOutput + totalDefects == 0
          ? 0.0 : 100 * totalDefects / (totalOutput + totalDefects);
        return Card(child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xffEAF3FC), Color(0xffE8F7F0)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.analytics, color: Color(0xff123B5D)),
              SizedBox(width: 8),
              Expanded(child: Text('AKUMULASI PRODUKSI & DEFECT',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold,
                  color: Color(0xff123B5D)))),
            ]),
            const SizedBox(height: 4),
            const Text('Tanggal, line, shift, dan style yang sama',
              style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: [
              _summaryTile('Total Output', '$totalOutput pcs', const Color(0xff15966A)),
              _summaryTile('Total Defect', '$totalDefects pcs', const Color(0xffD64545)),
              _summaryTile('Defect Percentage', '${rate.toStringAsFixed(2)}%', const Color(0xffD98218)),
            ]),
            if (snapshot.hasError)
              const Padding(padding: EdgeInsets.only(top:8),
                child: Text('Data akumulasi sebelumnya belum dapat dimuat.',
                  style: TextStyle(color: Colors.red, fontSize: 12))),
          ]),
        ));
      },
    );
  }

  Widget _summaryTile(String label, String value, Color accent) => Container(
    constraints: const BoxConstraints(minWidth: 130),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: Colors.white,
      borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 11, color: Color(0xff526273))),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: accent)),
    ]),
  );

  Future<void> save() async {
    if(!form.currentState!.validate()) return;
    setState(()=>saving=true);
    try {
      final keepStyle=style.text.trim();
      final keepTarget=target.text.trim();
      final keepDate=date;
      final keepLine=line;
      final keepShift=shift;
      final keepTimeSlot=timeSlot;
      final savedOutput=val(output);
      final defects=<String,int>{for(final name in currentDefectNames)
        if(val(defectCtrls[name]!)>0) name:val(defectCtrls[name]!)};
      await FirebaseFirestore.instance.collection('production_entries').add({
        'date':DateFormat('yyyy-MM-dd').format(keepDate),'shift':keepShift,'line':keepLine,
        'style':keepStyle,'target':int.parse(keepTarget),'actualOutput':savedOutput,
        'timeSlot':keepTimeSlot,
        'garmentPart':garmentPart,'defects':defects,'createdAt':FieldValue.serverTimestamp(),
        'createdBy':FirebaseAuth.instance.currentUser?.uid,
      });
      if(mounted){
        style.text=keepStyle;
        target.text=keepTarget;
        date=keepDate;
        line=keepLine;
        shift=keepShift;
        timeSlot=_currentTimeSlot();
        output.clear();
        for(final c in defectCtrls.values){c.text='0';}
        setState((){});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Data produksi berhasil disimpan; style dan target tetap tersimpan')));
      }
    } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Gagal menyimpan: $e')));}
    finally{if(mounted)setState(()=>saving=false);}
  }
  String? requiredText(String? s)=>s==null||s.trim().isEmpty?'Wajib diisi':null;
  String? numberText(String? s) {
    final n = int.tryParse((s ?? '').trim());
    return n == null || n < 0 ? 'Masukkan angka 0 atau lebih' : null;
  }
  @override
  Widget build(BuildContext context)=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:850),
    child:Form(key:form,child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('INPUT HASIL PRODUKSI',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      const SizedBox(height:12),
      Wrap(spacing:12,runSpacing:8,children:[
        SizedBox(width:220,child:InputDecorator(decoration:const InputDecoration(labelText:'Tanggal',border:OutlineInputBorder()),
          child:InkWell(onTap:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(2020),lastDate:DateTime(2035));if(d!=null)setState(()=>date=d);},
            child:Text(DateFormat('dd-MM-yyyy').format(date))))),
        SizedBox(width:160,child:DropdownButtonFormField<String>(value:isOperator?assignedLine:line,decoration:const InputDecoration(labelText:'Line Produksi',border:OutlineInputBorder()),
          items:(isOperator?[assignedLine]:List.generate(22,(i)=>'Line ${i+1}')).map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
          onChanged:isOperator?null:(v)=>setState(()=>line=v!))),
        SizedBox(width:130,child:DropdownButtonFormField<String>(value:shift,decoration:const InputDecoration(labelText:'Shift',border:OutlineInputBorder()),
          items:['A','B','C'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)=>setState(()=>shift=v!))),
        SizedBox(width:190,child:DropdownButtonFormField<String>(value:timeSlot,
          decoration:const InputDecoration(labelText:'Interval 30 Menit',border:OutlineInputBorder(),prefixIcon:Icon(Icons.schedule)),
          items:timeSlots.map((slot)=>DropdownMenuItem(value:slot,child:Text(slot))).toList(),
          onChanged:(v)=>setState(()=>timeSlot=v ?? timeSlot))),
      ]),
      const SizedBox(height:12),
      TextFormField(controller:style,decoration:const InputDecoration(labelText:'Nama Style',border:OutlineInputBorder()),validator:requiredText),
      const SizedBox(height:12),
      Wrap(spacing:12,runSpacing:12,children:[
        SizedBox(width:220,child:TextFormField(controller:target,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Target Produksi',border:OutlineInputBorder()),validator:numberText)),
        SizedBox(width:220,child:TextFormField(controller:output,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Actual Output',border:OutlineInputBorder()),validator:numberText)),
      ]),
      const SizedBox(height:18),
      const Text('PILIH BAGIAN GARMENT',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      DropdownButtonFormField<String>(
        value:garmentPart,
        decoration:const InputDecoration(labelText:'Posisi / Bagian Garment',border:OutlineInputBorder(),
          prefixIcon:Icon(Icons.checkroom)),
        items:garmentParts.map((part)=>DropdownMenuItem(value:part,child:Text(part))).toList(),
        onChanged:(value){
          setState((){
            garmentPart=value ?? garmentPart;
            // Kosongkan angka bagian sebelumnya agar satu record tidak tercampur antarbagian.
            for(final controller in defectCtrls.values){controller.text='0';}
          });
        },
      ),
      const SizedBox(height:12),
      Text('JENIS DEFECT PADA $garmentPart (PCS)',
        style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      ...currentDefectNames.map((n)=>Padding(padding:const EdgeInsets.only(bottom:9),child:TextFormField(
        controller:defectCtrls[n],keyboardType:TextInputType.number,
        decoration:InputDecoration(labelText:'$garmentPart - $n',
          border:const OutlineInputBorder(),contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:12)),
        validator:numberText))),
      const SizedBox(height:16),
      _liveSummary(),
      const SizedBox(height:16),FilledButton.icon(onPressed:saving?null:save,
        icon:const Icon(Icons.save),label:Text(saving?'MENYIMPAN...':'SIMPAN DATA'))
    ]))));
}

class QcActionPage extends StatefulWidget {
  final Map<String,dynamic> profile;
  const QcActionPage({super.key,required this.profile});
  @override
  State<QcActionPage> createState()=>_QcActionPageState();
}

class _QcActionPageState extends State<QcActionPage> {
  final style=TextEditingController();
  final qty=TextEditingController(text:'1');
  final rootCause=TextEditingController();
  final action=TextEditingController();
  final pic=TextEditingController();
  final picker=ImagePicker();
  final List<XFile> photos=[];
  final parts=['Collar','Sleeve','Body','Hemming','Cuff','Placket','Pocket','Waist Band'];
  final defects=['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Oil Stain','Dirty',
    'Uneven Stitch','Puckering','Hole','Shading','Pleat','Bubbling','Hi-Low','Poor Shape',
    'Unbalanced Stitch','Raw Edge','Twisting','Measurement Defect','Other'];
  String line='Line 1',part='Collar',selectedDefect='Broken Stitch';
  DateTime dueDate=DateTime.now().add(const Duration(days:1));
  bool saving=false,uploading=false;

  @override
  void dispose(){
    style.dispose();qty.dispose();rootCause.dispose();action.dispose();pic.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? photo=await picker.pickImage(
        source:source,imageQuality:75,maxWidth:1600,maxHeight:1600);
      if(photo!=null && mounted) setState(()=>photos.add(photo));
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text('Tidak dapat mengambil foto: $e')));
    }
  }

  static const String _photoWorkerUrl =
      'https://garment-qc-photo-upload.wahyukurniady6.workers.dev';

  Future<Map<String,dynamic>> _getImageKitAuth() async {
    final user=FirebaseAuth.instance.currentUser;
    if(user==null) throw Exception('Sesi login sudah berakhir. Silakan login kembali.');
    final idToken=await user.getIdToken();
    final response=await http.post(
      Uri.parse('$_photoWorkerUrl/auth'),
      headers:{'Authorization':'Bearer $idToken','Content-Type':'application/json'},
      body:jsonEncode({'purpose':'qc_evidence'}),
    ).timeout(const Duration(seconds:25));
    if(response.statusCode!=200) {
      throw Exception('Worker autentikasi gagal (${response.statusCode}): ${response.body}');
    }
    return jsonDecode(response.body) as Map<String,dynamic>;
  }

  Future<List<Map<String,String>>> _uploadPhotos(String qcId) async {
    final uploaded=<Map<String,String>>[];
    for(var i=0;i<photos.length;i++){
      final file=photos[i];
      final auth=await _getImageKitAuth();
      final request=http.MultipartRequest(
        'POST',Uri.parse('https://upload.imagekit.io/api/v1/files/upload'));
      request.fields.addAll({
        'fileName':'${qcId}_${DateTime.now().millisecondsSinceEpoch}_${i+1}.jpg',
        'publicKey':auth['publicKey'].toString(),
        'signature':auth['signature'].toString(),
        'expire':auth['expire'].toString(),
        'token':auth['token'].toString(),
        'folder':'/qc_evidence/$qcId',
        'useUniqueFileName':'true',
      });
      request.files.add(http.MultipartFile.fromBytes(
        'file',await file.readAsBytes(),filename:file.name));
      final streamed=await request.send().timeout(const Duration(minutes:2));
      final response=await http.Response.fromStream(streamed);
      if(response.statusCode<200 || response.statusCode>=300) {
        throw Exception('ImageKit upload gagal (${response.statusCode}): ${response.body}');
      }
      final result=jsonDecode(response.body) as Map<String,dynamic>;
      final url=(result['url']??'').toString();
      if(url.isEmpty) throw Exception('ImageKit tidak mengembalikan URL foto.');
      uploaded.add({
        'url':url,
        'path':(result['filePath']??'').toString(),
        'fileId':(result['fileId']??'').toString(),
      });
    }
    return uploaded;
  }

  Future<void> _save() async {
    final count=int.tryParse(qty.text.trim());
    if(style.text.trim().isEmpty || rootCause.text.trim().isEmpty ||
      action.text.trim().isEmpty || pic.text.trim().isEmpty || count==null || count<1){
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('Lengkapi Style, jumlah defect, penyebab, tindakan, dan PIC.')));
      return;
    }
    if(photos.isEmpty){
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('Ambil minimal satu foto bukti defect sebelum menyimpan.')));
      return;
    }
    setState(()=>saving=true);
    try{
      final doc=FirebaseFirestore.instance.collection('qc_actions').doc();
      await doc.set({
        'line':widget.profile['role']=='operator'?(widget.profile['line']??line):line,
        'style':style.text.trim(),'garmentPart':part,'defectType':selectedDefect,
        'defectQty':count,'rootCause':rootCause.text.trim(),
        'correctiveAction':action.text.trim(),'pic':pic.text.trim(),
        'dueDate':'${dueDate.year.toString().padLeft(4,'0')}-${dueDate.month.toString().padLeft(2,'0')}-${dueDate.day.toString().padLeft(2,'0')}',
        'status':'Open','photoStatus':'Uploading','photoEvidence':<Map<String,String>>[],
        'createdAt':FieldValue.serverTimestamp(),
        'createdBy':FirebaseAuth.instance.currentUser?.email??'unknown',
      });
      setState(()=>uploading=true);
      final evidence=await _uploadPhotos(doc.id);
      await doc.update({'photoEvidence':evidence,'photoStatus':'Uploaded',
        'photoUploadedAt':FieldValue.serverTimestamp()});
      photos.clear();style.clear();qty.text='1';rootCause.clear();action.clear();pic.clear();
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('Temuan QC dan foto bukti berhasil diunggah.')));
    }catch(e){
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text('Penyimpanan/upload belum berhasil: $e. Periksa koneksi, Worker, dan konfigurasi ImageKit.')));
    }finally{if(mounted)setState(()=>{saving=false,uploading=false});}
  }

  Future<void> _changeStatus(String id,String value) async {
    try{
      await FirebaseFirestore.instance.collection('qc_actions').doc(id).update({
        'status':value,'updatedAt':FieldValue.serverTimestamp(),
        'updatedBy':FirebaseAuth.instance.currentUser?.email??'unknown',
      });
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text('Gagal memperbarui status: $e')));
    }
  }

  Widget _photoGallery(List<dynamic> evidence) {
    if(evidence.isEmpty)return const Text('Belum ada foto bukti.');
    return Wrap(spacing:8,runSpacing:8,children:evidence.map((item){
      final url=(item is Map ? item['url'] : null)?.toString()??'';
      if(url.isEmpty)return const SizedBox.shrink();
      return InkWell(onTap:()=>showDialog(context:context,builder:(c)=>Dialog(
        child:InteractiveViewer(child:Image.network(url,fit:BoxFit.contain,
          errorBuilder:(c,e,st)=>const Padding(padding:EdgeInsets.all(20),child:Text('Foto tidak dapat dimuat.')))))),
        child:ClipRRect(borderRadius:BorderRadius.circular(8),child:Image.network(url,
          width:88,height:88,fit:BoxFit.cover,
          errorBuilder:(c,e,st)=>Container(width:88,height:88,color:Colors.black12,
            child:const Icon(Icons.broken_image)))));
    }).toList());
  }

  @override
  Widget build(BuildContext context){
    final isOperator=(widget.profile['role'] as String? ?? 'operator')=='operator';
    final assigned=(widget.profile['line']??'Line 1').toString();
    Query<Map<String,dynamic>> query=FirebaseFirestore.instance.collection('qc_actions');
    if(isOperator) query=query.where('line',isEqualTo:assigned);
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream:query.orderBy('createdAt',descending:true).limit(200).snapshots(),
      builder:(context,snap){
        if(snap.hasError)return Center(child:Text('Gagal memuat QC Action: ${snap.error}'));
        if(!snap.hasData)return const Center(child:CircularProgressIndicator());
        final docs=snap.data!.docs;
        final open=docs.where((d)=>(d.data()['status']??'Open')!='Closed').length;
        return ListView(padding:const EdgeInsets.all(12),children:[
          Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
            crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('QC INSPECTION & CORRECTIVE ACTION',
                style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
              const SizedBox(height:6),
              Text('Open / In Progress: $open    |    Closed: ${docs.length-open}'),
              const Divider(height:24),
              const Text('BUAT TEMUAN QC',style:TextStyle(fontWeight:FontWeight.bold)),
              const SizedBox(height:10),
              if(!isOperator) DropdownButtonFormField<String>(
                value:line,decoration:const InputDecoration(labelText:'Production Line'),
                items:List.generate(22,(i)=>'Line ${i+1}').map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
                onChanged:(v)=>setState(()=>line=v??line)),
              if(isOperator) InputDecorator(decoration:const InputDecoration(labelText:'Production Line'),
                child:Text(assigned)),
              TextField(controller:style,decoration:const InputDecoration(labelText:'Style Name')),
              DropdownButtonFormField<String>(value:part,decoration:const InputDecoration(labelText:'Garment Part'),
                items:parts.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
                onChanged:(v)=>setState(()=>part=v??part)),
              DropdownButtonFormField<String>(value:selectedDefect,decoration:const InputDecoration(labelText:'Defect Type'),
                items:defects.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
                onChanged:(v)=>setState(()=>selectedDefect=v??selectedDefect)),
              TextField(controller:qty,keyboardType:TextInputType.number,
                decoration:const InputDecoration(labelText:'Jumlah defect')),
              TextField(controller:rootCause,maxLines:2,
                decoration:const InputDecoration(labelText:'Root Cause / Penyebab')),
              TextField(controller:action,maxLines:2,
                decoration:const InputDecoration(labelText:'Corrective Action / Tindakan Perbaikan')),
              TextField(controller:pic,decoration:const InputDecoration(labelText:'PIC / Penanggung Jawab')),
              const SizedBox(height:12),
              const Text('FOTO BUKTI DEFECT',style:TextStyle(fontWeight:FontWeight.bold)),
              const SizedBox(height:6),
              Wrap(spacing:8,children:[
                OutlinedButton.icon(onPressed:saving?null:()=>_pickPhoto(ImageSource.camera),
                  icon:const Icon(Icons.camera_alt),label:const Text('Ambil Foto')),
                OutlinedButton.icon(onPressed:saving?null:()=>_pickPhoto(ImageSource.gallery),
                  icon:const Icon(Icons.photo_library),label:const Text('Galeri')),
              ]),
              if(photos.isNotEmpty)Wrap(spacing:8,runSpacing:8,children:List.generate(photos.length,(i)=>
                Stack(children:[
                  ClipRRect(borderRadius:BorderRadius.circular(8),child:Image.file(File(photos[i].path),
                    width:82,height:82,fit:BoxFit.cover)),
                  Positioned(right:0,top:0,child:IconButton(
                    onPressed:saving?null:()=>setState(()=>photos.removeAt(i)),
                    icon:const Icon(Icons.cancel,color:Colors.red))),
                ]))),
              const SizedBox(height:8),
              OutlinedButton.icon(
                icon:const Icon(Icons.calendar_today),
                label:Text('Target penyelesaian: ${dueDate.day.toString().padLeft(2,'0')}-${dueDate.month.toString().padLeft(2,'0')}-${dueDate.year}'),
                onPressed:()async{
                  final d=await showDatePicker(context:context,initialDate:dueDate,
                    firstDate:DateTime.now().subtract(const Duration(days:365)),
                    lastDate:DateTime.now().add(const Duration(days:3650)));
                  if(d!=null)setState(()=>dueDate=d);
                }),
              const SizedBox(height:10),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:saving?null:_save,icon:uploading?const SizedBox(
                  width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):
                  const Icon(Icons.cloud_upload),
                label:Text(uploading?'Mengunggah foto...':saving?'Menyimpan...':'Simpan Temuan QC + Foto'))),
            ]))),
          const Padding(padding:EdgeInsets.fromLTRB(4,12,4,8),
            child:Text('DAFTAR TEMUAN & TINDAKAN PERBAIKAN',
              style:TextStyle(fontSize:17,fontWeight:FontWeight.bold))),
          if(docs.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(16),
            child:Text('Belum ada temuan QC.'))),
          ...docs.map((doc){
            final d=doc.data();final current=(d['status']??'Open').toString();
            final color=current=='Closed'?const Color(0xff16834a):
              current=='In Progress'?const Color(0xffb7791f):const Color(0xffc0392b);
            final evidence=(d['photoEvidence'] as List?)??const [];
            return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[Expanded(child:Text('${d['line']} • ${d['style']}',
                  style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))),
                  Chip(label:Text(current),backgroundColor:color.withOpacity(.12),
                    labelStyle:TextStyle(color:color,fontWeight:FontWeight.bold))]),
                Text('${d['garmentPart']} • ${d['defectType']} • Qty ${d['defectQty']}'),
                const SizedBox(height:8),
                _photoGallery(evidence),
                const SizedBox(height:4),
                Text('Penyebab: ${d['rootCause']}'),
                Text('Tindakan: ${d['correctiveAction']}'),
                Text('PIC: ${d['pic']} • Due: ${d['dueDate']}'),
                if(current!='Closed')Align(alignment:Alignment.centerRight,child:Wrap(spacing:6,children:[
                  if(current=='Open')TextButton(
                    onPressed:()=>_changeStatus(doc.id,'In Progress'),
                    child:const Text('Mulai Perbaikan')),
                  FilledButton.tonal(onPressed:()=>_changeStatus(doc.id,'Closed'),
                    child:const Text('Tutup Temuan')),
                ])),
              ])));
          }),
        ]);
      });
  }
}

class HistoryPage extends StatelessWidget {
  final Map<String,dynamic> profile;
  const HistoryPage({super.key, required this.profile});
  @override
  Widget build(BuildContext context) {
    Query<Map<String,dynamic>> query = FirebaseFirestore.instance.collection('production_entries');
    if ((profile['role'] as String? ?? 'operator') == 'operator') {
      query = query.where('line', isEqualTo: profile['line']);
    }
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream:query.orderBy('createdAt',descending:true).limit(200).snapshots(),
    builder:(context,snap){
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      if(snap.hasError)return Center(child:Text('Error: ${snap.error}'));
      final docs=snap.data!.docs;
      if(docs.isEmpty)return const Center(child:Text('Belum ada riwayat input.'));
      return ListView.builder(padding:const EdgeInsets.all(12),itemCount:docs.length,itemBuilder:(c,i){
        final d=docs[i].data();
        final defects=Map<String,dynamic>.from(d['defects']??{});
        final total=defects.values.fold<int>(0,(a,v)=>a+(v as num).toInt());
        return Card(child:ListTile(title:Text('${d['line']} • ${d['style']}'),
          subtitle:Text('${d['date']} | Shift ${d['shift']} | ${d['timeSlot'] ?? 'Waktu belum dicatat'} | Bagian ${d['garmentPart'] ?? 'Belum ditentukan'} | Output ${d['actualOutput']} | Defect $total'),
          trailing:const Icon(Icons.chevron_right)));
      });
    });
  }
}


String _excelColumnName(int column) {
  var n = column;
  var result = '';
  while (n > 0) {
    final remainder = (n - 1) % 26;
    result = String.fromCharCode(65 + remainder) + result;
    n = (n - 1) ~/ 26;
  }
  return result;
}

Future<void> exportProductionExcel(
  BuildContext context,
  List<QueryDocumentSnapshot<Map<String, dynamic>>> documents, {
  required bool isAdmin,
  String? assignedLine,
}) async {
  DateTime? startDate;
  DateTime? endDate;
  final range = await showDateRangePicker(
    context: context,
    firstDate: DateTime(2020),
    lastDate: DateTime(2035),
    helpText: 'Pilih periode laporan (Batal = semua tanggal)',
  );
  if (range != null) {
    startDate = DateTime(range.start.year, range.start.month, range.start.day);
    endDate = DateTime(range.end.year, range.end.month, range.end.day, 23, 59, 59);
  }

  String? selectedLine = assignedLine;
  if (isAdmin) {
    selectedLine = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Pilih Line untuk Excel'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, '__ALL__'),
            child: const Text('Semua Line (1–22)'),
          ),
          ...List.generate(22, (i) => SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'Line ${i + 1}'),
            child: Text('Line ${i + 1}'),
          )),
        ],
      ),
    );
    if (selectedLine == null) return;
  }

  final rows = <Map<String, dynamic>>[];
  for (final doc in documents) {
    final data = doc.data();
    final dateText = (data['date'] ?? '').toString();
    DateTime? parsedDate = DateTime.tryParse(dateText);
    if (startDate != null && parsedDate != null && parsedDate.isBefore(startDate)) continue;
    if (endDate != null && parsedDate != null && parsedDate.isAfter(endDate)) continue;
    if (selectedLine != null && selectedLine != '__ALL__' && data['line'] != selectedLine) continue;
    rows.add(data);
  }
  if (rows.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data pada filter yang dipilih.')),
      );
    }
    return;
  }

  try {
    final workbook = xls.Workbook();
    final production = workbook.worksheets[0];
    production.name = 'Production Data';
    final headers = <String>[
      'Tanggal', 'Line', 'Shift', 'Style', 'Garment Part', 'Target', 'Actual Output',
      'Total Defect', 'Defect Rate (%)', 'Broken Stitch', 'Skip Stitch',
      'Run Off Stitch', 'Open Seam', 'Oil Stain', 'Dirty',
      'Uneven Stitch', 'Puckering', 'Other', 'Hole', 'Shading', 'Pleat',
      'Bubbling', 'Hi-Low', 'Poor Shape', 'Unbalanced Stitch', 'Raw Edge',
      'Twisting', 'Measurement Defect'
    ];
    for (var c = 0; c < headers.length; c++) {
      production.getRangeByIndex(1, c + 1).setText(headers[c]);
    }
    final defectNames = [
      'Broken Stitch', 'Skip Stitch', 'Run Off Stitch', 'Open Seam',
      'Oil Stain', 'Dirty', 'Uneven Stitch', 'Puckering', 'Other',
      'Hole', 'Shading', 'Pleat', 'Bubbling', 'Hi-Low', 'Poor Shape',
      'Unbalanced Stitch', 'Raw Edge', 'Twisting', 'Measurement Defect'
    ];
    final lineOutput = <String, int>{};
    final lineDefects = <String, int>{};
    final defectTotals = <String, int>{for (final n in defectNames) n: 0};
    var totalOutput = 0;
    var totalDefects = 0;

    for (var i = 0; i < rows.length; i++) {
      final d = rows[i];
      final defectMap = Map<String, dynamic>.from(d['defects'] ?? {});
      final qtyByType = <String, int>{
        for (final n in defectNames) n: ((defectMap[n] as num?) ?? 0).toInt()
      };
      final out = ((d['actualOutput'] as num?) ?? 0).toInt();
      final defect = qtyByType.values.fold<int>(0, (a, b) => a + b);
      final lineName = (d['line'] ?? 'Unknown').toString();
      totalOutput += out;
      totalDefects += defect;
      lineOutput[lineName] = (lineOutput[lineName] ?? 0) + out;
      lineDefects[lineName] = (lineDefects[lineName] ?? 0) + defect;
      for (final n in defectNames) {
        defectTotals[n] = (defectTotals[n] ?? 0) + qtyByType[n]!;
      }
      final excelRow = i + 2;
      final values = <Object?>[
        d['date'] ?? '', lineName, d['shift'] ?? '', d['style'] ?? '',
        d['garmentPart'] ?? 'Belum ditentukan',
        ((d['target'] as num?) ?? 0).toInt(), out, defect,
        out + defect == 0 ? 0 : (100 * defect / (out + defect)),
        ...defectNames.map((n) => qtyByType[n]),
      ];
      for (var c = 0; c < values.length; c++) {
        final cell = production.getRangeByIndex(excelRow, c + 1);
        final value = values[c];
        if (value is num) {
          cell.setNumber(value.toDouble());
        } else {
          cell.setText(value?.toString() ?? '');
        }
      }
    }

    final headerStyle = workbook.styles.add('HeaderStyle');
    headerStyle.bold = true;
    headerStyle.backColor = '#145A72';
    headerStyle.fontColor = '#FFFFFF';
    headerStyle.hAlign = xls.HAlignType.center;
    production.getRangeByIndex(1, 1, 1, headers.length).cellStyle = headerStyle;
    production.getRangeByIndex(1, 1, rows.length + 1, headers.length).autoFitColumns();

    final defectSheet = workbook.worksheets.addWithName('Defect Analysis');
    defectSheet.getRangeByName('A1').setText('Jenis Defect');
    defectSheet.getRangeByName('B1').setText('Total PCS');
    var defectRow = 2;
    final sortedDefects = defectTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final entry in sortedDefects) {
      defectSheet.getRangeByIndex(defectRow, 1).setText(entry.key);
      defectSheet.getRangeByIndex(defectRow, 2).setNumber(entry.value.toDouble());
      defectRow++;
    }
    defectSheet.getRangeByIndex(1, 1, 1, 2).cellStyle = headerStyle;
    defectSheet.getRangeByIndex(1, 1, defectRow, 2).autoFitColumns();

    final lineSheet = workbook.worksheets.addWithName('Line Summary');
    final lineHeaders = ['Line', 'Total Output', 'Total Defect', 'Defect Rate (%)'];
    for (var c = 0; c < lineHeaders.length; c++) {
      lineSheet.getRangeByIndex(1, c + 1).setText(lineHeaders[c]);
    }
    final lines = List.generate(22, (i) => 'Line ${i + 1}');
    for (var i = 0; i < lines.length; i++) {
      final name = lines[i];
      final out = lineOutput[name] ?? 0;
      final def = lineDefects[name] ?? 0;
      final r = i + 2;
      lineSheet.getRangeByIndex(r, 1).setText(name);
      lineSheet.getRangeByIndex(r, 2).setNumber(out.toDouble());
      lineSheet.getRangeByIndex(r, 3).setNumber(def.toDouble());
      lineSheet.getRangeByIndex(r, 4).setNumber(
        out + def == 0 ? 0 : 100 * def / (out + def));
    }
    lineSheet.getRangeByIndex(1, 1, 1, 4).cellStyle = headerStyle;
    lineSheet.getRangeByIndex(1, 1, 23, 4).autoFitColumns();

    final dashboard = workbook.worksheets.addWithName('Dashboard');
    dashboard.getRangeByName('A1').setText('GARMENT PRODUCTION MONITORING');
    dashboard.getRangeByName('A2').setText('Periode');
    dashboard.getRangeByName('B2').setText(startDate == null
      ? 'Semua tanggal'
      : '${DateFormat('dd/MM/yyyy').format(startDate)} - ${DateFormat('dd/MM/yyyy').format(endDate!)}');

    // Interactive line selector. Changing B3 recalculates the KPI and defect chart.
    dashboard.getRangeByName('A3').setText('Pilih Line');
    dashboard.getRangeByName('B3').setText('All Lines');
    final lineOptions = <String>['All Lines', ...lines];
    dashboard.getRangeByName('B3').dataValidation.listOfValues = lineOptions;
    dashboard.getRangeByName('B3').cellStyle.backColor = '#FFF2CC';
    dashboard.getRangeByName('B3').cellStyle.bold = true;

    dashboard.getRangeByName('A5').setText('KPI');
    dashboard.getRangeByName('B5').setText('Value');
    dashboard.getRangeByName('A6').setText('Total Output');
    dashboard.getRangeByName('A7').setText('Total Defect');
    dashboard.getRangeByName('A8').setText('Defect Rate (%)');
    final lineCriteria = 'IF(\$B\$3="All Lines","*",\$B\$3)';
    dashboard.getRangeByName('B6').setFormula(
      '=IF(\$B\$3="All Lines",SUM(\'Production Data\'!\$G\$2:\$G\${rows.length + 1}),SUMIF(\'Production Data\'!\$B\$2:\$B\${rows.length + 1},\$B\$3,\'Production Data\'!\$G\$2:\$G\${rows.length + 1}))');
    dashboard.getRangeByName('B7').setFormula(
      '=IF(\$B\$3="All Lines",SUM(\'Production Data\'!\$H\$2:\$H\${rows.length + 1}),SUMIF(\'Production Data\'!\$B\$2:\$B\${rows.length + 1},\$B\$3,\'Production Data\'!\$H\$2:\$H\${rows.length + 1}))');
    dashboard.getRangeByName('B8').setFormula('=IF(B6+B7=0,0,100*B7/(B6+B7))');

    dashboard.getRangeByName('D5').setText('Top 3 Defect (Semua Line)');
    dashboard.getRangeByName('D6').setText('Jenis Defect');
    dashboard.getRangeByName('E6').setText('Jumlah');
    for (var i = 0; i < 3 && i < sortedDefects.length; i++) {
      dashboard.getRangeByIndex(7 + i, 4).setText(sortedDefects[i].key);
      dashboard.getRangeByIndex(7 + i, 5).setNumber(sortedDefects[i].value.toDouble());
    }

    // Dynamic defect breakdown for the selected line.
    dashboard.getRangeByName('G5').setText('Defect berdasarkan pilihan Line');
    dashboard.getRangeByName('G6').setText('Jenis Defect');
    dashboard.getRangeByName('H6').setText('Jumlah');
    for (var i = 0; i < defectNames.length; i++) {
      final r = i + 7;
      dashboard.getRangeByIndex(r, 7).setText(defectNames[i]);
      final sourceCol = _excelColumnName(10 + i);
      dashboard.getRangeByIndex(r, 8).setFormula(
        '=IF(\$B\$3="All Lines",SUM(\'Production Data\'!\$$sourceCol\$2:\$$sourceCol\$${rows.length + 1}),SUMIF(\'Production Data\'!\$B\$2:\$B\$${rows.length + 1},\$B\$3,\'Production Data\'!\$$sourceCol\$2:\$$sourceCol\$${rows.length + 1}))');
    }

    final outputCharts = office.ChartCollection(dashboard);
    final outputChart = outputCharts.add();
    outputChart.chartType = office.ExcelChartType.column;
    outputChart.dataRange = lineSheet.getRangeByName('A1:B23');
    outputChart.isSeriesInRows = false;
    outputChart.chartTitle = 'Output per Line';
    outputChart.topRow = 10;
    outputChart.leftColumn = 1;
    outputChart.bottomRow = 27;
    outputChart.rightColumn = 9;

    final defectChartData = workbook.worksheets.addWithName('Defect Chart Data');
    defectChartData.getRangeByIndex(1, 1).setText('Line');
    defectChartData.getRangeByIndex(1, 2).setText('Total Defect');
    for (var i = 0; i < lines.length; i++) {
      defectChartData.getRangeByIndex(i + 2, 1).setText(lines[i]);
      defectChartData.getRangeByIndex(i + 2, 2).setNumber((lineDefects[lines[i]] ?? 0).toDouble());
    }
    defectChartData.getRangeByIndex(1, 1, 1, 2).cellStyle = headerStyle;
    final defectChart = outputCharts.add();
    defectChart.chartType = office.ExcelChartType.column;
    defectChart.dataRange = defectChartData.getRangeByName('A1:B23');
    defectChart.isSeriesInRows = false;
    defectChart.chartTitle = 'Defect per Line';
    defectChart.topRow = 29;
    defectChart.leftColumn = 1;
    defectChart.bottomRow = 46;
    defectChart.rightColumn = 9;

    final selectedLineDefectChart = outputCharts.add();
    selectedLineDefectChart.chartType = office.ExcelChartType.bar;
    selectedLineDefectChart.dataRange = dashboard.getRangeByName('G6:H${6 + defectNames.length}');
    selectedLineDefectChart.isSeriesInRows = false;
    selectedLineDefectChart.chartTitle = 'Defect Type - Selected Line';
    selectedLineDefectChart.topRow = 10;
    selectedLineDefectChart.leftColumn = 10;
    selectedLineDefectChart.bottomRow = 27;
    selectedLineDefectChart.rightColumn = 18;

    dashboard.charts = outputCharts;
    dashboard.getRangeByName('A5:B5').cellStyle = headerStyle;
    dashboard.getRangeByName('D5:E6').cellStyle = headerStyle;
    dashboard.getRangeByName('G5:H6').cellStyle = headerStyle;
    dashboard.getRangeByName('A1').cellStyle = headerStyle;
    dashboard.getRangeByName('A1:H15').autoFitColumns();
    final bytes = Uint8List.fromList(workbook.saveAsStream());
    workbook.dispose();
    final fileName = 'Garment_Production_Report_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
    final savedLocation = await FileSaver.instance.saveToDownloads(
      name: fileName,
      bytes: bytes,
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
      subfolder: 'Garment Production Reports',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Laporan Excel berhasil disimpan ke folder Download/Garment Production Reports. Lokasi: $savedLocation')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat Excel: $e')),
      );
    }
  }
}