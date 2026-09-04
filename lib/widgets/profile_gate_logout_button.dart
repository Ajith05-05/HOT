import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/services/user_services.dart';

/// Logout icon for profile completion gate (not opened from profile screen).
class ProfileGateLogoutButton extends StatelessWidget {
  final double size;

  const ProfileGateLogoutButton({super.key, required this.size});

  static Future<void> confirmAndLogout(BuildContext context) async {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.sectionSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Logout',
            style: TextStyle(
              color: Colors.white,
              fontSize: screenWidth * 0.05,
            ),
          ),
          content: Text(
            'Are you sure you want to logout?',
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: screenWidth * 0.04,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child:
                  const Text('Cancel', style: TextStyle(color: Colors.white)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.notice,
              ),
              child:
                  const Text('Logout', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      await UserServices.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => confirmAndLogout(context),
      child: Container(
        padding: EdgeInsets.all(size * 0.3),
        decoration: const BoxDecoration(
          color: Color(0xFF484848),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.logout,
          color: Colors.white,
          size: size,
        ),
      ),
    );
  }
}
