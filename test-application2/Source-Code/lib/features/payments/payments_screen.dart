import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import 'payment_models.dart';

/// Payments & transaction receipts screen.
///
/// Clearly discloses when Razorpay backend/webhook endpoints are not
/// configured, and never collects card numbers, CVVs, or bank credentials.
class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({
    super.key,
    this.authController,
    this.paymentRepository,
    this.gatewayClient = const UnconfiguredPaymentGatewayClient(),
  });

  final AuthController? authController;
  final PaymentRepository? paymentRepository;
  final PaymentGatewayClient gatewayClient;

  @override
  Widget build(BuildContext context) {
    final uid = authController?.session?.userId;
    final repo = paymentRepository;

    return Scaffold(
      appBar: AppBar(title: const Text('Payments & Receipts')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusBadge(
                        label: gatewayClient.isConfigured
                            ? 'Razorpay Test Mode'
                            : 'Payment gateway not configured',
                        tone: gatewayClient.isConfigured
                            ? StatusTone.info
                            : StatusTone.warning,
                        icon: Icons.payments_outlined,
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      Text(
                        gatewayClient.isConfigured
                            ? 'Payments run in Razorpay Test Mode and are confirmed only after backend signature/webhook verification.'
                            : 'Online payments are disabled in this build because no Razorpay backend order/webhook endpoint is configured.',
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      const Text(
                        'BreakdownBuddy never collects or stores card numbers, CVVs, or bank credentials in the app.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceLg),
                Text(
                  'Transaction History',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                if (repo == null || uid == null)
                  const AppCard(
                    child: Text('No transactions recorded.'),
                  )
                else
                  ListenableBuilder(
                    listenable: repo,
                    builder: (context, _) {
                      final txs = repo.listForCustomer(uid);
                      if (txs.isEmpty) {
                        return const EmptyStateView(
                          icon: Icons.receipt_long_outlined,
                          title: 'No payment transactions yet',
                          message:
                              'Verified payment receipts and order references will appear here.',
                        );
                      }
                      return Column(
                        children: txs
                            .map(
                              (t) => Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppTokens.spaceSm,
                                ),
                                child: AppCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '${t.currency} ${t.amount.toStringAsFixed(2)}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          StatusBadge(
                                            label: t.status.name.toUpperCase(),
                                            tone: t.status == PaymentStatus.paid
                                                ? StatusTone.success
                                                : t.status ==
                                                        PaymentStatus.failed
                                                    ? StatusTone.danger
                                                    : StatusTone.warning,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppTokens.spaceXs),
                                      Text(
                                        'Request: ${t.requestId} · Order: ${t.orderId}',
                                      ),
                                      if (t.paymentId != null)
                                        Text('Receipt Ref: ${t.paymentId}'),
                                      if (t.isTestMode)
                                        const Text('Mode: Test Mode'),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
