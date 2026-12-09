// GPL-3.0. Utility-specific editor composed from Cashew's extracted components.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/pageFramework.dart';
import 'cashew/openPopup.dart';
import 'cashew/saveBottomButton.dart';
import 'cashew/textInput.dart';
import 'cashew/textWidgets.dart';
import 'cashew/calculatorButton.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';

class AdjustmentEditor extends StatefulWidget {
 const AdjustmentEditor({super.key,required this.period,this.original});
 final String period;
 final Adjustment? original;
 @override State<AdjustmentEditor> createState()=>_AdjustmentEditorState();
}
class _AdjustmentEditorState extends State<AdjustmentEditor>{
 late String name=widget.original?.name??'';
 late String amount=widget.original==null?'':decimal(widget.original!.kopecks.abs(),2);
 late bool minus=widget.original==null||widget.original!.kopecks<0;
 String? error;
 bool allowPop=false,closing=false;
 bool get dirty=>name!=(widget.original?.name??'')||
   amount!=(widget.original==null?'':decimal(widget.original!.kopecks.abs(),2))||
   minus!=(widget.original==null||widget.original!.kopecks<0);
 void finish(Object? value){
  if(!mounted)return;
  setState(()=>allowPop=true);
  WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)Navigator.of(context).pop(value);});
 }
 Future<void> back()async{
  if(closing)return;
  if(!dirty){finish(null);return;}
  closing=true;
  final ok=await openPopup<bool>(context,title:'Отменить изменения?',
   description:'Несохранённые изменения будут потеряны.',onSubmitLabel:'Отменить изменения',onCancelLabel:'Продолжить',
   onSubmit:()=>Navigator.of(context).pop(true),onCancel:()=>Navigator.of(context).pop(false));
  closing=false;
  if(ok==true&&mounted)finish(null);
 }
 Future<void> delete()async{
  final yes=await openPopup<bool>(context,title:'Удалить корректировку?',description:'Итог месяца будет пересчитан.',
   onSubmitLabel:'Удалить',onCancelLabel:'Отмена',onSubmit:()=>Navigator.of(context).pop(true),onCancel:()=>Navigator.of(context).pop(false));
  if(yes==true&&mounted)finish('delete');
 }
 Future<void> enterAmount()async{
  final result=await cashewSheet<String>(context,'Указать сумму',(ctx)=>AmountPad(initial:amount,onDone:(v)=>Navigator.of(ctx).pop(v)));
  if(result!=null&&mounted)setState(()=>amount=result);
 }
 void save(){
  final n=scaled(amount,2);
  if(name.trim().isEmpty||n==null||n==0){setState(()=>error='Укажите название и положительную сумму');return;}
  finish(Adjustment(name.trim(),minus?-n:n));
 }
 @override Widget build(BuildContext context)=>PopScope<Object?>(canPop:allowPop||!dirty,
  onPopInvokedWithResult:(didPop,_) {if(!didPop)back();},
  child:Scaffold(body:CashewPage(largeHeader:false,title:widget.original==null?'Корректировка':'Редактировать',backButton:true,
   allowDismiss:true,onBack:back,onDismiss:back,
   actions:[if(widget.original!=null)IconButton(icon:const Icon(Symbols.delete_rounded),tooltip:'Удалить',onPressed:delete)],
   padding:const EdgeInsets.symmetric(horizontal:18),
   footer:SaveBottomButton(label:name.trim().isEmpty?'Указать причину':(scaled(amount,2)??0)==0?'Указать сумму':'Сохранить',
    onTap:(){if(name.trim().isEmpty){setState(()=>error='Укажите причину');}else if((scaled(amount,2)??0)==0){enterAmount();}else{save();}}),
   children:[
    Center(child:Caption(monthName(widget.period))),
    const SizedBox(height:18),
    Tappable(color:Theme.of(context).colorScheme.secondaryContainer,borderRadius:18,onTap:enterAmount,
     child:Padding(padding:const EdgeInsets.symmetric(vertical:24,horizontal:16),child:Column(children:[
      const Caption('Сумма корректировки'),
      const SizedBox(height:6),TextFont(text:amount.isEmpty?'—':money(scaled(amount,2)),fontSize:35,fontWeight:FontWeight.bold,maxLines:1,
       autoSizeText:true,minFontSize:18,maxFontSize:35)]))),
    const SizedBox(height:18),
    SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('Начисление')),ButtonSegment(value:true,label:Text('Вычет'))],
     selected:{minus},onSelectionChanged:(v)=>setState(()=>minus=v.first)),
    const SizedBox(height:18),
    TextInput(labelText:'Причина',initialValue:name,padding:EdgeInsetsDirectional.zero,icon:Symbols.edit_rounded,
     onChanged:(v)=>setState(()=>name=v),errorText:error,handleOnTapOutside:false),
   ])));
}
class AmountPad extends StatefulWidget{
 const AmountPad({super.key,required this.initial,required this.onDone});
 final String initial;final ValueChanged<String> onDone;
 @override State<AmountPad> createState()=>_AmountPadState();
}
class _AmountPadState extends State<AmountPad>{
 late String value=widget.initial.replaceAll(',','.');
 void add(String input){
  final next=value+input;
  if(next.length>16||!RegExp(r'^\d*(?:\.\d{0,2})?$').hasMatch(next))return;
  if(next.isNotEmpty&&next!='.'&&scaled(next,2)==null&&!next.endsWith('.'))return;
  setState(()=>value=next=='.'?'0.':next);
 }
 void remove(){if(value.isNotEmpty)setState(()=>value=value.substring(0,value.length-1));}
 @override Widget build(BuildContext context)=>Column(children:[
  Padding(padding:const EdgeInsets.symmetric(vertical:12),child:TextFont(text:(value.isEmpty?'0':value.replaceAll('.',','))+' ₽',
   fontSize:35,fontWeight:FontWeight.bold,maxLines:1,autoSizeText:true,minFontSize:18,maxFontSize:35)),
  ClipRRect(borderRadius:BorderRadius.circular(20),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:400),
   child:Column(children:[
    for(final row in [['1','2','3'],['4','5','6'],['7','8','9'],[',','0','<']])
     Row(children:[for(final k in row)CalculatorButton(label:k,disabled:k==','&&value.contains('.'),
      editAmount:()=>k=='<'?remove():add(k==','?'.':k),onLongPress:k=='<'?()=>setState(()=>value=''):null)])
   ]))),
  const SizedBox(height:16),Primary('Готово',(){
   final n=scaled(value.endsWith('.')?value.substring(0,value.length-1):value,2);
   if(n!=null&&n>0)widget.onDone(decimal(n,2));
  },disabled:(scaled(value.endsWith('.')?value.substring(0,value.length-1):value,2)??0)<=0)
 ]);
}
