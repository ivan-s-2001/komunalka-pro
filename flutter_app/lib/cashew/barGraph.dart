// Adapted from Cashew GPL-3.0, revision 9cfbe50, widgets/barGraph.dart. Utility labels and tap callbacks replace Budget.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'compat.dart';
import 'textWidgets.dart';
class BarGraph extends StatefulWidget {
  BarGraph({
    required this.labels,
    required this.formatAxis,
    required this.formatValue,
    required this.present,
    this.onTap,
    required this.color,
    required this.dateRanges,
    required this.bars,
    required this.initialBars,
    required this.horizontalLineAt,
    required this.maxY,
    Key? key,
  }) : super(key: key);

  final Color color;
  final List<DateTimeRange> dateRanges;
  final List<BarChartGroupData> bars;
  final List<BarChartGroupData> initialBars;
  final List<String> labels;
  final String Function(double) formatAxis,formatValue;
  final List<bool> present;
  final ValueChanged<int>? onTap;

  final double? horizontalLineAt;
  final double maxY;

  @override
  State<StatefulWidget> createState() => BarGraphState();
}

class BarGraphState extends State<BarGraph> {
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 0), () {
      if (!mounted) return;
      setState(() {
        loaded = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: 10,
        end: 30,
        top: 5,
      ),
      child: Container(
        height: 190,
        child: BarChart(
          swapAnimationCurve: Curves.easeInOutCubicEmphasized,
          swapAnimationDuration: Duration(milliseconds: 1700),
          BarChartData(
            maxY: widget.maxY,
            minY: 0,
            alignment: BarChartAlignment.spaceBetween,
            barTouchData: BarTouchData(
              handleBuiltInTouches: true,
              touchTooltipData: BarTouchTooltipData(getTooltipColor:(_)=>widget.color.withOpacity(.8),tooltipRoundedRadius:8,fitInsideHorizontally:true,fitInsideVertically:true,
               getTooltipItem:(group,groupIndex,rod,rodIndex)=>widget.present[groupIndex]?BarTooltipItem(widget.labels[groupIndex]+'\n'+widget.formatValue(rod.toY),const TextStyle(color:Colors.white,fontSize:12,fontWeight:FontWeight.bold)):null),
              touchCallback:(event,response){final i=response?.spot?.touchedBarGroupIndex;if(event is FlTapUpEvent&&i!=null&&i>=0&&i<widget.present.length&&widget.present[i])widget.onTap?.call(i);},
            ),
            gridData: FlGridData(
              show: true,
              horizontalInterval: widget.maxY / 4,
              checkToShowHorizontalLine: (value) {
                if (value == widget.horizontalLineAt) {
                  return true;
                } else if (value == 0) {
                  return true;
                } else if (value > 0) {
                  return true;
                }
                return false;
              },
              getDrawingHorizontalLine: (value) {
                if (value == widget.horizontalLineAt) {
                  return FlLine(
                    dashArray: [2, 2],
                    strokeWidth: 2,
                    color: dynamicPastel(context, widget.color, amount: 0.3)
                        .withOpacity(0.7),
                  );
                } else if (value == 0) {
                  return FlLine(
                    color: dynamicPastel(context, widget.color, amount: 0.3)
                        .withOpacity(0.2),
                    strokeWidth: 2,
                  );
                } else if (value > 0) {
                  return FlLine(
                    color: dynamicPastel(context, widget.color, amount: 0.3)
                        .withOpacity(0.2),
                    strokeWidth: 2,
                    dashArray: [2, 8],
                  );
                }
                return FlLine(color: Colors.transparent, strokeWidth: 0);
              },
              getDrawingVerticalLine: (value) {
                return FlLine(
                  color: dynamicPastel(context, widget.color, amount: 0.3)
                      .withOpacity(0.2),
                  strokeWidth: 2,
                  dashArray: [2, 8],
                );
              },
            ),
            titlesData: FlTitlesData(
              show: true,
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, _) {
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(top: 8.0),
                        child: TextFont(
                          textAlign: TextAlign.center,
                          fontSize: 13,
                          text: value.toInt()>=0&&value.toInt()<widget.labels.length ? widget.labels[value.toInt()] : '',
                          textColor: dynamicPastel(context, widget.color,
                                  amount: 0.8, inverse: true)
                              .withOpacity(0.5),
                        ),
                      );
                    }),
              ),
              rightTitles:
                  AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (
                    value,
                    titleMeta,
                  ) {
                    bool show = false;
                    if (value == 0) {
                      show = true;
                    } else if (value < widget.maxY && value > 1) {
                      show = true;
                    } else {
                      return SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8.0),
                      child: TextFont(
                        textAlign: TextAlign.end,
                        text: widget.formatAxis(value),
                        textColor: dynamicPastel(context, widget.color,
                                amount: 0.5, inverse: true)
                            .withOpacity(0.3),
                        fontSize: 13,
                      ),
                    );
                  },
                  reservedSize: 48,
                  interval: (widget.maxY / 3.8),
                ),
              ),
            ),
            borderData: FlBorderData(
              show: false,
            ),
            barGroups: loaded ? widget.bars : widget.initialBars,
          ),
        ),
      ),
    );
  }
}

BarChartGroupData makeGroupData(int x, double y1, double y2, color) {
  return BarChartGroupData(
    barsSpace: 0,
    x: x,
    barRods: [
      BarChartRodData(
        fromY: 0,
        toY: y1,
        gradient: LinearGradient(
          colors: [color.withAlpha(color.alpha==0?0:120), color],
          begin: AlignmentDirectional.bottomCenter,
          end: AlignmentDirectional.topCenter,
        ),
        width: 13,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(5),
          bottomRight: Radius.circular(5),
          topLeft: Radius.circular(8),
          topRight: Radius.circular(8),
        ),
      ),
      // BarChartRodData(
      //   y: y2,
      //   colors: [color.withAlpha(120), color],
      //   width: 10,
      // ),
    ],
  );
}
