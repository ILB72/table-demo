import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'waiting.dart';
import 'waiting_tutorial.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try { await initWaiting(); } catch (_) { waitingReady = false; }
  runApp(const TableApp());
}
const coral = Color(0xfff05a47);

class Restaurant {
  final int id; final String name, area, category, price, description, image; final double rating;
  const Restaurant(this.id,this.name,this.area,this.category,this.price,this.description,this.image,this.rating);
}
const restaurants = <Restaurant>[
  Restaurant(1,'온담','성수','한식','₩₩','제철 재료를 정성스럽게 담아내는 한식 다이닝','https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=900',4.8),
  Restaurant(2,'비아 세라','한남','이탈리안','₩₩₩','따뜻한 분위기에서 즐기는 생면 파스타','https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=900',4.7),
  Restaurant(3,'스시 하루','강남','일식','₩₩₩₩','매일 들여오는 신선한 재료로 완성하는 오마카세','https://images.unsplash.com/photo-1579871494447-9811cf80d66c?w=900',4.9),
  Restaurant(4,'테이블 가든','연남','양식','₩₩','가까운 사람과 천천히 즐기는 계절의 맛','https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=900',4.6),
  Restaurant(5,'화로연','을지로','고기','₩₩₩','숯불 향 가득한 특별한 저녁','https://images.unsplash.com/photo-1544025162-d76694265947?w=900',4.8),
  Restaurant(6,'모모 키친','서촌','아시안','₩₩','다채로운 향신료와 신선한 채소의 조화','https://images.unsplash.com/photo-1552566626-52f8b828add9?w=900',4.7),
];
class Booking {
 final int id, restaurantId, people; final String date,time; bool cancelled;
 Booking(this.id,this.restaurantId,this.people,this.date,this.time,{this.cancelled=false});
 Map<String,dynamic> toJson()=>{'id':id,'restaurantId':restaurantId,'people':people,'date':date,'time':time,'cancelled':cancelled};
 factory Booking.fromJson(Map<String,dynamic> j)=>Booking(j['id'] as int,j['restaurantId'] as int,j['people'] as int,j['date'] as String,j['time'] as String,cancelled:j['cancelled'] as bool? ?? false);
}
class Store extends ChangeNotifier {
 Set<int> favorites={}; List<Booking> bookings=[]; SharedPreferences? prefs;
 Future<void> load() async { prefs=await SharedPreferences.getInstance(); favorites=(prefs!.getStringList('favorites')??[]).map(int.parse).toSet(); try {bookings=(jsonDecode(prefs!.getString('bookings')??'[]') as List).map((e)=>Booking.fromJson(Map<String,dynamic>.from(e))).toList();} catch (_) { bookings=[]; } notifyListeners(); }
 Future<void> save() async { await prefs?.setStringList('favorites',favorites.map((e)=>'$e').toList()); await prefs?.setString('bookings',jsonEncode(bookings.map((e)=>e.toJson()).toList())); notifyListeners(); }
 void toggle(int id){ favorites.contains(id)?favorites.remove(id):favorites.add(id); save(); }
 void book(Restaurant r,int people,String date,String time){bookings.insert(0,Booking(DateTime.now().microsecondsSinceEpoch,r.id,people,date,time));save();}
 void cancel(Booking b){b.cancelled=true;save();}
}
final store=Store();
void reviewBooking(BuildContext context, Restaurant r, int people, String date, String time) {
  showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
    title:const Text('예약 내용을 확인해 주세요'),
    content:Text('${r.name}\n$date $time · $people명\n\n취소 수수료: 없음 (데모)\n이 예약은 실제 식당에 전달되지 않습니다.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('수정')),FilledButton(onPressed:(){store.book(r,people,date,time);Navigator.pop(dialogContext);showDialog<void>(context:context,barrierDismissible:false,builder:(doneContext)=>AlertDialog(title:const Text('예약이 완료됐어요'),content:Text('${r.name}\n$date $time · $people명\n\n데모 예약으로 실제 식당에 전달되지 않습니다.'),actions:[TextButton(onPressed:(){Navigator.pop(doneContext);Navigator.pop(context);Navigator.pop(context);},child:const Text('확인'))]));},child:const Text('예약 확정'))]));
}
class TableApp extends StatefulWidget { const TableApp({super.key}); @override State<TableApp> createState()=>_TableAppState(); }
class _TableAppState extends State<TableApp> { @override void initState(){super.initState();store.load();} @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,title:'테이블 데모',theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:coral),scaffoldBackgroundColor:Colors.white),home:const Shell()); }
class Shell extends StatefulWidget {const Shell({super.key}); @override State<Shell> createState()=>_ShellState();}
class _ShellState extends State<Shell>{ int tab=0; String query='', category='전체';
 @override void initState(){super.initState(); _showTutorialOnce();}
 Future<void> _showTutorialOnce() async {
  final prefs=await SharedPreferences.getInstance();
  if (!mounted || (prefs.getBool('waiting_tutorial_seen') ?? false)) return;
  await prefs.setBool('waiting_tutorial_seen', true);
  if (!mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(fullscreenDialog:true,builder:(_)=>const WaitingTutorialPage()));
 }

 @override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_)=>Scaffold(body:SafeArea(child:IndexedStack(index:tab,children:[home(),search(),saved(),bookings(),profile()])),bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'홈'),NavigationDestination(icon:Icon(Icons.search),label:'검색'),NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'찜'),NavigationDestination(icon:Icon(Icons.calendar_month_outlined),label:'예약'),NavigationDestination(icon:Icon(Icons.person_outline),label:'마이')] )));
 Widget home()=>ListView(padding:const EdgeInsets.fromLTRB(20,18,20,30),children:[const Row(children:[Text('TABLE',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,letterSpacing:-1,color:coral)),Spacer(),Icon(Icons.notifications_none)]),const SizedBox(height:24),const Text('오늘은 어디에서\n맛있는 시간을 보낼까요?',style:TextStyle(fontSize:27,height:1.3,fontWeight:FontWeight.bold)),const SizedBox(height:20),InkWell(onTap:()=>setState(()=>tab=1),child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xfff5f5f5),borderRadius:BorderRadius.circular(12)),child:const Row(children:[Icon(Icons.search),SizedBox(width:10),Text('지역, 식당, 메뉴를 검색해 보세요',style:TextStyle(color:Colors.grey))]))),const SizedBox(height:24),Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:const Color(0xffffeee8),borderRadius:BorderRadius.circular(16)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('맛있는 발견의 시작',style:TextStyle(color:coral,fontWeight:FontWeight.bold)),SizedBox(height:8),Text('이번 주, 가고 싶은\n식당을 찾아보세요',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),SizedBox(height:8),Text('취향에 맞는 식당을 한곳에서') ])),const SizedBox(height:28),const Text('지금 주목할 식당',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:5),const Text('좋은 시간에 어울리는 공간',style:TextStyle(color:Colors.grey)),const SizedBox(height:14),...restaurants.map((r)=>restaurantCard(context,r))]);
 Widget search(){final filtered=restaurants.where((r)=>(category=='전체'||r.category==category)&&('${r.name} ${r.area} ${r.category} ${r.description}'.contains(query.trim()))).toList();return Column(children:[Padding(padding:const EdgeInsets.all(20),child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(hintText:'식당, 지역, 메뉴 검색',prefixIcon:const Icon(Icons.search),filled:true,fillColor:const Color(0xfff5f5f5),border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none)))),SizedBox(height:48,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:20),children:['전체','한식','일식','이탈리안','양식','고기','아시안'].map((c)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(c),selected:category==c,onSelected:(_)=>setState(()=>category=c)))).toList())),Expanded(child:filtered.isEmpty?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('검색 결과가 없습니다'),const SizedBox(height:8),TextButton(onPressed:()=>setState(()=>category='전체'),child:const Text('카테고리 초기화'))])):ListView(padding:const EdgeInsets.all(20),children:[Text('${filtered.length}개의 식당',style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:15),...filtered.map((r)=>restaurantCard(context,r))]))]);}
 Widget saved(){final items=restaurants.where((r)=>store.favorites.contains(r.id)).toList();return page('찜한 식당',items.isEmpty?const Center(child:Text('마음에 드는 식당을 찜해 보세요')):ListView(padding:const EdgeInsets.all(20),children:items.map((r)=>restaurantCard(context,r)).toList()));}
 Widget bookings()=>page('내 예약',store.bookings.isEmpty?const Center(child:Text('아직 예약 내역이 없습니다')):ListView(padding:const EdgeInsets.all(20),children:store.bookings.map((b){final r=restaurants.firstWhere((r)=>r.id==b.restaurantId);return Card(color:Colors.white,child:ListTile(contentPadding:const EdgeInsets.all(16),title:Text(r.name,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${b.date}  ${b.time} · ${b.people}명\n${b.cancelled?'취소됨':'예약 완료 (데모)'}'),isThreeLine:true,trailing:b.cancelled?null:TextButton(onPressed:()=>confirmCancel(context,b),child:const Text('취소'))));}).toList()));
 Widget profile()=>page('마이',ListView(padding:const EdgeInsets.all(20),children:[const CircleAvatar(radius:35,child:Icon(Icons.person,size:35)),const SizedBox(height:14),const Center(child:Text('게스트님, 반가워요',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold))),const SizedBox(height:30),ListTile(leading:const Icon(Icons.favorite_border),title:const Text('찜한 식당'),trailing:const Icon(Icons.chevron_right),onTap:()=>setState(()=>tab=2)),ListTile(leading:const Icon(Icons.calendar_month_outlined),title:const Text('예약 내역'),trailing:const Icon(Icons.chevron_right),onTap:()=>setState(()=>tab=3)),ListTile(leading:const Icon(Icons.confirmation_number_outlined),title:const Text('내 웨이팅'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const WaitingTicketsPage()))),ListTile(leading:const Icon(Icons.storefront_outlined),title:const Text('매장 웨이팅 관리'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const WaitingManagerPage()))),const Divider(),const ListTile(title:Text('안내'),subtitle:Text('샘플 데이터로 동작하는 독립 데모입니다.\n실제 예약이나 결제가 이루어지지 않습니다.'))]));
 Widget page(String title,Widget body)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Padding(padding:const EdgeInsets.fromLTRB(20,20,20,8),child:Text(title,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold))),Expanded(child:body)]);
}
void confirmCancel(BuildContext context,Booking b)=>showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('예약을 취소할까요?'),content:const Text('데모 예약이 취소됩니다.\n취소 수수료: 없음'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('돌아가기')),TextButton(onPressed:(){store.cancel(b);Navigator.pop(c);},child:const Text('예약 취소'))]));
Widget picture(String url)=>AspectRatio(aspectRatio:3/4,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(url,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Container(color:const Color(0xffece8e3),child:const Icon(Icons.restaurant,size:42,color:Colors.white)))));
Widget restaurantCard(BuildContext context, Restaurant r) => Padding(
  padding: const EdgeInsets.only(bottom: 22),
  child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
    child: InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Detail(r: r))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [picture(r.image), Positioned(right: 8, top: 8, child: IconButton.filledTonal(onPressed: () => store.toggle(r.id), icon: Icon(store.favorites.contains(r.id) ? Icons.favorite : Icons.favorite_border, color: store.favorites.contains(r.id) ? coral : Colors.black)))]),
        const SizedBox(height: 10),
        Text(r.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('★ ${r.rating}  ·  ${r.area}  ·  ${r.category}  ·  ${r.price}', style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 4),
        Text(r.description, style: const TextStyle(color: Colors.black54)),
      ])) )));

class Detail extends StatelessWidget {final Restaurant r;const Detail({super.key,required this.r});@override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_)=>Scaffold(appBar:AppBar(title:Text(r.name),actions:[IconButton(onPressed:()=>store.toggle(r.id),icon:Icon(store.favorites.contains(r.id)?Icons.favorite:Icons.favorite_border,color:coral))]),body:ListView(padding:const EdgeInsets.all(20),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),child:picture(r.image))),const SizedBox(height:18),Text(r.name,style:const TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:6),Text('★ ${r.rating}  ·  ${r.area}  ·  ${r.category}  ·  ${r.price}'),const Divider(height:36),const Text('식당 소개',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),const SizedBox(height:10),Text(r.description),const SizedBox(height:24),const Text('방문 안내',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),const SizedBox(height:10),Text('${r.area} · 샘플 주소\n매일 11:30 - 21:30\n표시된 정보는 데모용입니다.',style:const TextStyle(height:1.8)),const Divider(height:36),const Text('메뉴',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),const ListTile(contentPadding:EdgeInsets.zero,title:Text('시그니처 메뉴'),trailing:Text('샘플 가격'))]),bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Row(children:[Expanded(child:WaitingDetailButton(storeId:r.id,storeName:r.name)),const SizedBox(width:10),Expanded(child:FilledButton(style:FilledButton.styleFrom(backgroundColor:coral,padding:const EdgeInsets.all(16)),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BookingPage(r:r))),child:const Text('예약하기')))])))));}
class BookingPage extends StatefulWidget {final Restaurant r;const BookingPage({super.key,required this.r});@override State<BookingPage> createState()=>_BookingPageState();}
class _BookingPageState extends State<BookingPage>{DateTime date=DateTime.now().add(const Duration(days:1)); int people=2; String? time; String get dateText=>'${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('예약하기')),body:ListView(padding:const EdgeInsets.all(20),children:[Text(widget.r.name,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),const SizedBox(height:26),const Text('날짜',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),ListTile(contentPadding:EdgeInsets.zero,title:Text(dateText),trailing:const Icon(Icons.calendar_today),onTap:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:90)));if(d!=null)setState(()=>date=d);}),const Divider(),const SizedBox(height:10),const Text('인원',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),Row(children:[IconButton(onPressed:people>1?()=>setState(()=>people--):null,icon:const Icon(Icons.remove_circle_outline)),Text('$people명'),IconButton(onPressed:people<8?()=>setState(()=>people++):null,icon:const Icon(Icons.add_circle_outline))]),const Divider(),const SizedBox(height:10),const Text('시간',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:12),Wrap(spacing:8,children:['11:30','12:00','13:00','17:30','18:00','19:00'].map((t)=>ChoiceChip(label:Text(t),selected:time==t,onSelected:(_)=>setState(()=>time=t))).toList()),const SizedBox(height:24),const Text('취소 수수료: 없음 (데모)\n실제 식당에 전달되지 않으며 결제가 발생하지 않습니다.',style:TextStyle(color:Colors.black54))]),bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:FilledButton(style:FilledButton.styleFrom(backgroundColor:coral,padding:const EdgeInsets.all(16)),onPressed:time==null?null:()=>reviewBooking(context,widget.r,people,dateText,time!),child:const Text('예약 내용 확인')))));}

