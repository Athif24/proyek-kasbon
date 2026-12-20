import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Navigasi bawah melayang berbentuk pil, bukan BottomAppBar + FAB.
class PillNavBar extends StatelessWidget {
  const PillNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.onAdd,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppDimens.navHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.navHorizontalPadding,
      ),
      decoration: BoxDecoration(
        color: AppColors.arang,
        borderRadius: BorderRadius.circular(AppDimens.navRadius),
      ),
      child: Row(
        children: [
          _tab(index: 0, label: 'Beranda', icon: Icons.home_outlined),
          _tab(index: 1, label: 'Daftar', icon: Icons.list_alt_outlined),
          const SizedBox(width: AppDimens.mediumGap),
          SizedBox(
            width: AppDimens.navPlusSize,
            child: Center(
              child: _AddButton(onTap: onAdd),
            ),
          ),
          const SizedBox(width: AppDimens.mediumGap),
          _tab(index: 2, label: 'Statistik', icon: Icons.bar_chart_outlined),
          _tab(index: 3, label: 'Profil', icon: Icons.person_outline),
        ],
      ),
    );
  }

  Widget _tab({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final aktif = currentIndex == index;
    final item = _NavItem(
      key: Key('shell-tab-${label.toLowerCase().replaceAll(' ', '-')}'),
      label: label,
      icon: icon,
      selected: aktif,
      onTap: () => onTap(index),
    );
    return Flexible(
      flex: aktif ? 5 : 2,
      child: Center(child: item),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isi = selected
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: AppDimens.navIconSize, color: AppColors.arang),
              const SizedBox(width: AppDimens.tinyGap),
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.navActive,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          )
        : Icon(
            icon,
            size: AppDimens.navIconSize,
            color: AppColors.teksAtasGelapSekunder,
          );

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: SizedBox(
          height: AppDimens.touchTarget,
          width: selected ? null : AppDimens.touchTarget,
          child: Material(
            color: selected ? AppColors.emas : Colors.transparent,
            borderRadius: BorderRadius.circular(
              selected ? AppDimens.navCapsuleRadius : 0,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(
                selected ? AppDimens.navCapsuleRadius : 0,
              ),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: selected ? AppDimens.navCapsuleHorizontal : 0,
                ),
                child: selected
                    ? isi
                    : Center(child: isi),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Tambah catatan',
      child: ExcludeSemantics(
        child: Material(
          color: AppColors.putih,
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            key: const Key('shell-fab-tambah'),
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: AppDimens.navPlusSize,
              height: AppDimens.navPlusSize,
              decoration: const BoxDecoration(
                color: AppColors.putih,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.add,
                size: AppDimens.navPlusIconSize,
                color: AppColors.arang,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
