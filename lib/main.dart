import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff145a72)),
      useMaterial3: true, scaffoldBackgroundColor: const Color(0xfff3f6f9)),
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
      HistoryPage(profile:widget.profile)];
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
              NavigationRailDestination(icon:Icon(Icons.history),label:Text('Riwayat'))]),
          const VerticalDivider(width:1), Expanded(child:pages[selected])
        ]):pages[selected],
        bottomNavigationBar:wide?null:NavigationBar(selectedIndex:selected,
          onDestinationSelected:(v)=>setState(()=>selected=v),destinations:const[
            NavigationDestination(icon:Icon(Icons.dashboard),label:'Dashboard'),
            NavigationDestination(icon:Icon(Icons.add_chart),label:'Input'),
            NavigationDestination(icon:Icon(Icons.history),label:'Riwayat')]),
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
      for(final d in docs) {
        final m=d.data(); output+=(m['actualOutput'] as num? ?? 0).toInt();
        final map=Map<String,dynamic>.from(m['defects'] ?? {});
        for(final e in map.entries) {
          final n=(e.value as num? ?? 0).toInt();
          defects+=n; totals[e.key]=(totals[e.key]??0)+n;
        }
      }
      final top=totals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
      final top3=top.take(3).toList();
      final pct=output+defects==0?0:100*defects/(output+defects);
      return ListView(padding:const EdgeInsets.all(16),children:[
        Wrap(spacing:12,runSpacing:12,children:[
          _metric('Total Output',output,Icons.check_circle),
          _metric('Total Defect',defects,Icons.warning_amber),
          _metric('Defect Rate',double.parse(pct.toStringAsFixed(2)),Icons.percent,suffix:'%'),
          _metric('Data Masuk',docs.length,Icons.receipt_long),
        ]),
        const SizedBox(height:20),
        Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('TOP 3 DEFECT TERTINGGI',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
            const SizedBox(height:12),
            if(top3.isEmpty) const Text('Belum ada data defect.'),
            ...top3.asMap().entries.map((e)=>ListTile(
              leading:CircleAvatar(child:Text('${e.key+1}')),
              title:Text(e.value.key), trailing:Text('${e.value.value} pcs',
                style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))))
          ]))),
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
  Widget _metric(String title,num value,IconData icon,{String suffix=''})=>SizedBox(
    width:210,child:Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        Icon(icon,color:const Color(0xff145a72)),const SizedBox(height:8),
        Text(title,style:const TextStyle(color:Colors.black54)),
        Text('$value$suffix',style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold))
      ]))));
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
  final defectNames=['Broken Stitch','Skip Stitch','Run Off Stitch','Open Seam','Oil Stain','Dirty','Uneven Stitch','Puckering','Other'];
  final defectCtrls=<String,TextEditingController>{};
  String line='Line 1', shift='A';
  bool get isOperator => (widget.profile['role'] as String? ?? 'operator') == 'operator';
  String get assignedLine => widget.profile['line'] as String? ?? 'Line 1';
  @override void didChangeDependencies() { super.didChangeDependencies(); if(isOperator) line=assignedLine; }
  DateTime date=DateTime.now();
  bool saving=false;
  @override void initState(){super.initState(); for(final n in defectNames){defectCtrls[n]=TextEditingController(text:'0');}}
  @override void dispose(){style.dispose();target.dispose();output.dispose();for(final c in defectCtrls.values){c.dispose();}super.dispose();}
  int val(TextEditingController c)=>int.tryParse(c.text.trim())??0;
  Future<void> save() async {
    if(!form.currentState!.validate()) return;
    setState(()=>saving=true);
    try {
      // Simpan nilai tetap sebelum operasi jaringan agar bisa dipulihkan
      // secara eksplisit setelah Firestore mengonfirmasi penyimpanan.
      final keepStyle = style.text.trim();
      final keepTarget = target.text.trim();
      final keepDate = date;
      final keepLine = line;
      final keepShift = shift;
      final savedOutput = val(output);
      final defects=<String,int>{for(final e in defectCtrls.entries) if(val(e.value)>0)e.key:val(e.value)};
      await FirebaseFirestore.instance.collection('production_entries').add({
        'date':DateFormat('yyyy-MM-dd').format(keepDate),'shift':keepShift,'line':keepLine,
        'style':keepStyle,'target':int.parse(keepTarget),'actualOutput':savedOutput,
        'defects':defects,'createdAt':FieldValue.serverTimestamp(),
        'createdBy':FirebaseAuth.instance.currentUser?.uid,
      });
      if(mounted){
        // Pulihkan field identitas produksi; kosongkan hanya input harian.
        style.text = keepStyle;
        target.text = keepTarget;
        date = keepDate;
        line = keepLine;
        shift = keepShift;
        output.clear();
        for(final c in defectCtrls.values){c.text='0';}
        setState((){});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Data produksi berhasil disimpan. Style dan target tetap tersimpan.')));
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
      ]),
      const SizedBox(height:12),
      TextFormField(controller:style,decoration:const InputDecoration(labelText:'Nama Style',border:OutlineInputBorder()),validator:requiredText),
      const SizedBox(height:12),
      Wrap(spacing:12,runSpacing:12,children:[
        SizedBox(width:220,child:TextFormField(controller:target,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Target Produksi',border:OutlineInputBorder()),validator:numberText)),
        SizedBox(width:220,child:TextFormField(controller:output,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Actual Output',border:OutlineInputBorder()),validator:numberText)),
      ]),
      const SizedBox(height:18),const Text('JUMLAH DEFECT (PCS)',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      ...defectNames.map((n)=>Padding(padding:const EdgeInsets.only(bottom:9),child:TextFormField(
        controller:defectCtrls[n],keyboardType:TextInputType.number,
        decoration:InputDecoration(labelText:n,border:const OutlineInputBorder(),contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:12)),
        validator:numberText))),
      const SizedBox(height:16),FilledButton.icon(onPressed:saving?null:save,
        icon:const Icon(Icons.save),label:Text(saving?'MENYIMPAN...':'SIMPAN DATA'))
    ]))));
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
    // Jangan gunakan orderBy di server bersama filter line: itu dapat
    // memerlukan composite index Firestore dan membuat halaman terus loading.
    stream:query.limit(200).snapshots(),
    builder:(context,snap){
      if(snap.hasError)return Center(child:Padding(
        padding:const EdgeInsets.all(20),
        child:Text('Riwayat gagal dimuat. Periksa koneksi dan izin akun.\\n\\nDetail: ${snap.error}',textAlign:TextAlign.center)));
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      final docs=[...snap.data!.docs];
      docs.sort((a,b){
        final at=a.data()['createdAt']; final bt=b.data()['createdAt'];
        final am=at is Timestamp ? at.millisecondsSinceEpoch : 0;
        final bm=bt is Timestamp ? bt.millisecondsSinceEpoch : 0;
        return bm.compareTo(am);
      });
      if(docs.isEmpty)return const Center(child:Text('Belum ada riwayat input.'));
      return ListView.builder(padding:const EdgeInsets.all(12),itemCount:docs.length,itemBuilder:(c,i){
        final d=docs[i].data();
        final defects=Map<String,dynamic>.from(d['defects']??{});
        final total=defects.values.fold<int>(0,(a,v)=>a+(v as num).toInt());
        return Card(child:ListTile(
          title:Text('${d['line']} • ${d['style']}'),
          subtitle:Text('${d['date']} | Shift ${d['shift']} | Output ${d['actualOutput']} | Defect $total'),
          trailing:const Icon(Icons.chevron_right)));
      });
    });
  }
}
