// GPL-3.0. Utility-specific adaptation of Cashew EditCategoriesPage,
// AddCategoryPage and IconPreview (revision 9cfbe50).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide TextInput;
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/pageFramework.dart';
import 'serviceAppearance.dart';
import 'cashew/categoryIcon.dart';
import 'cashew/textInput.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'cashew/saveBottomButton.dart';
import 'cashew/openPopup.dart';
import 'domain.dart';
import 'expenses.dart';
import 'ui.dart';

const serviceTemplates=<List<String>>[
  ['Аренда / наём жилья','fixed','мес.','key'],['Электроэнергия','meter','кВт·ч','electric_bolt'],
  ['Холодная вода','meter','м³','water_drop'],['Горячая вода','meter','м³','shower'],
  ['Водоотведение','manual','м³','waves'],['Газоснабжение','meter','м³','gas'],['Отопление','manual','Гкал','heat'],
  ['Подогрев воды','manual','Гкал','heat'],['Вывоз ТКО','fixed','мес.','trash'],
  ['Содержание жилья','quantity','м²','apartment'],['Текущий ремонт','fixed','мес.','repair'],
  ['Капитальный ремонт','quantity','м²','repair'],['Управление домом','fixed','мес.','apartment'],
  ['Общедомовое электричество','manual','кВт·ч','electric_bolt'],['Общедомовое ХВС','manual','м³','water_drop'],
  ['Общедомовое ГВС','manual','м³','shower'],['Общедомовое водоотведение','manual','м³','waves'],
  ['Баллонный газ','quantity','кг','gas'],['Твёрдое топливо','quantity','кг','heat'],
  ['Интернет','fixed','мес.','wifi'],['Телевидение','fixed','мес.','tv'],['Телефон','fixed','мес.','phone'],
  ['Домофон','fixed','мес.','intercom'],['Охрана','fixed','мес.','security'],['Консьерж','fixed','мес.','person'],
  ['Парковка','fixed','мес.','parking'],['Гараж / кладовая','fixed','мес.','garage'],
  ['Уборка подъезда','fixed','мес.','cleaning'],['Лифт','fixed','мес.','lift'],['Страхование','fixed','мес.','security'],
  ['Своя услуга','manual','шт.','category']];

const kinds={'fixed':'Фиксированная сумма','meter':'По счётчику','quantity':'Количество × тариф','manual':'Вручную из квитанции'};
const iconLabels={'key':'Аренда','electric_bolt':'Электричество','shower':'Горячая вода','water_drop':'Холодная вода','waves':'Водоотведение','gas':'Газ','heat':'Отопление','trash':'Отходы','apartment':'Дом','repair':'Ремонт','wifi':'Интернет','tv':'Телевидение','phone':'Телефон','door':'Домофон','security':'Охрана','car':'Автомобиль','garage':'Гараж','cleaning':'Уборка','person':'Человек','category':'Категория','receipt':'Квитанция','intercom':'Домофон','parking':'Парковка','lift':'Лифт'};
const palette=[0xff7086ae,0xffe6ac37,0xffdc756b,0xff609add,0xff58a4c2,0xff59a849,0xff8e75ba,0xffbe7093,0xffad6a39,0xff75858a,0xff1b447a,0xff496a4c];

Future<bool?> ask(BuildContext ctx,String title,String description,String yes)=>openPopup<bool>(ctx,
 title:title,description:description,onSubmitLabel:yes,onCancelLabel:'Отмена',
 onSubmit:()=>Navigator.of(ctx).pop(true),onCancel:()=>Navigator.of(ctx).pop(false));

class ServicesPage extends StatefulWidget {
 const ServicesPage({super.key,required this.ledger,required this.onChange,this.embedded=false,this.pageKey});
 final Ledger ledger;
 final VoidCallback onChange;
 final bool embedded;
 final GlobalKey<CashewPageState>? pageKey;
 @override State<ServicesPage> createState()=>_ServicesPageState();
}
class _ServicesPageState extends State<ServicesPage>{
 String search='';
 bool dragging=false,oneOff=false;
 final expenseListKey=GlobalKey<ExpenseListState>();
 Ledger get ledger=>widget.ledger;
 String get effective=>duePeriod();
 bool matches(Service s)=>s.name.toLowerCase().contains(search.trim().toLowerCase());
 void changed(){widget.onChange();setState((){});}
 void reorder(List<Service> active,int old,int next){
  if(next>old)next--;
  final item=active.removeAt(old);active.insert(next,item);
  final archived=ledger.services.where((s)=>s.until!=null).toList();
  ledger.services..clear()..addAll(active)..addAll(archived);
  // Only unfinished current calculation follows the new catalog order.
  final c=ledger.periods[effective];
  if(c!=null&&!c.complete){
   final rank={for(var i=0;i<ledger.services.length;i++)ledger.services[i].id:i};
   c.lines.sort((a,b)=>(rank[a.id]??999999).compareTo(rank[b.id]??999999));
  }
  changed();
 }
 Future<void> edit({Service? original,List<String>? template})async{
  final result=await Navigator.of(context).push<Service>(MaterialPageRoute(builder:(_)=>ServiceEditor(
   ledger:ledger,original:original,template:template)));
  if(result==null||!mounted)return;
  final index=ledger.services.indexWhere((s)=>s.id==result.id);
  if(index<0){ledger.services.add(result);}
  else{ledger.services[index]=result;}
  // Existing completed calculations stay immutable. Update only the current
  // unfinished snapshot; never rewrite reading values.
  for(final c in ledger.periods.values.where((c)=>c.period.compareTo(effective)>=0&&!c.calculated&&result.activeAt(c.period))){
   final i=c.lines.indexWhere((x)=>x.id==result.id);
   if(i<0){c.lines.add(Charge.fromService(result,c.period));}
   else{
    final old=c.lines[i];
    final replacement=Charge.fromService(result,c.period,previous:old.previous);
    if(old.kind==result.kind&&old.unit==result.unit){replacement.current=old.current;}
    else{replacement.previous='';}
    c.lines[i]=replacement;
   }
  }
  changed();
 }
 Future<void> catalog()async{
  final t=await Navigator.of(context).push<List<String>>(MaterialPageRoute(builder:(_)=>const ServiceCatalog()));
  if(t!=null&&mounted)await edit(template:t);
 }
 Future<void> archive(Service svc)async{
  final next=shiftPeriod(effective,1);
  if(await ask(context,'Архивировать услугу?','Она останется в истории. Новые расчёты начиная с '+monthName(next)+' не будут её включать. Уже созданные месяцы сохранятся.','Архивировать')==true&&mounted){
   svc.until=next;changed();
  }
 }
 Future<void> restore(Service svc)async{
  if(await ask(context,'Вернуть услугу?','Услуга снова будет доступна в новых расчётах. История не изменится.','Восстановить')==true&&mounted){
   svc.until=null;changed();
  }
 }
 Widget entry(Service s,{int? dragIndex,bool archived=false})=>Padding(
  padding:const EdgeInsetsDirectional.symmetric(horizontal:10,vertical:5),
  child:Tappable(borderRadius:15,color:Theme.of(context).colorScheme.secondaryContainer.withOpacity(.55),
   onTap:archived?()=>restore(s):()=>edit(original:s),
   onLongPress:archived?null:()=>actions(s),
   child:Padding(padding:const EdgeInsetsDirectional.fromSTEB(10,9,7,9),child:Row(children:[
    CategoryIcon(icon:serviceIcon(s.icon),color:Color(s.color),size:28),
    const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     TextFont(text:s.name,fontSize:17,maxLines:2),
     Caption(archived?'Архив с '+monthName(s.until!):s.kind=='manual'?kinds[s.kind]!:s.rateAt(effective).isEmpty?'Тариф не настроен':s.rateAt(effective).replaceAll('.',',')+(s.kind=='fixed'?' ₽ / мес.':' ₽ / '+s.unit)),
    ])),
    if(dragIndex!=null)ReorderableDragStartListener(index:dragIndex,child:const Padding(padding:EdgeInsets.all(12),child:Icon(Symbols.drag_handle_rounded)))
    else IconButton(tooltip:archived?'Восстановить':'Действия',icon:Icon(archived?Symbols.restore_rounded:Symbols.more_vert_rounded),
      onPressed:archived?()=>restore(s):()=>actions(s)),
   ]))));
 Future<void> actions(Service s)async{
  final action=await cashewSheet<String>(context,s.name,(ctx)=>Column(children:[
   SettingsRow(title:'Редактировать',icon:Symbols.edit_rounded,onTap:()=>Navigator.pop(ctx,'edit')),
   SettingsRow(title:'Архивировать',icon:Symbols.archive_rounded,onTap:()=>Navigator.pop(ctx,'archive')),
  ]));
  if(!mounted)return;
  if(action=='edit')await edit(original:s);
  if(action=='archive')await archive(s);
 }
 @override Widget build(BuildContext context){
  final active=ledger.services.where((s)=>s.until==null&&matches(s)).toList();
  final archived=ledger.services.where((s)=>s.until!=null&&matches(s)).toList();
  final canReorder=search.trim().isEmpty&&active.length>1;
  return Scaffold(
   floatingActionButton:FloatingActionButton(heroTag:null,tooltip:oneOff?'Добавить расход':'Добавить услугу',onPressed:oneOff?()=>expenseListKey.currentState?.edit():catalog,child:const Icon(Symbols.add_rounded)),
   body:CashewPage(key:widget.pageKey,title:widget.embedded?'Расходы':'Услуги и тарифы',backButton:!widget.embedded,allowDismiss:!widget.embedded&&!dragging,scrollToTop:false,
    actions:const [],
    children:[
     if(widget.embedded)Padding(padding:const EdgeInsets.fromLTRB(18,0,18,16),child:SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('Услуги')),ButtonSegment(value:true,label:Text('Разовые'))],selected:{oneOff},onSelectionChanged:(v)=>setState(()=>oneOff=v.first))),
     if(oneOff)ExpenseList(key:expenseListKey,ledger:ledger,onChange:changed),
     if(!oneOff)TextInput(labelText:'Поиск услуг',icon:Symbols.search_rounded,onChanged:(v)=>setState(()=>search=v)),
     const SizedBox(height:8),
     if(!oneOff&&active.isEmpty&&archived.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Caption('Услуги не найдены')),
    ],slivers:[
     if(!oneOff&&canReorder)SliverReorderableList(itemCount:active.length,
      onReorderStart:(_){HapticFeedback.heavyImpact();setState(()=>dragging=true);},
      onReorderEnd:(_)=>setState(()=>dragging=false),onReorder:(a,b)=>reorder(active,a,b),
      itemBuilder:(ctx,i)=>KeyedSubtree(key:ValueKey(active[i].id),child:entry(active[i],dragIndex:i)))
     else if(!oneOff)SliverList(delegate:SliverChildListDelegate([for(final s in active)entry(s)])),
     if(!oneOff&&archived.isNotEmpty)SliverList(delegate:SliverChildListDelegate([const SectionTitle('Архив'),for(final s in archived)entry(s,archived:true)])),
     const SliverToBoxAdapter(child:SizedBox(height:80)),
    ]));
 }
}
class ServiceCatalog extends StatefulWidget{
 const ServiceCatalog({super.key});
 @override State<ServiceCatalog> createState()=>_ServiceCatalogState();
}
class _ServiceCatalogState extends State<ServiceCatalog>{
 String search='';
 @override Widget build(BuildContext context){
  final matches=serviceTemplates.where((t)=>t[0].toLowerCase().contains(search.trim().toLowerCase())).toList();
  return Scaffold(body:CashewPage(title:'Добавить услугу',backButton:true,allowDismiss:true,children:[
   TextInput(labelText:'Поиск',icon:Symbols.search_rounded,onChanged:(v)=>setState(()=>search=v)),
   const SizedBox(height:8),
   SettingsRow(title:'Своя услуга',subtitle:'Создать вручную',icon:Symbols.add_rounded,onTap:()=>Navigator.pop(context,serviceTemplates.last)),
   for(final t in matches.where((t)=>t!=serviceTemplates.last))SettingsRow(title:t[0],icon:serviceIcon(t[3]),
    subtitle:kinds[t[1]],onTap:()=>Navigator.pop(context,t)),
  ]));
 }
}
class ServiceEditor extends StatefulWidget{
 const ServiceEditor({super.key,required this.ledger,this.original,this.template});
 final Ledger ledger;
 final Service? original;
 final List<String>? template;
 @override State<ServiceEditor> createState()=>_ServiceEditorState();
}
class _ServiceEditorState extends State<ServiceEditor>{
 Service? get original=>widget.original;
 late final List<String> template=widget.template??serviceTemplates.last;
 late String name=original?.name??(template[0]=='Своя услуга'?'':template[0]);
 late String kind=original?.kind??template[1],unit=original?.unit??template[2],icon=original?.icon??template[3];
 late int color=original?.color??widget.ledger.accent;
 late String effective=widget.ledger.periods[duePeriod()]?.complete==true?shiftPeriod(duePeriod(),1):duePeriod();
 late String rate=original?.rateAt(effective)??'';
 late final String initialRate=original?.rateAt(effective)??'';
 final nameFocus=FocusNode();
 final rateFocus=FocusNode();
 bool closing=false,allowPop=false;
 String? error;
 bool get kindLocked=>original!=null;
 bool get dirty=>name!=(original?.name??(template[0]=='Своя услуга'?'':template[0]))||kind!=(original?.kind??template[1])||
  unit!=(original?.unit??template[2])||icon!=(original?.icon??template[3])||color!=(original?.color??widget.ledger.accent)||rate!=initialRate;
 @override void dispose(){nameFocus.dispose();rateFocus.dispose();super.dispose();}
 void finish(Service? s){if(!mounted)return;setState(()=>allowPop=true);WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)Navigator.pop(context,s);});}
 Future<void> back()async{
  if(closing)return;
  if(!dirty){finish(null);return;}
  closing=true;final yes=await ask(context,'Отменить изменения?','Несохранённые настройки будут потеряны.','Отменить изменения');closing=false;
  if(yes==true&&mounted)finish(null);
 }
 Future<void> consumptionHistory()async{
  final service=original;
  if(service==null)return;
  final periods=widget.ledger.periods.values.toList()..sort((a,b)=>b.period.compareTo(a.period));
  final entries=<Widget>[
   for(final c in periods)
    for(final l in c.lines.where((l)=>l.id==service.id&&l.usage!=null))
     LedgerRow(leading:ServiceGlyph(icon:l.icon,color:l.color),title:monthName(c.period),
      subtitle:chargeSummary(l),value:money(l.amount),onTap:()=>cashewSheet<void>(context,monthName(c.period),(_)=>Column(
       crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(l.kind=='meter')...[
         Caption('Предыдущие: '+l.previous+' '+l.unit),Caption('Текущие: '+l.current+' '+l.unit),
        ],
        Caption('Расход: '+quantity(l.usage)+' '+l.unit),Caption(rateLabel(l)),
        TextFont(text:money(l.amount),fontSize:24,fontWeight:FontWeight.bold),
       ]))),
  ];
  await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>Scaffold(body:CashewPage(
   title:'История потребления',backButton:true,allowDismiss:true,children:[
    Padding(padding:const EdgeInsets.all(18),child:Caption(service.name)),
    if(entries.isEmpty)const Padding(padding:EdgeInsets.all(18),child:Caption('Нет сохранённых показаний')),
    ...entries,
   ]))));
 }
 Future<void> pickIcon()async{
  FocusManager.instance.primaryFocus?.unfocus();
  final v=await cashewSheet<String>(context,'Выбрать иконку',(_)=>ServiceIconPicker(initial:icon,labels:iconLabels));
  if(v!=null&&mounted)setState(()=>icon=v);
 }
 void save(){
  if(name.trim().isEmpty){nameFocus.requestFocus();return;}
  if((kind=='meter'||kind=='quantity')&&unit.trim().isEmpty){setState(()=>error='Укажите единицу измерения');return;}
  if(kind!='manual'&&scaled(rate,kind=='fixed'?2:4)==null){setState(()=>error='Укажите корректный тариф');rateFocus.requestFocus();return;}
  final rates=<String,String>{...?original?.rates};
  if(kind!='manual'&&(original==null||rate!=initialRate))rates[effective]=rate;
  finish(Service(id:original?.id??'service-'+DateTime.now().microsecondsSinceEpoch.toString(),name:name.trim(),kind:kind,
   unit:kind=='fixed'?'мес.':unit.trim(),icon:icon,color:color,start:original?.start??effective,rates:rates,until:original?.until));
 }
 @override Widget build(BuildContext context){
  final preview=Charge(id:'preview',name:name.trim().isEmpty?'Название услуги':name.trim(),kind:kind,unit:unit,icon:icon,color:color,rate:rate);
  return PopScope<Service>(canPop:allowPop||!dirty,onPopInvokedWithResult:(didPop,_) {if(!didPop)back();},
   child:Scaffold(body:CashewPage(title:original==null?'Новая услуга':'Редактировать услугу',backButton:true,allowDismiss:true,onBack:back,onDismiss:back,
    footer:SaveBottomButton(label:name.trim().isEmpty?'Указать название':kind!='manual'&&scaled(rate,kind=='fixed'?2:4)==null?'Указать тариф':original==null?'Добавить услугу':'Сохранить изменения',onTap:save),
    children:[
     Row(children:[
      Padding(padding:const EdgeInsetsDirectional.only(start:13,end:18),child:SizedBox(height:126,child:Center(
       child:AnimatedSwitcher(duration:const Duration(milliseconds:300),child:Tooltip(key:ValueKey('$icon-$color'),message:'Выбрать иконку',child:CategoryIcon(
        icon:serviceIcon(icon),color:Color(color),size:50,sizePadding:30,onTap:pickIcon)))))),
      Expanded(child:Padding(padding:const EdgeInsetsDirectional.only(end:20),child:TextInput(labelText:'Название',
       initialValue:name,focusNode:nameFocus,padding:EdgeInsetsDirectional.zero,bubbly:false,fontSize:27,fontWeight:FontWeight.bold,onChanged:(v)=>setState(()=>name=v)))),
     ]),
     ServiceColorStrip(color:color,themeColor:widget.ledger.accent,icon:icon,onChanged:(v)=>setState(()=>color=v)),
     const SectionTitle('Способ расчёта'),
     Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:DropdownButtonFormField<String>(value:kind,
      isExpanded:true,items:[for(final e in kinds.entries)DropdownMenuItem(value:e.key,child:Text(e.value))],
      onChanged:kindLocked?null:(v)=>setState(()=>kind=v!))),
     if(kindLocked)const Padding(padding:EdgeInsets.symmetric(horizontal:18,vertical:8),child:Caption('Чтобы не нарушить совместимость показаний и тарифов, для другого способа расчёта создайте новую услугу.')),
     if(kind=='meter'||kind=='quantity')Padding(padding:const EdgeInsets.fromLTRB(18,12,18,0),child:TextInput(labelText:'Единица измерения',
      initialValue:unit,readOnly:kindLocked,padding:EdgeInsetsDirectional.zero,onChanged:(v)=>setState(()=>unit=v))),
     if(kind!='manual')...[
      const SectionTitle('Тариф'),
      Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:TextInput(labelText:'Сумма / тариф, ₽',initialValue:rate,
       focusNode:rateFocus,keyboardType:const TextInputType.numberWithOptions(decimal:true),padding:EdgeInsetsDirectional.zero,
       onChanged:(v)=>setState(()=>rate=v),errorText:error)),
     ],
     Padding(padding:const EdgeInsets.fromLTRB(18,12,18,0),child:Caption('Для новых расчётов с '+monthName(effective)+'. Завершённые расчёты не изменятся.')),
     const SectionTitle('Предпросмотр'),
     ChargeRow(line:preview,subtitle:kinds[kind]!,value:kind=='fixed'?money(preview.amount):kind=='manual'?'—':rate.isEmpty?'—':rate.replaceAll('.',',')+' ₽'),
     if(error!=null)Padding(padding:const EdgeInsets.all(18),child:TextFont(text:error!,fontSize:13,textColor:Theme.of(context).colorScheme.error)),
     if(original!=null&&['meter','quantity'].contains(original!.kind))SettingsRow(title:'История потребления',icon:Symbols.history_rounded,onTap:consumptionHistory),
     if(original!=null&&original!.rates.isNotEmpty)...[
      const SectionTitle('История тарифов'),
      for(final p in (original!.rates.keys.toList()..sort()).reversed)SettingsRow(title:monthName(p),icon:Symbols.history_rounded,value:original!.rates[p]!+' ₽'),
     ],
    ])));
 }
}
