// GPL-3.0. Utility billing domain; independent of the Cashew widgets.
import 'dart:convert';
import 'dart:math' as math;

const maxSafe = 9007199254740991;
int? scaled(String raw, int places) {
  final s = raw.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(s)) return null;
  final parts = s.split('.');
  final fraction = parts.length == 2 ? parts[1] : '';
  if (fraction.length > places) return null;
  final n = BigInt.parse(parts[0] + fraction.padRight(places, '0'));
  return n > BigInt.from(maxSafe) ? null : n.toInt();
}
String decimal(int n, int places) {
  final s = n.toString().padLeft(places + 1, '0');
  if (places == 0) return s;
  return s.substring(0, s.length - places) + '.' + s.substring(s.length - places);
}
int? cost(int volume, int rate) {
  final n = (BigInt.from(volume) * BigInt.from(rate) + BigInt.from(50000)) ~/ BigInt.from(100000);
  return n > BigInt.from(maxSafe) ? null : n.toInt();
}
bool validPeriod(String p) => RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(p) &&
    int.parse(p.substring(0,4)) >= 1900;
String periodOf(DateTime d) => d.year.toString().padLeft(4,'0')+'-'+d.month.toString().padLeft(2,'0');
String shiftPeriod(String p, int delta) {
  if (!validPeriod(p)) throw const FormatException('Некорректный месяц');
  final d = DateTime(int.parse(p.substring(0,4)), int.parse(p.substring(5))+delta, 1);
  final result = periodOf(d);
  if (!validPeriod(result)) throw const FormatException('Месяц вне диапазона');
  return result;
}
String duePeriod([DateTime? today]) => shiftPeriod(periodOf(today ?? DateTime.now()), -1);
DateTime boundary(String period, int day) {
  final y = int.parse(period.substring(0,4)), m = int.parse(period.substring(5));
  final last = DateTime(y,m+1,0).day;
  return DateTime(y,m,day.clamp(1,last).toInt());
}
Map<String,dynamic> mapOf(Object? v) => Map<String,dynamic>.from(v as Map);
String stringOf(Object? v) => v is String ? v : throw const FormatException('Ожидается строка');

class Service {
  Service({required this.id, required this.name, required this.kind, required this.unit,
    required this.icon, required this.color, required this.start, Map<String,String>? rates, this.until})
      : rates = rates ?? {};
  final String id, name, kind, unit, icon, start;
  final int color;
  final Map<String,String> rates;
  String? until;
  bool activeAt(String period) => period.compareTo(start)>=0 && (until==null || period.compareTo(until!)<0);
  String rateAt(String period) {
    final keys = rates.keys.where((p)=>p.compareTo(period)<=0).toList()..sort();
    return keys.isEmpty ? '' : rates[keys.last]!;
  }
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'kind':kind,'unit':unit,'icon':icon,'color':color,'start':start,'until':until,'rates':rates};
  factory Service.fromJson(Map<String,dynamic> j) {
    final s=Service(id:stringOf(j['id']),name:stringOf(j['name']),kind:stringOf(j['kind']),
      unit:stringOf(j['unit']),icon:stringOf(j['icon']),color:j['color'] as int,start:stringOf(j['start']),
      until:j['until'] as String?,rates:Map<String,String>.from(j['rates'] as Map));
    if(s.id.isEmpty||s.name.trim().isEmpty||!['fixed','meter','quantity','manual'].contains(s.kind)||
       !validPeriod(s.start)||(s.until!=null&&!validPeriod(s.until!))||
       s.rates.entries.any((e)=>!validPeriod(e.key)||scaled(e.value,s.kind=='fixed'?2:4)==null)) {
      throw const FormatException('Некорректная услуга');
    }
    return s;
  }
}
class Charge {
  Charge({required this.id,required this.name,required this.kind,required this.unit,required this.icon,
    required this.color,required this.rate,this.previous='',this.current=''});
  final String id,name,kind,unit,icon;
  final int color;
  String rate,previous,current;
  factory Charge.fromService(Service s,String period,{String previous=''}) =>
    Charge(id:s.id,name:s.name,kind:s.kind,unit:s.unit,icon:s.icon,color:s.color,rate:s.rateAt(period),previous:previous);
  int? get usage {
    final c=scaled(current,3);
    if(c==null)return null;
    if(kind=='quantity')return c;
    final p=scaled(previous,3);
    return p==null||c<p?null:c-p;
  }
  int? get amount {
    if(kind=='fixed')return scaled(rate,2);
    if(kind=='manual')return scaled(current,2);
    final u=usage,r=scaled(rate,4);
    return u==null||r==null?null:cost(u,r);
  }
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'kind':kind,'unit':unit,'icon':icon,'color':color,'rate':rate,'previous':previous,'current':current};
  factory Charge.fromJson(Map<String,dynamic> j) {
    final c=Charge(id:stringOf(j['id']),name:stringOf(j['name']),kind:stringOf(j['kind']),unit:stringOf(j['unit']),
      icon:stringOf(j['icon']),color:j['color'] as int,rate:stringOf(j['rate']),previous:stringOf(j['previous']),current:stringOf(j['current']));
    if(c.name.trim().isEmpty||!['fixed','meter','quantity','manual'].contains(c.kind))throw const FormatException('Некорректная строка');
    return c;
  }
}
class Adjustment {
  Adjustment(this.name,this.kopecks);
  final String name;
  final int kopecks;
  Map<String,dynamic> toJson()=>{'name':name,'kopecks':kopecks};
  factory Adjustment.fromJson(Map<String,dynamic> j) {
    final a=Adjustment(stringOf(j['name']),j['kopecks'] as int);
    if(a.name.trim().isEmpty||a.kopecks.abs()>maxSafe)throw const FormatException('Некорректная корректировка');
    return a;
  }
}
class ExpenseReturn {
  ExpenseReturn(this.date,this.amount);
  final String date;
  final int amount;
  Map<String,dynamic> toJson()=>{'date':date,'amount':amount};
  factory ExpenseReturn.fromJson(Map<String,dynamic> j){
    final r=ExpenseReturn(stringOf(j['date']),j['amount'] as int);
    if(DateTime.tryParse(r.date)==null||r.amount<=0||r.amount>maxSafe)throw const FormatException('Возврат');
    return r;
  }
}
class Expense {
  Expense({required this.id,required this.name,required this.date,required this.amount,
    this.icon='repair',this.color=0xffb78952,this.status='none',this.approved=0,
    this.method='fixed',this.serviceId='',this.start='2026-12',this.parameter=0,
    this.paused=false,this.note='',List<ExpenseReturn>? returns,Map<String,int>? schedule})
    :returns=returns??[],schedule=schedule??{};
  final String id,name,date,icon,status,method,serviceId,start,note;
  final int amount,color,approved,parameter;
  bool paused;
  final List<ExpenseReturn> returns;
  final Map<String,int> schedule;
  int get returned=>returns.fold(0,(a,b)=>a+b.amount);
  int requested(String period,int base){
    if(status!='approved'||paused||method=='direct'||period.compareTo(start)<0||base<=0)return 0;
    switch(method){
      case 'fixed':return parameter;
      case 'target':return math.max(0,base-parameter);
      case 'percent':return ((BigInt.from(base)*BigInt.from(parameter)+BigInt.from(5000))~/BigInt.from(10000)).toInt();
      case 'parts':return parameter<=0?0:((BigInt.from(approved)+BigInt.from(parameter-1))~/BigInt.from(parameter)).toInt();
      case 'full':return base;
      case 'custom':return schedule[period]??0;
      default:return 0;
    }
  }
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'date':date,'amount':amount,'icon':icon,'color':color,'status':status,'approved':approved,'method':method,'serviceId':serviceId,'start':start,'parameter':parameter,'paused':paused,'note':note,'returns':returns.map((r)=>r.toJson()).toList(),'schedule':schedule};
  factory Expense.fromJson(Map<String,dynamic> j){
    final e=Expense(id:stringOf(j['id']),name:stringOf(j['name']),date:stringOf(j['date']),amount:j['amount'] as int,icon:stringOf(j['icon']),color:j['color'] as int,status:stringOf(j['status']),approved:j['approved'] as int,method:stringOf(j['method']),serviceId:stringOf(j['serviceId']),start:stringOf(j['start']),parameter:j['parameter'] as int,paused:j['paused'] as bool,note:stringOf(j['note']),returns:(j['returns'] as List).map((v)=>ExpenseReturn.fromJson(mapOf(v))).toList(),schedule:Map<String,int>.from(j['schedule'] as Map? ?? {}));
    if(e.id.isEmpty||e.name.trim().isEmpty||DateTime.tryParse(e.date)==null||e.amount<=0||e.amount>maxSafe||e.approved<0||e.approved>e.amount||e.returned>e.approved||!['none','pending','approved'].contains(e.status)||!['fixed','target','percent','parts','full','direct','custom'].contains(e.method)||!validPeriod(e.start)||e.start=='9999-12'||e.parameter<0||e.parameter>maxSafe||(e.method=='percent'&&e.parameter>10000)||e.schedule.entries.any((v)=>!validPeriod(v.key)||v.value<0||v.value>maxSafe))throw const FormatException('Разовый расход');
    return e;
  }
}
class ExpenseCredit {
  ExpenseCredit(this.expenseId,this.serviceId,this.name,this.amount);
  final String expenseId,serviceId,name;
  final int amount;
  Map<String,dynamic> toJson()=>{'expenseId':expenseId,'serviceId':serviceId,'name':name,'amount':amount};
  factory ExpenseCredit.fromJson(Map<String,dynamic> j){
    final c=ExpenseCredit(stringOf(j['expenseId']),stringOf(j['serviceId']),stringOf(j['name']),j['amount'] as int);
    if(c.amount<=0||c.amount>maxSafe)throw const FormatException('Зачёт');
    return c;
  }
}
class Calculation {
  Calculation(this.period,this.cycleDay,this.lines,{List<Adjustment>? adjustments,this.note='',this.paymentDay,this.paidAmount,this.paidOn,List<ExpenseCredit>? credits,this.creditsFinalized=false}):adjustments=adjustments??[],credits=credits??[];
  final String period;
  final int cycleDay;
  final List<Charge> lines;
  final List<Adjustment> adjustments;
  String note;
  final List<ExpenseCredit> credits;
  List<ExpenseCredit> previewCredits=[];
  bool creditsFinalized;
  List<ExpenseCredit> get allCredits=>[...credits,...previewCredits];
  int get creditTotal=>allCredits.fold(0,(a,b)=>a+b.amount);
  int? paymentDay,paidAmount;
  String? paidOn;
  DateTime? get paymentDeadline=>paymentDay==null?null:boundary(shiftPeriod(period,1),paymentDay!);
  bool get paid=>complete&&paidAmount!=null&&paidAmount==total;
  bool get paymentChanged=>paidAmount!=null&&!paid;
  void markPaid(DateTime date){if(!complete)throw StateError('Расчёт не завершён');paidAmount=total;paidOn=date.toIso8601String();}
  void clearPayment(){paidAmount=null;paidOn=null;}
  bool get calculated=>complete&&previewCredits.isEmpty;
  bool get complete=>lines.isNotEmpty&&lines.every((x)=>x.amount!=null)&&knownTotal!=null;
  bool get hasInput=>adjustments.isNotEmpty||credits.isNotEmpty||note.isNotEmpty||lines.any((x)=>x.current.isNotEmpty)||complete;
  int? get knownTotal {
    final sum=lines.fold(BigInt.zero,(BigInt a,c)=>a+BigInt.from(c.amount??0))+
      adjustments.fold(BigInt.zero,(BigInt a,c)=>a+BigInt.from(c.kopecks))-BigInt.from(creditTotal);
    if(sum.abs()>BigInt.from(maxSafe))return null;
    return sum.toInt();
  }
  int? get total=>knownTotal==null?null:knownTotal!<0?0:knownTotal;
  int get unusedCredit=>knownTotal!=null&&knownTotal!<0?-knownTotal!:0;
  DateTime get start=>boundary(period,cycleDay);
  DateTime get end=>boundary(shiftPeriod(period,1),cycleDay);
  Map<String,dynamic> toJson()=>{'period':period,'cycleDay':cycleDay,'lines':lines.map((e)=>e.toJson()).toList(),
    'adjustments':adjustments.map((e)=>e.toJson()).toList(),'note':note,'paymentDay':paymentDay,'paidAmount':paidAmount,'paidOn':paidOn,'credits':credits.map((x)=>x.toJson()).toList(),'creditsFinalized':creditsFinalized};
  factory Calculation.fromJson(Map<String,dynamic> j) {
    final p=stringOf(j['period']), day=j['cycleDay'] as int;
    if(!validPeriod(p)||p=='9999-12'||day<1||day>31)throw const FormatException('Некорректный период');
    final lines=(j['lines'] as List).map((e)=>Charge.fromJson(mapOf(e))).toList();
    if(lines.map((e)=>e.id).toSet().length!=lines.length)throw const FormatException('Повтор услуги');
    final paymentDay=j['paymentDay'] as int?,paidAmount=j['paidAmount'] as int?,paidOn=j['paidOn'] as String?;
    if((paymentDay!=null&&(paymentDay<1||paymentDay>31))||(paidAmount!=null&&(paidAmount<0||paidAmount>maxSafe))||
       ((paidAmount==null)!=(paidOn==null))||(paidOn!=null&&DateTime.tryParse(paidOn)==null))throw const FormatException('Некорректная оплата');
    return Calculation(p,day,lines,paymentDay:paymentDay,paidAmount:paidAmount,paidOn:paidOn,creditsFinalized:j['creditsFinalized'] as bool? ?? (lines.isNotEmpty&&lines.every((x)=>x.amount!=null)),credits:(j['credits'] as List? ?? []).map((v)=>ExpenseCredit.fromJson(mapOf(v))).toList(),adjustments:(j['adjustments'] as List).map((e)=>Adjustment.fromJson(mapOf(e))).toList(),note:stringOf(j['note']));
  }
}
class Ledger {
  Ledger({required this.services,required this.periods,this.cycleDay=5,this.paymentDay,this.theme='system',this.accent=0xff1b447a,this.numberAnimation=true,this.compactHeaders=false,this.closeHaptics=true,this.showHomeMeters=true,this.showHomeCharges=true,this.showHomeGraph=true,List<Expense>? expenses}):expenses=expenses??[];
  final List<Service> services;
  final Map<String,Calculation> periods;
  final List<Expense> expenses;
  int cycleDay,accent;
  int? paymentDay;
  String theme;
  bool numberAnimation,compactHeaders,closeHaptics,showHomeMeters,showHomeCharges,showHomeGraph;
  static List<Service> defaults()=>[
    Service(id:'rent',name:'Аренда',kind:'fixed',unit:'мес.',icon:'key',color:0xff7086ae,start:'1900-01'),
    Service(id:'electricity',name:'Электроэнергия',kind:'meter',unit:'кВт·ч',icon:'electric_bolt',color:0xffe6ac37,start:'1900-01'),
    Service(id:'hotWater',name:'Горячая вода',kind:'meter',unit:'м³',icon:'shower',color:0xffdc756b,start:'1900-01'),
    Service(id:'coldWater',name:'Холодная вода',kind:'meter',unit:'м³',icon:'water_drop',color:0xff609add,start:'1900-01'),
  ];
  factory Ledger.empty()=>Ledger(services:defaults(),periods:{});
  Calculation open(String p) {
    if(!validPeriod(p)||p=='9999-12')throw const FormatException('Некорректный месяц');
    final calculation=periods.putIfAbsent(p,(){
      final old=p=='1900-01'?null:periods[shiftPeriod(p,-1)];
      return Calculation(p,cycleDay,services.where((s)=>s.activeAt(p)).map((s){
        String previous='';
        for(final x in old?.lines??<Charge>[]){
          if(x.id==s.id&&x.kind=='meter'&&x.usage!=null)previous=x.current;
        }
        return Charge.fromService(s,p,previous:previous);
      }).toList(),paymentDay:paymentDay);
    });
    refreshCredits();return calculation;
  }
  int credited(String id)=>periods.values.expand((c)=>c.credits).where((c)=>c.expenseId==id).fold(0,(a,c)=>a+c.amount);
  int remaining(Expense e)=>math.max(0,e.approved-e.returned-credited(e.id));
  List<ExpenseCredit> allocateCredits(String period,Map<String,int> base,List<ExpenseCredit> existing,Map<String,int> remainingById){
    final capacity=Map<String,int>.of(base);
    for(final cr in existing){capacity[cr.serviceId]=math.max(0,(capacity[cr.serviceId]??0)-cr.amount);}
    final result=<ExpenseCredit>[];
    for(final e in expenses){
      if(existing.any((x)=>x.expenseId==e.id))continue;
      final amount=math.min(remainingById[e.id]??0,math.min(capacity[e.serviceId]??0,e.requested(period,base[e.serviceId]??0)));
      if(amount<=0)continue;
      result.add(ExpenseCredit(e.id,e.serviceId,e.name,amount));
      capacity[e.serviceId]=(capacity[e.serviceId]??0)-amount;
      remainingById[e.id]=(remainingById[e.id]??0)-amount;
    }
    return result;
  }
  void refreshCredits(){
    final remainingById={for(final e in expenses)e.id:remaining(e)};
    for(final c in periods.values){
      c.previewCredits=c.creditsFinalized?[]:allocateCredits(c.period,{for(final line in c.lines)line.id:line.amount??0},c.credits,Map.of(remainingById));
    }
  }
  Map<String,List<ExpenseCredit>> forecastCredits(String start,{int months=120}){
    final result=<String,List<ExpenseCredit>>{};
    final remainingById={for(final e in expenses)e.id:remaining(e)};
    for(var i=0;i<months;i++){
      if(remainingById.values.every((v)=>v==0))break;
      String p;
      try{p=shiftPeriod(start,i);}on FormatException{break;}
      if(p=='9999-12')break;
      final c=periods[p];
      if(c?.creditsFinalized==true)continue;
      final base=c==null?{for(final s in services.where((x)=>x.activeAt(p)&&x.kind=='fixed'))s.id:scaled(s.rateAt(p),2)??0}:{for(final l in c.lines)l.id:l.amount??0};
      final credits=allocateCredits(p,base,c?.credits??[],remainingById);
      if(credits.isNotEmpty)result[p]=credits;
    }
    return result;
  }
  void commitCredits(Calculation c){
    if(!c.complete){refreshCredits();return;}
    final capacity={for(final line in c.lines)line.id:line.amount??0};
    final kept=<ExpenseCredit>[];
    for(final cr in c.credits){
      final amount=math.min(cr.amount,capacity[cr.serviceId]??0);
      if(amount>0){kept.add(ExpenseCredit(cr.expenseId,cr.serviceId,cr.name,amount));capacity[cr.serviceId]=(capacity[cr.serviceId]??0)-amount;}
    }
    c.credits..clear()..addAll(kept);
    refreshCredits();
    if(c.complete){c.credits.addAll(c.previewCredits);c.previewCredits=[];c.creditsFinalized=true;}
    refreshCredits();
  }
  void putExpense(Expense e,{String? recalculatePeriod}){
    final i=expenses.indexWhere((x)=>x.id==e.id);
    if(e.approved<credited(e.id)+e.returned)throw StateError('Компенсация меньше проведённых зачётов');
    if(i<0){expenses.add(e);}else{expenses[i]=e;}
    final c=periods[recalculatePeriod];
    if(e.status=='approved'&&e.method!='direct'){
      if(c!=null&&c.period.compareTo(e.start)>=0)c.creditsFinalized=false;
      final first=periods[e.start];if(first!=null)first.creditsFinalized=false;
    }
    refreshCredits();
  }
  Map<String,dynamic> toJson()=>{'version':4,'cycleDay':cycleDay,'paymentDay':paymentDay,'theme':theme,'accent':accent,'numberAnimation':numberAnimation,'compactHeaders':compactHeaders,'closeHaptics':closeHaptics,'showHomeMeters':showHomeMeters,'showHomeCharges':showHomeCharges,'showHomeGraph':showHomeGraph,
    'expenses':expenses.map((e)=>e.toJson()).toList(),'services':services.map((e)=>e.toJson()).toList(),'periods':periods.map((k,v)=>MapEntry(k,v.toJson()))};
  String encode()=>jsonEncode(toJson());
  factory Ledger.decode(String data) {
    final j=mapOf(jsonDecode(data));
    if(j['version']==1||j['version']==2)return Ledger.legacy(j);
    if(j['version']!=3&&j['version']!=4)throw const FormatException('Неизвестная версия копии');
    final l=Ledger(expenses:(j['expenses'] as List? ?? []).map((v)=>Expense.fromJson(mapOf(v))).toList(),services:(j['services'] as List).map((e)=>Service.fromJson(mapOf(e))).toList(),
      periods:mapOf(j['periods']).map((k,v)=>MapEntry(k,Calculation.fromJson(mapOf(v)))),
      cycleDay:j['cycleDay'] as int,paymentDay:j['paymentDay'] as int?,theme:stringOf(j['theme']),accent:j['accent'] as int,numberAnimation:j['numberAnimation'] as bool? ?? true,compactHeaders:j['compactHeaders'] as bool? ?? false,closeHaptics:j['closeHaptics'] as bool? ?? true,showHomeMeters:j['showHomeMeters'] as bool? ?? true,showHomeCharges:j['showHomeCharges'] as bool? ?? true,showHomeGraph:j['showHomeGraph'] as bool? ?? true);
    if(l.cycleDay<1||l.cycleDay>31||(l.paymentDay!=null&&(l.paymentDay!<1||l.paymentDay!>31))||!['system','light','dark'].contains(l.theme)||
       l.services.map((s)=>s.id).toSet().length!=l.services.length||
       l.periods.entries.any((e)=>e.key!=e.value.period))throw const FormatException('Некорректная копия');
    if(l.expenses.map((e)=>e.id).toSet().length!=l.expenses.length||l.expenses.any((e)=>l.credited(e.id)+e.returned>e.approved)||l.periods.values.expand((c)=>c.credits).any((c)=>!l.expenses.any((e)=>e.id==c.expenseId)))throw const FormatException('Некорректные компенсации');
    l.refreshCredits();return l;
  }
  factory Ledger.legacy(Map<String,dynamic> j) {
    final l=Ledger.empty();
    final tariffs=mapOf(j['tariffs']);
    for(final s in l.services){
      for(final t in (tariffs[s.id] as List? ?? [])){
        final entry=mapOf(t);final p=stringOf(entry['period']),v=stringOf(entry['value']);
        if(!validPeriod(p)||scaled(v,s.kind=='fixed'?2:4)==null)throw const FormatException('Некорректный тариф');
        s.rates[p]=v;
      }
    }
    final records=mapOf(j['records']),drafts=mapOf(j['drafts']);
    if(records.keys.any(drafts.containsKey))throw const FormatException('В копии есть незавершённое редактирование сохранённого месяца. Завершите его в старом приложении.');
    void convert(String p,Map<String,dynamic> d,{required bool saved}){
      if(!validPeriod(p)||p=='9999-12'||d['period']!=p)throw const FormatException('Некорректный месяц');
      final meters=mapOf(d['meters']);
      final lines=l.services.map((s){
        final c=Charge.fromService(s,p);
        if(s.id=='rent'){c.rate=stringOf(d['rent']);}
        else {final m=mapOf(meters[s.id]);c.rate=stringOf(m['rate']);c.previous=stringOf(m['prev']);c.current=stringOf(m['curr']);}
        return c;
      }).toList();
      final extra=scaled(stringOf(d['extra']),2),credit=scaled(stringOf(d['credit']),2);
      if(extra==null||credit==null)throw const FormatException('Некорректная корректировка в старой копии');
      final c=Calculation(p,5,lines,adjustments:[if(extra>0)Adjustment('Дополнительные начисления',extra),if(credit>0)Adjustment('Зачёт',-credit)],note:stringOf(d['note']));
      if(saved&&!c.complete)throw const FormatException('Некорректный сохранённый расчёт');
      l.periods[p]=c;
    }
    records.forEach((p,v)=>convert(p,mapOf(mapOf(v)['draft']),saved:true));
    drafts.forEach((p,v)=>convert(p,mapOf(v),saved:false));
    return l;
  }
}
