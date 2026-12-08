import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// 나무 질감을 연상시키는 카드 위젯
/// 로비·대기방 카드, 버튼 영역 등에 사용
class WoodCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const WoodCard({super.key, required this.child, this.padding, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.woodLight,
      borderRadius: BorderRadius.circular(12),
      elevation: 4,
      shadowColor: AppTheme.woodDark,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.woodDark.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
