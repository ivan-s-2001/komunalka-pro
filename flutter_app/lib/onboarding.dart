// GPL-3.0. Utility onboarding adapted from Cashew OnBoardingPage,
// revision 9cfbe50: PageView, centered scrollable pages, gradient footer,
// page indicator and fading arrow buttons.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';

class Onboarding extends StatefulWidget{
 const Onboarding({super.key,required this.onStart,required this.onRestore});
 final Future<void> Function(int) onStart;
 final Future<bool> Function() onRestore;
 @override State<Onboarding> createState()=>_OnboardingState();
}
class _OnboardingState extends State<Onboarding>{
 final controller=PageController();
 int index=0,day=5;
 bool busy=false;
 String? error;
 @override void dispose(){controller.dispose();super.dispose();}
 void go(int i){
  if(busy||i<0||i>2)return;
  controller.animateToPage(i,duration:const Duration(milliseconds:1100),curve:Curves.easeInOutCubicEmphasized);
 }
 Future<void> run(bool restore)async{
  if(busy)return;
  setState((){busy=true;error=null;});
  try{if(restore){await widget.onRestore();}else{await widget.onStart(day);}}
  catch(e){if(mounted)setState(()=>error='Не удалось завершить настройку. '+e.toString());}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Widget page(IconData icon,String title,String description,List<Widget> children)=>LayoutBuilder(builder:(ctx,c)=>
  SingleChildScrollView(padding:const EdgeInsets.fromLTRB(25,20,25,120),child:ConstrainedBox(
   constraints:BoxConstraints(minHeight:(c.maxHeight-140).clamp(0.0,double.infinity).toDouble()),
   child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),child:Column(mainAxisSize:MainAxisSize.min,children:[
    Icon(icon,size:92,color:Theme.of(ctx).colorScheme.primary),const SizedBox(height:24),
    TextFont(text:title,fontSize:25,fontWeight:FontWeight.bold,textAlign:TextAlign.center,maxLines:3),
    const SizedBox(height:12),TextFont(text:description,fontSize:16,textAlign:TextAlign.center,maxLines:8),
    const SizedBox(height:24),...children,
   ]))))));
 @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Stack(children:[
  PageView(controller:controller,physics:busy?const NeverScrollableScrollPhysics():null,onPageChanged:(v)=>setState(()=>index=v),children:[
   page(Symbols.calculate_rounded,'Квартплата','Показания, тарифы и расчёты в одном приложении. Все данные остаются на вашем устройстве.',[
    Primary('Продолжить',()=>go(1)),
   ]),
   page(Symbols.calendar_month_rounded,'Расчётный цикл','Выберите день, когда обычно снимаете показания и рассчитываете квартплату.',[
    DropdownButtonFormField<int>(value:day,decoration:const InputDecoration(labelText:'Расчётный день'),
     items:[for(var i=1;i<=31;i++)DropdownMenuItem(value:i,child:Text(i.toString()+' число'))],
     onChanged:busy?null:(v)=>setState(()=>day=v!)),
    const SizedBox(height:12),Caption('Пример: '+monthName(duePeriod())+' — '+dateLabel(boundary(duePeriod(),day))+' – '+dateLabel(boundary(shiftPeriod(duePeriod(),1),day))),
    const SizedBox(height:20),Primary('Продолжить',()=>go(2)),
   ]),
   page(Symbols.backup_rounded,'Начать работу','Создайте новый расчёт или восстановите существующую JSON-копию. Восстановление сохранит настройки из файла.',[
    Primary('Начать',()=>run(false),disabled:busy),
    const SizedBox(height:8),Primary('Восстановить из JSON',()=>run(true),icon:Symbols.upload_rounded,disabled:busy),
    if(busy)const Padding(padding:EdgeInsets.all(14),child:CircularProgressIndicator()),
    if(error!=null)Padding(padding:const EdgeInsets.all(12),child:TextFont(text:error!,fontSize:14,textColor:Theme.of(context).colorScheme.error,maxLines:8)),
   ]),
  ]),
  Positioned(left:0,right:0,bottom:0,child:IgnorePointer(child:Container(height:100,decoration:BoxDecoration(gradient:LinearGradient(
   colors:[Theme.of(context).scaffoldBackgroundColor.withOpacity(0),Theme.of(context).scaffoldBackgroundColor],
   begin:Alignment.topCenter,end:Alignment.bottomCenter,stops:const [.1,1]))))),
  Positioned(left:18,right:18,bottom:15,child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
   IgnorePointer(ignoring:index==0||busy,child:AnimatedOpacity(opacity:index==0?0:1,duration:const Duration(milliseconds:200),
    child:IconButton.filledTonal(tooltip:'Предыдущий шаг',icon:const Icon(Symbols.arrow_back_rounded),onPressed:()=>go(index-1),iconSize:28))),
   Row(children:[for(var i=0;i<3;i++)Padding(padding:const EdgeInsets.all(4),child:Tappable(color:Colors.transparent,borderRadius:12,
    onTap:busy?null:()=>go(i),child:AnimatedContainer(duration:const Duration(milliseconds:200),width:i==index?20:8,height:8,
     decoration:BoxDecoration(color:i==index?Theme.of(context).colorScheme.primary:Theme.of(context).colorScheme.outlineVariant,borderRadius:BorderRadius.circular(10)))))]),
   IgnorePointer(ignoring:index==2||busy,child:AnimatedOpacity(opacity:index==2?0:1,duration:const Duration(milliseconds:200),
    child:IconButton.filledTonal(tooltip:'Следующий шаг',icon:const Icon(Symbols.arrow_forward_rounded),onPressed:()=>go(index+1),iconSize:28))),
  ])),
 ])));
}
