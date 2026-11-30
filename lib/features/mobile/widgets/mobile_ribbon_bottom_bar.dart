import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'mobile_action_sheet.dart';

/// Touch-friendly bottom toolbar replacing the wide desktop ribbon on mobile devices.
class MobileRibbonBottomBar extends StatelessWidget {
  const MobileRibbonBottomBar({
    super.key,
    required this.activeTab,
    required this.onTabSelected,
  });

  final MobileTab? activeTab;
  final ValueChanged<MobileTab?> onTabSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: const BoxDecoration(
        color: AppColors.canvasWhite,
        border: Border(
          top: BorderSide(color: AppColors.neutralBorder, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4,
            offset: Offset(0, -1),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildTabItem(
              tab: MobileTab.home,
              label: 'Home',
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
            ),
            _buildTabItem(
              tab: MobileTab.insert,
              label: 'Insert',
              icon: Icons.add_box_outlined,
              activeIcon: Icons.add_box_rounded,
            ),
            _buildTabItem(
              tab: MobileTab.formulas,
              label: 'Formulas',
              icon: Icons.functions_outlined,
              activeIcon: Icons.functions_rounded,
            ),
            _buildTabItem(
              tab: MobileTab.data,
              label: 'Data',
              icon: Icons.filter_alt_outlined,
              activeIcon: Icons.filter_alt_rounded,
            ),
            _buildTabItem(
              tab: MobileTab.review,
              label: 'Review',
              icon: Icons.rate_review_outlined,
              activeIcon: Icons.rate_review_rounded,
            ),
            _buildTabItem(
              tab: MobileTab.view,
              label: 'View',
              icon: Icons.visibility_outlined,
              activeIcon: Icons.visibility_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required MobileTab tab,
    required String label,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final isSelected = activeTab == tab;

    return Expanded(
      child: InkWell(
        onTap: () {
          if (isSelected) {
            onTabSelected(null); // toggle close
          } else {
            onTabSelected(tab);
          }
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              size: 20,
              color: isSelected
                  ? AppColors.primaryContainer
                  : AppColors.textSecondary,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? AppColors.primaryContainer
                    : AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
