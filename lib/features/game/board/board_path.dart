import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../logic/board_graph.dart';

/// 윷판 29개 노드의 화면 좌표 (원형/사각형 배치)
/// 노드 인덱스 -> Offset
class BoardPath {
  final Size size;

  BoardPath(this.size);

  Offset getOffset(int nodeIndex) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final r = w * 0.38;

    switch (nodeIndex) {
      case 0:
        return Offset(cx - r, cy);
      case 1:
        return Offset(cx - r * 0.7, cy - r * 0.7);
      case 2:
        return Offset(cx, cy - r);
      case 3:
        return Offset(cx + r * 0.7, cy - r * 0.7);
      case 4:
        return Offset(cx + r, cy);
      case 5:
        return Offset(cx + r * 0.7, cy + r * 0.7);
      case 6:
        return Offset(cx, cy + r);
      case 7:
        return Offset(cx - r * 0.7, cy + r * 0.7);
      case 8:
        return Offset(cx - r, cy);
      case 9:
        return Offset(cx - r * 0.7, cy - r * 0.7);
      case 10:
        return Offset(cx, cy - r);
      case 11:
        return Offset(cx + r * 0.7, cy - r * 0.7);
      case 12:
        return Offset(cx + r, cy);
      case 13:
        return Offset(cx + r * 0.7, cy + r * 0.7);
      case 14:
        return Offset(cx, cy + r);
      case 15:
        return Offset(cx - r * 0.7, cy + r * 0.7);
      case 16:
        return Offset(cx - r, cy);
      case 17:
        return Offset(cx - r * 0.5, cy - r * 0.5);
      case 18:
        return Offset(cx, cy - r * 0.5);
      case 19:
        return Offset(cx + r * 0.5, cy - r * 0.5);
      case 20:
        return Offset(cx + r * 0.5, cy);
      case 21:
        return Offset(cx + r * 0.5, cy + r * 0.5);
      case 22:
        return Offset(cx, cy + r * 0.5);
      case 23:
        return Offset(cx - r * 0.5, cy + r * 0.5);
      case 24:
        return Offset(cx - r * 0.5, cy);
      case 25:
        return Offset(cx - r * 0.5, cy - r * 0.5);
      case 26:
        return Offset(cx, cy);
      case 27:
        return Offset(cx + r * 0.35, cy);
      case 28:
        return Offset(cx + r * 0.5, cy - r * 0.35);
      default:
        return Offset(cx, cy);
    }
  }

  double get nodeRadius => 14.0;
}
