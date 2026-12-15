import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/presentation/payments/pages/payments_dashboard.dart';
import 'package:paklan/presentation/payments/pages/stripe_accounts_tab.dart';

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const BasicAppbar(height: 80, title: Text('Pagos')),
        body: Column(
          children: [
            const TabBar(
              labelColor: Colors.black87,
              tabs: [
                Tab(text: 'Balance'),
                Tab(text: 'Cuentas'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  const PaymentsDashboard(),
                  StripeAccountsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
