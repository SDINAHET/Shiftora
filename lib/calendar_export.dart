import 'dart:convert';
import 'shift.dart';
String _escape(String s)=>s.replaceAll('\\','\\\\').replaceAll('\r\n','\\n').replaceAll('\r','\\n').replaceAll('\n','\\n').replaceAll(';','\\;').replaceAll(',','\\,');
String _stamp(DateTime value){
  final d=value.toUtc();
  String p(int x)=>x.toString().padLeft(2,'0');
  return '${d.year}${p(d.month)}${p(d.day)}T${p(d.hour)}${p(d.minute)}${p(d.second)}Z';
}
String _fold(String line){
  final out=StringBuffer();var bytes=0;
  for(final rune in line.runes){
    final char=String.fromCharCode(rune);final n=utf8.encode(char).length;
    if(bytes+n>75){out.write('\r\n ');bytes=1;}
    out.write(char);bytes+=n;
  }
  return out.toString();
}
String calendarIcs(Iterable<Shift> shifts,{required String Function(Shift) title,DateTime? now}){
  final stamp=_stamp(now??DateTime.now());
  final lines=['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//Shiftora//Work calendar//EN','CALSCALE:GREGORIAN',
    for(final s in shifts)...['BEGIN:VEVENT','UID:${base64Url.encode(utf8.encode(s.id))}@shiftora.local','DTSTAMP:$stamp','DTSTART:${_stamp(shiftStart(s))}','DTEND:${_stamp(shiftEnd(s))}','SUMMARY:${_escape(title(s))}','END:VEVENT'],'END:VCALENDAR'];
  return '${lines.map(_fold).join('\r\n')}\r\n';
}
