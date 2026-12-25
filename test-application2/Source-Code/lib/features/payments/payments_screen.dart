import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';

/// Honest non-payment screen shown because no payment provider is configured.
/// Never collects card numbers, CVVs, or simulates payment success.
class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: const Padding(
        padding: EdgeInsets.all(AppTokens.spaceMd),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge(
                label: 'Payment gateway not configured',
                tone: StatusTone.warning,
                icon: Icons.payments_outlined,
              ),
              SizedBox(height: AppTokens.spaceSm),
              Text(
                'Online payments are disabled in this build because no payment provider account or backend webhook endpoint is configured.',
              ),
              SizedBox(height: AppTokens.spaceSm),
              Text(
                'BreakdownBuddy never collects or stores card numbers, security codes, or bank credentials in the app.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
