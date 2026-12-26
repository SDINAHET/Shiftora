import 'package:flutter/material.dart';

/// Shiftora's own mark: two interlocking shift bands.
class ShiftoraMark extends StatelessWidget {
  final double size;
  const ShiftoraMark({super.key,this.size=36});
  @override
  Widget build(BuildContext context)=>Semantics(label:'Shiftora',image:true,child:CustomPaint(size:Size.square(size),painter:const _MarkPainter()));
}
class _MarkPainter extends CustomPainter {
  const _MarkPainter();
  @override
  void paint(Canvas canvas,Size size){
    canvas.save();
    canvas.scale(size.width/108,size.height/108);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0,0,108,108),const Radius.circular(25)),Paint()..color=const Color(0xff163d42));
    final first=Path()..moveTo(74,32)..lineTo(46,32)..cubicTo(35,32,28,39,28,48)..cubicTo(28,57,35,63,46,63)..lineTo(57,63);
    final second=Path()..moveTo(34,76)..lineTo(62,76)..cubicTo(73,76,80,69,80,60)..cubicTo(80,51,73,45,62,45)..lineTo(51,45);
    final brush=Paint()..style=PaintingStyle.stroke..strokeWidth=9..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round;
    canvas.drawPath(first,brush..color=Colors.white);
    canvas.drawPath(second,brush..color=const Color(0xff9ee4c5));
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate)=>false;
}
