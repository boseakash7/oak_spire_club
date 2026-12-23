import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/analytics/app_analytics_controller.dart';
import '../../../core/analytics/meta_app_events.dart';
import '../../../core/firebase/firebase_notification_topics.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/dispose_after_detach.dart';
import '../../../core/utils/validators.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../routes/auth_navigation.dart';

class SignUpController extends GetxController {
  final fullNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final agreeToTerms = true.obs;
  final isLoading = false.obs;

  void toggleAgree(bool? value) => agreeToTerms.value = value ?? false;

  final _repo = Get.find<AuthRepository>();

  Future<void> onRegister() async {
    final fullName = fullNameController.text.trim();
    final email = emailController.text.trim();

    if (fullName.isEmpty) {
      AppSnackbar.error('Please enter your full name.');
      return;
    }
    if (!Validators.isValidEmail(email)) {
      AppSnackbar.error('Please enter a valid email.');
      return;
    }
    if (!Validators.isValidPassword(passwordController.text)) {
      AppSnackbar.error('Password must be at least 8 characters.');
      return;
    }
    if (passwordController.text != confirmPasswordController.text) {
      AppSnackbar.error('Passwords do not match.');
      return;
    }
    if (!agreeToTerms.value) {
      AppSnackbar.error('Please agree to terms & condition.');
      return;
    }

    isLoading.value = true;
    try {
      final user = await _repo.register(
        fullName: fullName,
        email: email,
        password: passwordController.text,
      );
      MetaAppEvents.completedRegistration();
      AppAnalyticsController.track((a) => a.logSignUp());
      await FirebaseNotificationTopics.syncNewRegistrationTopic();
      // Home opens on a welcome card that guides them to a first bottle.
      await AppStorage.setWelcomePending(user.id);
      AuthNavigation.afterAuth(user);
    } on ApiException catch (e) {
      AppSnackbar.error(e.message);
    } catch (e, st) {
      debugPrint('Register error: $e');
      debugPrintStack(stackTrace: st);
      AppSnackbar.error('Something went wrong.');
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    unfocusSafely();
    disposeAfterDetach([
      fullNameController,
      emailController,
      passwordController,
      confirmPasswordController,
    ]);
    super.onClose();
  }
}
