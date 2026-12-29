import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:house_of_talent/models/event_category_model.dart';
import 'package:house_of_talent/screens/events/events_providers.dart';
import 'package:house_of_talent/screens/home/home_providers.dart';
import 'package:shimmer/shimmer.dart';

import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';
import 'package:house_of_talent/utils/app_size.dart';
class FilterBottomSheet extends ConsumerStatefulWidget {
  const FilterBottomSheet({super.key});

  @override
  ConsumerState<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends ConsumerState<FilterBottomSheet> {
  static const int _shimmerChipCount = 8;

  late Set<String> _selectedEvents;
  late Set<String> _selectedCategories;

  @override
  void initState() {
    super.initState();
    // Restore currently applied filters so chips stay highlighted on reopen.
    final applied = ref.read(homeExploreFilterProvider);
    _selectedEvents = Set<String>.from(applied.eventTypeNames);
    _selectedCategories = Set<String>.from(applied.talentCategoryNames);
  }

  /// Placeholder widths so shimmer chips look like uneven category pills.
  static const List<double> _shimmerChipWidthFactors = [
    0.22,
    0.28,
    0.2,
    0.26,
    0.24,
    0.3,
    0.21,
    0.25,
  ];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
    final cateState = ref.watch(eventCategoriesStateProvider);
    final List<EventCategory> listOfCategories =
        List<EventCategory>.from(cateState.categories)
          ..sort((a, b) => a.name.compareTo(b.name));
    final listOfCategoryNames = listOfCategories.map((e) => e.name).toList();
    final bool showEventShimmer = cateState.isLoading;

    final talentsState = ref.watch(homeTalentsProvider);
    final List<String> popularCategoryNames = talentsState.categories
        .map((c) {
          if (c is Map) {
            return (c['name'] ?? '').toString().trim();
          }
          return '';
        })
        .where((n) => n.isNotEmpty)
        .toList();
    final bool showTalentCategoryShimmer = talentsState.isLoading;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF3A3A3A),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30.r),
          topRight: Radius.circular(30.r),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 72.w),
                const Spacer(),
                Text(
                  'Filter',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  textScaler: const TextScaler.linear(1.0),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    ref
                        .read(eventCategoriesStateProvider.notifier)
                        .fetchEventCategories();
                    ref
                        .read(homeTalentsProvider.notifier)
                        .fetchTalentsAndCategories();
                  },
                  child: Container(
                    padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: Colors.grey[600],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.refresh,
                      color: Colors.white,
                      size: 18.r,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: Colors.grey[600],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 18.r,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(
            color: Colors.grey[700],
            height: 1,
            thickness: 1,
          ),

          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Events Section
                  Text(
                    'Events',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                  SizedBox(height: 10.h),
                  if (showEventShimmer)
                    Shimmer.fromColors(
                      baseColor: const Color(0xFF1A1A1A),
                      highlightColor: Colors.grey[800]!,
                      child: Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: List.generate(_shimmerChipCount, (index) {
                          final w = screenWidth *
                              _shimmerChipWidthFactors[
                                  index % _shimmerChipWidthFactors.length];
                          return Container(
                            width: w.clamp(56.w, screenWidth * 0.42),
                            height: 32.h,
                            decoration: BoxDecoration(
                              color: Colors.grey[900],
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                          );
                        }),
                      ),
                    )
                  else if (listOfCategoryNames.isEmpty)
                    Text(
                      cateState.hasError
                          ? 'Could not load event types.'
                          : 'No event types available.',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 13.sp,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    )
                  else
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: listOfCategoryNames.map((event) {
                        final isSelected = _selectedEvents.contains(event);
                        return SelectableChip(
                          label: event,
                          isSelected: isSelected,
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 6.h,
                          ),
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedEvents.remove(event);
                              } else {
                                _selectedEvents.add(event);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),

                  SizedBox(height: 20.h),

                  Text(
                    'Categories',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                  SizedBox(height: 10.h),
                  if (showTalentCategoryShimmer)
                    Shimmer.fromColors(
                      baseColor: const Color(0xFF1A1A1A),
                      highlightColor: Colors.grey[800]!,
                      child: Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: List.generate(_shimmerChipCount, (index) {
                          final w = screenWidth *
                              _shimmerChipWidthFactors[
                                  index % _shimmerChipWidthFactors.length];
                          return Container(
                            width: w.clamp(56.w, screenWidth * 0.42),
                            height: 32.h,
                            decoration: BoxDecoration(
                              color: Colors.grey[900],
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                          );
                        }),
                      ),
                    )
                  else if (popularCategoryNames.isEmpty)
                    Text(
                      talentsState.hasError
                          ? 'Could not load categories.'
                          : 'No categories available.',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 13.sp,
                      ),
                      textScaler: const TextScaler.linear(1.0),
                    )
                  else
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: popularCategoryNames.map((category) {
                        final isSelected =
                            _selectedCategories.contains(category);
                        return SelectableChip(
                          label: category,
                          isSelected: isSelected,
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 6.h,
                          ),
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedCategories.remove(category);
                              } else {
                                _selectedCategories.add(category);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),

          // Bottom buttons
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 12.h),
            decoration: BoxDecoration(
              color: const Color(0xFF3A3A3A),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedEvents = <String>{};
                          _selectedCategories = <String>{};
                        });
                      },
                      child: Container(
                        height: 44.h,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A2A2A),
                          borderRadius: BorderRadius.circular(22.r),
                        ),
                        child: Text(
                          'Clear',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        ref.read(homeExploreFilterProvider.notifier).setFilters(
                              eventTypeNames: _selectedEvents,
                              talentCategoryNames: _selectedCategories,
                            );
                        Navigator.pop(context);
                      },
                      child: Container(
                        height: 44.h,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.
                          rainbowAccent,
                          borderRadius: BorderRadius.circular(22.r),
                        ),
                        child: Text(
                          'Apply',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                          textScaler: const TextScaler.linear(1.0),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
