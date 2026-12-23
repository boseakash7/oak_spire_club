import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oakspire_club/app/data/models/subscription_payment_receipt.dart';
import 'package:oakspire_club/app/data/plan_pricing.dart';
import 'package:oakspire_club/app/modules/subscription/subscription_payment_success_view.dart';
import 'package:oakspire_club/app/routes/app_routes.dart';
import 'package:oakspire_club/app/routes/subscription_payment_success_navigation.dart';

void main() {
  SubscriptionPaymentReceipt receipt({
    int trialDays = 0,
    String status = 'paid',
  }) => SubscriptionPaymentReceipt(
    merchantName: 'Oak Spire Club',
    planTitle: 'Yearly',
    amount: 49.99,
    currency: 'USD',
    status: status,
    paidAt: DateTime(2026, 12, 23, 15),
    localOrderId: '2',
    razorpayOrderId: 'yearly',
    razorpayPaymentId: '1',
    trialDays: trialDays,
  );

  group('PlanPricing.clean', () {
    test('drops the noise a store price picks up', () {
      expect(PlanPricing.clean(49.989999999999995), 49.99);
      expect(PlanPricing.clean(4.99), 4.99);
      expect(PlanPricing.clean(25), 25);
    });

    test('keeps three-decimal currencies', () {
      expect(PlanPricing.clean(1.525), 1.525);
    });
  });

  group('SubscriptionPaymentReceipt', () {
    test('a trial charges nothing today and says when it will', () {
      final r = SubscriptionPaymentReceipt.fromArguments(
        receipt(trialDays: 7).toArguments(),
      );
      expect(r.isTrial, isTrue);
      expect(r.displayStatus, 'Free trial');
      expect(r.formattedChargedToday, r'$0');
      expect(r.formattedAmount, r'$49.99');
      expect(r.firstChargeAt, DateTime(2026, 12, 30, 15));
    });

    test('a paid plan is unchanged', () {
      final r = receipt();
      expect(r.isTrial, isFalse);
      expect(r.displayStatus, 'Paid');
      expect(r.formattedChargedToday, r'$49.99');
    });

    test('a failed payment is never a trial', () {
      final r = receipt(trialDays: 7, status: 'failed');
      expect(r.isTrial, isFalse);
      expect(r.displayStatus, 'Failed');
    });
  });

  group('SubscriptionPaymentSuccessView', () {
    Future<void> open(WidgetTester tester, SubscriptionPaymentReceipt r) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      addTearDown(Get.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          home: const SizedBox(),
          getPages: [
            GetPage(
              name: AppRoutes.subscriptionPaymentSuccess,
              page: () => const SubscriptionPaymentSuccessView(),
            ),
          ],
        ),
      );
      SubscriptionPaymentSuccessNavigation.open(
        message: 'Subscription activated.',
        isPostAuth: false,
        receipt: r,
        paymentSucceeded: true,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('shows a trial as not charged yet', (tester) async {
      await open(tester, receipt(trialDays: 7));
      expect(find.text('Free trial'), findsNWidgets(2));
      expect(find.text('Charged today'), findsOneWidget);
      expect(find.text(r'$49.99 on Dec 30, 2026'), findsOneWidget);
      expect(find.text('Paid'), findsNothing);
    });

    testWidgets('shows a paid plan as paid', (tester) async {
      await open(tester, receipt());
      expect(find.text('Payment'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('First charge'), findsNothing);
    });
  });
}
