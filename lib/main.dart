import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const green = Color(0xFF116B5B);
const gold = Color(0xFFD7AE55);

void main() => runApp(const AccountsApp());

class AccountsApp extends StatelessWidget {
  const AccountsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'حساباتي | ماجد برهوت',
    theme: ThemeData(
      useMaterial3: true, fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.light),
      scaffoldBackgroundColor: const Color(0xFFF4F7F6),
      appBarTheme: const AppBarTheme(backgroundColor: green, foregroundColor: Colors.white, centerTitle: true),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    ),
    home: const Directionality(textDirection: TextDirection.rtl, child: HomePage()),
  );
}

class Entry {
  final String id, type, note, date;
  final double amount;
  Entry({required this.id, required this.type, required this.note, required this.date, required this.amount});
  Map<String,dynamic> toJson()=>{'id':id,'type':type,'note':note,'date':date,'amount':amount};
  factory Entry.fromJson(Map<String,dynamic> j)=>Entry(id:j['id'],type:j['type'],note:j['note']??'',date:j['date'],amount:(j['amount'] as num).toDouble());
}
class Client {
  final String id, name, phone;
  final List<Entry> entries;
  Client({required this.id,required this.name,required this.phone, List<Entry>? entries}):entries=entries??[];
  double get totalDue=>entries.where((e)=>e.type=='due').fold(0,(s,e)=>s+e.amount);
  double get paid=>entries.where((e)=>e.type=='paid').fold(0,(s,e)=>s+e.amount);
  double get balance=>totalDue-paid;
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'phone':phone,'entries':entries.map((e)=>e.toJson()).toList()};
  factory Client.fromJson(Map<String,dynamic> j)=>Client(id:j['id'],name:j['name'],phone:j['phone']??'',entries:(j['entries'] as List? ?? []).map((e)=>Entry.fromJson(Map<String,dynamic>.from(e))).toList());
}

class Store extends ChangeNotifier {
  List<Client> clients=[];
  bool loaded=false;
  Future<void> load() async {
    final p=await SharedPreferences.getInstance();
    try { final raw=p.getString('clients_v1'); if(raw!=null) clients=(jsonDecode(raw) as List).map((e)=>Client.fromJson(Map<String,dynamic>.from(e))).toList(); } catch (_) { clients=[]; }
    loaded=true; notifyListeners();
  }
  Future<void> save() async {
    final p=await SharedPreferences.getInstance();
    await p.setString('clients_v1',jsonEncode(clients.map((c)=>c.toJson()).toList()));
    notifyListeners();
  }
  Future<void> addClient(String name,String phone) async {
    clients.insert(0,Client(id:DateTime.now().microsecondsSinceEpoch.toString(),name:name.trim(),phone:phone.trim()));
    await save();
  }
  Future<void> addEntry(Client c,String type,double amount,String note) async {
    c.entries.insert(0,Entry(id:DateTime.now().microsecondsSinceEpoch.toString(),type:type,amount:amount,note:note.trim(),date:DateTime.now().toIso8601String()));
    await save();
  }
  Future<void> deleteClient(Client c) async { clients.removeWhere((x)=>x.id==c.id); await save(); }
}
final store=Store();

String money(double n)=>'${n.toStringAsFixed(2)} ر.ي';
String dateText(String iso) { final d=DateTime.tryParse(iso)?.toLocal(); if(d==null)return iso; return '${d.year}/${d.month.toString().padLeft(2,'0')}/${d.day.toString().padLeft(2,'0')}  ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}'; }

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage> {
  final search=TextEditingController();
  @override void initState(){super.initState();store.load();}
  @override void dispose(){search.dispose();super.dispose();}
  double get totalDue=>store.clients.fold(0,(s,c)=>s+c.totalDue);
  double get totalPaid=>store.clients.fold(0,(s,c)=>s+c.paid);
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_){
    final list=store.clients.where((c)=>c.name.contains(search.text)||c.phone.contains(search.text)).toList();
    return Scaffold(
      appBar:AppBar(title:const Text('حساباتي'),actions:[IconButton(tooltip:'الدعم الفني',onPressed:contact,icon:const Icon(Icons.support_agent))]),
      floatingActionButton:FloatingActionButton.extended(backgroundColor:green,foregroundColor:Colors.white,onPressed:addClient,icon:const Icon(Icons.person_add_alt_1),label:const Text('إضافة عميل')),
      body:!store.loaded?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.fromLTRB(16,16,16,100),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[green,Color(0xFF174C45)]),borderRadius:BorderRadius.circular(22)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('ملخص الحسابات',style:TextStyle(color:Colors.white70,fontSize:14)),
          const SizedBox(height:8),Text(money(totalDue-totalPaid),style:const TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.bold)),
          const Text('إجمالي المتبقي على العملاء',style:TextStyle(color:Colors.white70)),
          const SizedBox(height:18),Row(children:[_summary('إجمالي المبالغ',totalDue),const SizedBox(width:12),_summary('إجمالي المدفوع',totalPaid)])
        ])),
        const SizedBox(height:14),
        Row(children:[Expanded(child:_statCard('العملاء', '${store.clients.length}',Icons.people_alt_outlined)),const SizedBox(width:10),Expanded(child:_statCard('لهم مبالغ', '${store.clients.where((c)=>c.balance<0).length}',Icons.account_balance_wallet_outlined))]),
        const SizedBox(height:20),
        const Text('سجل العملاء',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        const SizedBox(height:10),
        TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(hintText:'ابحث باسم العميل أو رقم الهاتف',prefixIcon:Icon(Icons.search))),
        const SizedBox(height:10),
        if(list.isEmpty) Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16)),child:const Column(children:[Icon(Icons.people_outline,size:42,color:green),SizedBox(height:8),Text('لا يوجد عملاء بعد',style:TextStyle(fontWeight:FontWeight.bold)),Text('اضغط إضافة عميل لبدء تسجيل الحسابات',style:TextStyle(color:Colors.black54))]))
        else ...list.map((c)=>_clientTile(c)),
        const SizedBox(height:24),
        Center(child:Column(children:[const Text('تطوير وبرمجة',style:TextStyle(color:Colors.black45)),const Text('ماجد برهوت',style:TextStyle(color:green,fontWeight:FontWeight.bold)),Text('التاريخ والوقت: ${dateText(DateTime.now().toIso8601String())}',style:const TextStyle(fontSize:11,color:Colors.black45))]))
      ]),
    );
  });
  Widget _summary(String label,double value)=>Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:4),Text(money(value),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))]));
  Widget _statCard(String label,String value,IconData icon)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16)),child:Row(children:[Icon(icon,color:green),const SizedBox(width:10),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),Text(label,style:const TextStyle(color:Colors.black54,fontSize:12))])]));
  Widget _clientTile(Client c)=>Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:9),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),child:ListTile(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ClientPage(client:c))),leading:CircleAvatar(backgroundColor:const Color(0xFFE5F1ED),child:Text(c.name.isEmpty?'؟':c.name.characters.first,style:const TextStyle(color:green,fontWeight:FontWeight.bold))),title:Text(c.name,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(c.phone.isEmpty?'بدون رقم هاتف':c.phone),trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[Text(money(c.balance),style:TextStyle(fontWeight:FontWeight.bold,color:c.balance>0?Colors.red.shade700:green)),Text(c.balance>0?'متبقي عليه':c.balance<0?'له رصيد':'خالص',style:const TextStyle(fontSize:11,color:Colors.black54))])));
  Future<void> addClient() async {
    final n=TextEditingController(),p=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('إضافة عميل'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:n,decoration:const InputDecoration(labelText:'اسم العميل'),textDirection:TextDirection.rtl),const SizedBox(height:10),TextField(controller:p,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم الهاتف (اختياري)'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ'))]));
    if(ok==true&&n.text.trim().isNotEmpty)await store.addClient(n.text,p.text);
    n.dispose();p.dispose();
  }
  Future<void> contact() async { final u=Uri.parse('https://wa.me/967783857897'); if(await canLaunchUrl(u)) await launchUrl(u,mode:LaunchMode.externalApplication); }
}

class ClientPage extends StatefulWidget { final Client client; const ClientPage({super.key,required this.client}); @override State<ClientPage> createState()=>_ClientPageState(); }
class _ClientPageState extends State<ClientPage> {
  Client get c=>widget.client;
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_)=>
    Scaffold(appBar:AppBar(title:Text(c.name),actions:[PopupMenuButton<String>(onSelected:(v)async{if(v=='delete'){final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف العميل؟'),content:const Text('سيتم حذف العميل وجميع حركاته من هذا الجهاز.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));if(yes==true&&mounted){await store.deleteClient(c);if(mounted)Navigator.pop(context);}}},itemBuilder:(_)=>[const PopupMenuItem(value:'delete',child:Text('حذف العميل'))])]),
      floatingActionButton:FloatingActionButton.extended(backgroundColor:green,foregroundColor:Colors.white,onPressed:addMovement,icon:const Icon(Icons.add),label:const Text('تسجيل حركة')),
      body:ListView(padding:const EdgeInsets.all(16),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(c.phone.isEmpty?'لا يوجد رقم هاتف':c.phone,style:const TextStyle(color:Colors.white70)),
          const SizedBox(height:14),Row(children:[_amount('عليه',c.totalDue),_amount('المدفوع',c.paid),_amount('المتبقي',c.balance)])
        ])),
        const SizedBox(height:18),const Text('كشف الحساب',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:8),
        if(c.entries.isEmpty)const Padding(padding:EdgeInsets.all(28),child:Center(child:Text('لا توجد حركات مسجلة')))
        else ...c.entries.map((e)=>Card(color:Colors.white,elevation:0,child:ListTile(leading:CircleAvatar(backgroundColor:e.type=='paid'?const Color(0xFFE3F3E9):const Color(0xFFFFE9E7),child:Icon(e.type=='paid'?Icons.check:Icons.add,color:e.type=='paid'?green:Colors.red)),title:Text(e.type=='paid'?'دفعة مستلمة':'مبلغ مستحق'),subtitle:Text('${e.note.isEmpty?'بدون ملاحظات':e.note}\\n${dateText(e.date)}'),isThreeLine:true,trailing:Text(money(e.amount),style:TextStyle(fontWeight:FontWeight.bold,color:e.type=='paid'?green:Colors.red.shade700))))),
        const SizedBox(height:70)
      ])));
  Widget _amount(String label,double val)=>Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:5),Text(money(val),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:13))]));
  Future<void> addMovement() async {
    final amount=TextEditingController(),note=TextEditingController();String type='due';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(title:const Text('تسجيل حركة مالية'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      SegmentedButton<String>(segments:const [ButtonSegment(value:'due',label:Text('مبلغ عليه'),icon:Icon(Icons.add_circle_outline)),ButtonSegment(value:'paid',label:Text('دفعة'),icon:Icon(Icons.payments_outlined))],selected:{type},onSelectionChanged:(s)=>setD(()=>type=s.first)),
      const SizedBox(height:14),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ',hintText:'0.00')),const SizedBox(height:10),TextField(controller:note,decoration:const InputDecoration(labelText:'البيان / ملاحظات'))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ الحركة'))])));
    final v=double.tryParse(amount.text.trim().replaceAll(',','.'));
    if(ok==true&&v!=null&&v>0)await store.addEntry(c,type,v,note.text);
    else if(ok==true&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل مبلغاً صحيحاً أكبر من صفر')));
    amount.dispose();note.dispose();
  }
}