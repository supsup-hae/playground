import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 커스텀 슬롯 번호(C1–C7) 배지. 로고의 슬롯처럼 왼쪽이 둥글다.
/// [active] 면 실버 상판 바탕, 아니면 어두운 바탕에 흐린 글자.
class SlotBadge extends StatelessWidget {
  const SlotBadge({super.key, required this.slot, this.active = false});

  final int slot;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? AppColors.plate : AppColors.surfaceRaised,
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(12),
          right: Radius.circular(3),
        ),
      ),
      child: Text(
        'C$slot',
        style: AppType.numeric.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: active ? AppColors.plateText : AppColors.textMuted,
        ),
      ),
    );
  }
}
