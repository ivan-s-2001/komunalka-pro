// GPL-3.0. Utility-specific page wrapper around the vendored Cashew header.
// Gesture thresholds and scroll-to-top behavior follow Cashew PageFramework.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'compat.dart';
import 'pageHeader.dart';
import 'textWidgets.dart';

class CashewPage extends StatefulWidget {
 const CashewPage({super.key,required this.title,this.children=const [],this.slivers=const [],this.actions=const [],
  this.nestedBody,this.subtitle,this.backButton=false,this.onBack,this.footer,this.padding=EdgeInsets.zero,
  this.largeHeader=false,this.scrollToTop=true,this.allowDismiss=false,this.onDismiss,this.contentTopSpacing=12,this.contentBottomSpacing=24});
 final String title;
 final List<Widget> children,actions,slivers;
 final Widget? subtitle,footer,nestedBody;
 final bool backButton,largeHeader,scrollToTop,allowDismiss;
 final EdgeInsetsGeometry padding;
 final double contentTopSpacing,contentBottomSpacing;
 final VoidCallback? onBack,onDismiss;
 @override CashewPageState createState()=>CashewPageState();
}
class CashewPageState extends State<CashewPage> with TickerProviderStateMixin {
 final scroll=ScrollController();
 final nestedKey=GlobalKey<NestedScrollViewState>();
 Future<void> scrollToStart() async {
  const duration=Duration(milliseconds:280);
  const curve=Curves.easeOutCubic;
  final inner=nestedKey.currentState?.innerController;
  if(inner!=null&&inner.hasClients){await inner.animateTo(0,duration:duration,curve:curve);}
  if(mounted&&scroll.hasClients){await scroll.animateTo(0,duration:duration,curve:curve);}
 }
 late final AnimationController opacity=AnimationController(vsync:this,value:.5);
 late final AnimationController shift=AnimationController(vsync:this,value:0);
 late final AnimationController drag=AnimationController(vsync:this,duration:const Duration(milliseconds:220));
 late final AnimationController top=AnimationController(vsync:this,duration:const Duration(milliseconds:500));
 double x=0,y=0;
 int? pointer;
 bool edge=false,atTop=false,committed=false;
 @override void initState(){super.initState();scroll.addListener(onScroll);}
 void onScroll(){
  if(!mounted||!scroll.hasClients)return;
  final compact=!widget.largeHeader||appStateSettings['forceSmallHeader']==true||getCenteredTitleSmall(context:context,backButtonEnabled:widget.backButton);
  final h=getExpandedHeaderHeight(context,compact?56:null);
  final progress=compact?0.0:(scroll.offset/math.max(1,h-56)).clamp(0.0,1.0).toDouble();
  final nextOpacity=.5+.5*progress;
  if(opacity.value!=nextOpacity)opacity.value=nextOpacity;
  if(shift.value!=progress)shift.value=progress;
  if(scroll.offset>400){if(top.status!=AnimationStatus.forward&&top.status!=AnimationStatus.completed)top.forward();}
  else{if(top.status!=AnimationStatus.reverse&&top.status!=AnimationStatus.dismissed)top.reverse();}
 }
 void back(){if(widget.onBack!=null){widget.onBack!();}else{Navigator.maybePop(context);}}
 void down(PointerDownEvent e){
  if(!widget.allowDismiss||(!Navigator.canPop(context)&&widget.onDismiss==null)||pointer!=null)return;
  pointer=e.pointer;x=0;y=0;committed=false;
  edge=Directionality.of(context)==TextDirection.rtl?e.position.dx>MediaQuery.sizeOf(context).width-30:e.position.dx<30;
  atTop=scroll.hasClients&&scroll.offset<=0;
 }
 void move(PointerMoveEvent e){
  if(e.pointer!=pointer)return;
  if(edge){x=math.max(0.0,x+(Directionality.of(context)==TextDirection.rtl?-e.delta.dx:e.delta.dx));}
  // Ordinary vertical scrolling must not trigger route dismissal.
  if(atTop&&edge&&x>12){y=0;}
  if(!committed&&x>=90){committed=true;if(appStateSettings['closeNavigationHapticFeedback']==true)HapticFeedback.selectionClick();}
  drag.value=(math.max(x,y)/500).clamp(0.0,.6).toDouble();
 }
 void reset(){pointer=null;x=0;y=0;edge=false;atTop=false;committed=false;drag.reverse();}
 void up(PointerUpEvent e){if(e.pointer!=pointer)return;final close=x>=90;reset();if(close){if(widget.onDismiss!=null){widget.onDismiss!();}else{back();}}}
 @override void dispose(){scroll.dispose();opacity.dispose();shift.dispose();drag.dispose();top.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final Widget header=PageFrameworkSliverAppBar(title:widget.title,backButton:widget.backButton,onBackButton:back,
    animationControllerOpacity:opacity,animationControllerShift:shift,
    expandedHeight:widget.largeHeader?null:56,actions:widget.actions,subtitle:widget.subtitle,
    subtitleSize:widget.subtitle==null?null:18,
    centeredTitleSmall:widget.largeHeader?null:false);
  final view=widget.nestedBody!=null?NestedScrollView(key:nestedKey,controller:scroll,headerSliverBuilder:(_,__)=>[header],body:widget.nestedBody!):CustomScrollView(controller:scroll,slivers:[
   header,
   SliverToBoxAdapter(child:SizedBox(height:widget.contentTopSpacing)),
   SliverPadding(padding:widget.padding,sliver:SliverList(delegate:SliverChildListDelegate(widget.children))),
   ...widget.slivers,
   SliverToBoxAdapter(child:SizedBox(height:widget.contentBottomSpacing)),
  ]);
  final page=Column(children:[Expanded(child:Stack(children:[
     Positioned.fill(child:view),
     if(widget.scrollToTop)Positioned(bottom:12,right:14,child:FadeTransition(opacity:top,
      child:AnimatedBuilder(animation:top,builder:(c,child)=>IgnorePointer(ignoring:top.value<.1,child:child),
       child:FloatingActionButton.small(heroTag:null,onPressed:scrollToStart,tooltip:'Наверх',child:const Icon(Symbols.arrow_upward_rounded))))),
    ])),if(widget.footer!=null)widget.footer!]);
  if(!widget.allowDismiss)return page;
  return Listener(onPointerDown:down,onPointerMove:move,onPointerUp:up,
   onPointerCancel:(e){if(e.pointer==pointer)reset();},
   child:AnimatedBuilder(animation:drag,builder:(ctx,child)=>Transform.translate(offset:Offset(0,drag.value*120),
    child:Transform.scale(scale:1-drag.value*.18,child:child)),child:page));
 }
}
