import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/providers/gettalents_provider.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/widgets/selectable_chip.dart';

/// Shortest screen side — stable for typography in portrait and landscape.
double concertLayoutBaseSize(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return math.min(size.width, size.height);
}

bool concertIsLandscape(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height;
}

/// Centers form content and caps width in landscape so [Expanded] rows do not stretch edge-to-edge.
class ConcertResponsiveLayout extends StatelessWidget {
  final Widget child;
  final double maxContentWidth;

  const ConcertResponsiveLayout({
    super.key,
    required this.child,
    this.maxContentWidth = 560,
  });

  @override
  Widget build(BuildContext context) {
    if (!concertIsLandscape(context)) {
      return child;
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidth),
        child: child,
      ),
    );
  }
}

/// Two fields side-by-side in portrait; stacked in landscape to avoid [Expanded] alignment issues.
class ConcertFormSplitRow extends StatelessWidget {
  final Widget first;
  final Widget second;
  final double spacing;

  const ConcertFormSplitRow({
    super.key,
    required this.first,
    required this.second,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    if (concertIsLandscape(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          SizedBox(height: spacing),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        SizedBox(width: spacing),
        Expanded(child: second),
      ],
    );
  }
}

/// Back / continue actions — fixed widths in landscape instead of [Expanded] flex.
class ConcertStepActionBar extends StatelessWidget {
  final Widget backButton;
  final Widget continueButton;

  const ConcertStepActionBar({
    super.key,
    required this.backButton,
    required this.continueButton,
  });

  @override
  Widget build(BuildContext context) {
    if (concertIsLandscape(context)) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(width: 148, height: AppBottomActionSize.height, child: backButton),
          const SizedBox(width: 12),
          SizedBox(width: 260, height: AppBottomActionSize.height, child: continueButton),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: SizedBox(height: AppBottomActionSize.height, child: backButton)),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: SizedBox(height: AppBottomActionSize.height, child: continueButton),
        ),
      ],
    );
  }
}

class ConcertHeaderText extends StatelessWidget {
  final String text;

  const ConcertHeaderText({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final base = concertLayoutBaseSize(context);
    return Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: base * 0.045,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class ConcertStepProgressBar extends StatelessWidget {
  final int totalSteps;
  final int currentStep;

  const ConcertStepProgressBar({
    super.key,
    required this.totalSteps,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    final safeCurrent = currentStep.clamp(0, totalSteps - 1);
    return Row(
      children: List.generate(totalSteps, (index) {
        final isCompleted = index < safeCurrent;
        final isCurrent = index == safeCurrent;
        return Expanded(
          child: Container(
            height: 3,
            margin: EdgeInsets.only(right: index == totalSteps - 1 ? 0 : 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: isCurrent || isCompleted
                  ? AppColors.notice
                  : const Color(0xFF3F4248),
            ),
          ),
        );
      }),
    );
  }
}

class ConcertSectionGap extends StatelessWidget {
  const ConcertSectionGap({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: 10);
}

class ConcertFormLabel extends StatelessWidget {
  final String text;
  final String? subtitle;

  const ConcertFormLabel({super.key, required this.text, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final base = concertLayoutBaseSize(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: TextStyle(
              color: Colors.white70,
              fontSize: base * 0.038,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class ConcertReadOnlyField extends StatelessWidget {
  final String label;
  final String value;

  const ConcertReadOnlyField({
    super.key,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConcertFormLabel(text: label),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF25272B),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF3F4248)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(color: Colors.white54),
                ),
              ),
              const Icon(Icons.lock_outline, size: 16, color: Colors.white38),
            ],
          ),
        ),
      ],
    );
  }
}

class ConcertTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final int maxLines;
  final int? maxLength;
  final TextInputType keyboardType;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final Widget? suffixIcon;
  final String? errorText;

  const ConcertTextField({
    super.key,
    required this.controller,
    required this.hintText,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType = TextInputType.text,
    this.readOnly = false,
    this.onChanged,
    this.onTap,
    this.suffixIcon,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          readOnly: readOnly,
          keyboardType: keyboardType,
          onChanged: onChanged,
          onTap: onTap,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            counterText: '',
            suffixIcon: suffixIcon,
            hintText: hintText,
            hintStyle: const TextStyle(color: Colors.grey),
            filled: true,
            fillColor: readOnly ? const Color(0xFF25272B) : const Color(0xFF2F3135),
            counterStyle: const TextStyle(color: Colors.white38, fontSize: 11),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class ConcertDropdownTile extends StatelessWidget {
  final String value;
  final String hintText;
  final VoidCallback? onTap;
  final bool showTrailingIcon;
  final String? errorText;

  const ConcertDropdownTile({
    super.key,
    required this.value,
    required this.hintText,
    required this.onTap,
    this.showTrailingIcon = true,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value.trim().isNotEmpty;
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF2F3135),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasError ? Colors.redAccent : const Color(0xFF3F4248),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hasValue ? value : hintText,
                    style: TextStyle(
                      color: hasValue ? Colors.white : Colors.white54,
                    ),
                  ),
                ),
                if (showTrailingIcon)
                  const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
              ],
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class ConcertSwitchRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const ConcertSwitchRow({
    super.key,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2F3135),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF3F4248)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white)),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.notice,
            activeTrackColor: AppColors.notice.withValues(alpha: 0.45),
          ),
        ],
      ),
    );
  }
}

class ConcertChipSelector extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  const ConcertChipSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isSelected = option == selected;
        return FilterChip(
          label: Text(option),
          selected: isSelected,
          onSelected: (_) => onSelected(option),
          selectedColor: AppColors.notice.withValues(alpha: 0.25),
          checkmarkColor: AppColors.notice,
          showCheckmark: false,
          labelStyle: TextStyle(
            color: isSelected ? AppColors.notice : Colors.white70,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
          backgroundColor: const Color(0xFF2F3135),
          side: BorderSide(
            color: isSelected ? AppColors.notice : const Color(0xFF3F4248),
          ),
        );
      }).toList(),
    );
  }
}

class ConcertMultiChipSelector extends StatelessWidget {
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const ConcertMultiChipSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isSelected = selected.contains(option);
        return FilterChip(
          label: Text(option),
          selected: isSelected,
          showCheckmark: false,
          onSelected: (_) {
            final next = Set<String>.from(selected);
            if (isSelected) {
              next.remove(option);
            } else {
              next.add(option);
            }
            onChanged(next);
          },
          selectedColor: AppColors.notice.withValues(alpha: 0.25),
          checkmarkColor: AppColors.notice,
          labelStyle: TextStyle(
            color: isSelected ? AppColors.notice : Colors.white70,
          ),
          backgroundColor: const Color(0xFF2F3135),
          side: BorderSide(
            color: isSelected ? AppColors.notice : const Color(0xFF3F4248),
          ),
        );
      }).toList(),
    );
  }
}

/// Filters by name: [startsWith] matches first, then [contains] (audition finalize / review).
List<TalentModel> filterConcertTalentsByName(
  List<TalentModel> talents,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return List<TalentModel>.from(talents);

  final startsWith = <TalentModel>[];
  final contains = <TalentModel>[];
  for (final talent in talents) {
    final name = talent.name.trim().toLowerCase();
    if (name.startsWith(q)) {
      startsWith.add(talent);
    } else if (name.contains(q)) {
      contains.add(talent);
    }
  }
  int byName(TalentModel a, TalentModel b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());
  startsWith.sort(byName);
  contains.sort(byName);
  return [...startsWith, ...contains];
}

/// Search + category chips — same pattern as audition [TalentSelectScreen].
class ConcertTalentBrowseHeader extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;

  const ConcertTalentBrowseHeader({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    final safeCategory = categories.contains(selectedCategory)
        ? selectedCategory
        : 'All';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Search talents...',
            hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
            prefixIcon: const Icon(Icons.search, color: Colors.white38),
            filled: true,
            fillColor: const Color(0xff1A1A1A),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Category',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((category) {
              final isSelected = safeCategory == category;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: SelectableChip(
                  label: category,
                  isSelected: isSelected,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  onTap: () => onCategorySelected(category),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Talent row — same layout as create audition role talent list; checkmark on avatar when selected.
class ConcertTalentSelectionTile extends StatelessWidget {
  final TalentModel talent;
  final bool isSelected;
  final VoidCallback onToggle;
  final VoidCallback onOpenProfile;
  final Widget? activitySection;

  const ConcertTalentSelectionTile({
    super.key,
    required this.talent,
    required this.isSelected,
    required this.onToggle,
    required this.onOpenProfile,
    this.activitySection,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final avatarRadius = screenWidth * 0.07;

    return GestureDetector(
      onTap: onToggle,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.notice.withValues(alpha: 0.15)
              : const Color(0xff1A1A1A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            width: 0.5,
            color: isSelected ? AppColors.notice : const Color(0xff1A1A1A),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    InkWell(
                      onTap: onOpenProfile,
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: avatarRadius,
                        backgroundColor: Colors.grey[700],
                        backgroundImage: talent.image.isNotEmpty
                            ? NetworkImage(talent.image)
                            : null,
                        child: talent.image.isEmpty
                            ? const Icon(Icons.person, color: Colors.white)
                            : null,
                      ),
                    ),
                    if (isSelected)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: AppColors.notice,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: onOpenProfile,
                        child: Text(
                          talent.name.isEmpty
                              ? 'Talent ${talent.id}'
                              : talent.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        'Exp - ${talent.age} yrs',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      if (talent.categoryNames.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: talent.categoryNames
                                  .map(
                                    (s) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2F3135),
                                        borderRadius: BorderRadius.circular(26),
                                        border: Border.all(
                                          color: const Color(0xFF2F3135),
                                        ),
                                      ),
                                      child: Text(
                                        s,
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (activitySection != null) ...[
              const SizedBox(height: 12),
              activitySection!,
            ],
          ],
        ),
      ),
    );
  }
}
