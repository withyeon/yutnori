import 'package:flutter/material.dart';
import '../core/theme.dart';

/// 윷가락 한 개 표시 (평평/둥근 면)
class YutStickWidget extends StatelessWidget {
  final bool isFlat;
  final bool isBackDo;

  const YutStickWidget({super.key, required this.isFlat, this.isBackDo = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 48,
      decoration: BoxDecoration(
        color: isFlat ? AppTheme.woodDark : AppTheme.woodLight,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppTheme.accentDeep, width: 1),
      ),
      child: isBackDo && isFlat
          ? const Center(child: Text('빽', style: TextStyle(color: AppTheme.textOnDark, fontSize: 12)))
          : null,
    );
  }
}
