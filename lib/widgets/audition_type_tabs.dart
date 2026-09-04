import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';

enum AuditionTypeTab { open, closed }

class AuditionTypeTabs extends StatelessWidget {
  final AuditionTypeTab activeTypeTab;
  final ValueChanged<AuditionTypeTab> onChanged;

  const AuditionTypeTabs({
    super.key,
    required this.activeTypeTab,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tabs = <TabItem>[
      TabItem(
        label: 'Open',
        onTap: () => onChanged(AuditionTypeTab.open),
      ),
      TabItem(
        label: 'Closed',
        onTap: () => onChanged(AuditionTypeTab.closed),
      ),
    ];

    return TypeTabs(
      tabs: tabs,
      activeTab: activeTypeTab == AuditionTypeTab.open ? 'Open' : 'Closed',
      onChanged: (value) {
        onChanged(
          value == 'Closed' ? AuditionTypeTab.closed : AuditionTypeTab.open,
        );
      },
    );
  }
}

class TypeTabs extends StatelessWidget {
  final List<TabItem> tabs;
  final String activeTab;
  final ValueChanged<String> onChanged;

  const TypeTabs({
    super.key,
    required this.tabs,
    required this.activeTab,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1F2124),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: tabs.map((tab) => option(tab, screenWidth)).toList(),
      ),
    );
  }

  Widget option(TabItem tab, double screenWidth) {
    final bool active = activeTab == tab.label;
    final isTablet = screenWidth > 600;
    const radius = BorderRadius.all(Radius.circular(999));

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
        child: GestureDetector(
          onTap: () {
            onChanged(tab.label);
            tab.onTap?.call();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              gradient: active ? AppColors.rainbowGradient : null,
              color: active ? null : const Color(0xFF2A2A2A),
              borderRadius: radius,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(vertical: isTablet ? 14 : 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? const Color(0xFF131313)
                    : const Color(0xFF2A2A2A),
                borderRadius: radius,
              ),
              child: Text(
                tab.label,
                style: TextStyle(
                  color: active ? Colors.white : const Color(0xFF9E9E9E),
                  fontSize: isTablet ? screenWidth * 0.015 : screenWidth * 0.03,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TabItem {
  final String label;
  final VoidCallback? onTap;

  TabItem({
    required this.label,
    this.onTap,
  });
}
