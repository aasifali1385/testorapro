import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';

abstract final class AppSnackbar {
  static void error(String message, {String? title}) {
    _show(title ?? 'snack.error'.tr, message, AppColors.error);
  }

  static void success(String message, {String? title}) {
    _show(title ?? 'snack.success'.tr, message, AppColors.primary);
  }

  static void info(String message, {String? title}) {
    _show(title ?? 'snack.info'.tr, message, AppColors.textPrimary);
  }

  static void _show(String title, String message, Color color) {
    if (Get.isSnackbarOpen) Get.closeCurrentSnackbar();
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: color,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
    );
  }
}
