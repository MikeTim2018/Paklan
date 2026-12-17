import 'package:flutter/material.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/admin/source/admin_service.dart';
import 'package:paklan/presentation/admin/pages/admin_posts.dart';
import 'package:paklan/presentation/admin/pages/admin_release_detail.dart';
import 'package:paklan/presentation/admin/pages/admin_users.dart';
import 'package:paklan/presentation/help/widgets/help_cases_list.dart';

class AdminHome extends StatefulWidget {
  final String role;
  const AdminHome({super.key, required this.role});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BasicAppbar(
        height: 80,
        title: Text(const ['Pendientes de liberar', 'Usuarios', 'Publicaciones', 'Casos de ayuda'][_index]),
      ),
      body: IndexedStack(
        index: _index,
        children: [
          const _PendingReleases(),
          AdminUsers(isOwner: widget.role == 'owner'),
          const AdminPosts(),
          const HelpCasesList(staff: true),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Pendientes'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Usuarios'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), label: 'Publicaciones'),
          NavigationDestination(icon: Icon(Icons.support_agent_outlined), label: 'Ayuda'),
        ],
      ),
    );
  }
}

class _PendingReleases extends StatefulWidget {
  const _PendingReleases();

  @override
  State<_PendingReleases> createState() => _PendingReleasesState();
}

class _PendingReleasesState extends State<_PendingReleases> {
  final AdminService _service = AdminService();
  late Future<List<PendingRelease>> _future = _service.pendingReleases();

  void _reload() {
    setState(() {
      _future = _service.pendingReleases();
    });
  }

  Future<void> _open(PendingRelease item) async {
    AppNavigator.push(context, AdminReleaseDetail(item: item, onReleased: _reload));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PendingRelease>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('${snapshot.error}', textAlign: TextAlign.center),
                ),
                ElevatedButton(
                  onPressed: _reload,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryButton),
                  child: const Text('Reintentar', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          );
        }
        final items = snapshot.data ?? [];
        return RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _future;
          },
          child: items.isEmpty
              ? ListView(children: const [
                  SizedBox(height: 200),
                  Center(child: Text('No hay tratos pendientes de liberar')),
                ])
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return ListTile(
                      leading: Icon(
                        item.isReleased
                            ? Icons.hourglass_top
                            : item.isTrade ? Icons.swap_horiz : Icons.inventory_2_outlined,
                        color: item.isReleased ? Colors.orange : Colors.black87,
                      ),
                      title: Text(item.isTrade ? 'Trueque: ${item.name}' : item.name),
                      subtitle: Text(
                        '${item.sellerName} → ${item.buyerName}\n'
                        '${_statusLabel(item)}',
                      ),
                      isThreeLine: true,
                      trailing: item.isTrade && (double.tryParse(item.amount) ?? 0) <= 0 ? null : Text('\$${item.amount} mxn'),
                      onTap: () => _open(item),
                    );
                  },
                ),
        );
      },
    );
  }

  String _statusLabel(PendingRelease item) {
    final shipments = item.shipments;
    final shipmentText = shipments.isEmpty
        ? ''
        : shipments.length == 1
            ? shipments.values.first.stageLabel
            : shipments.entries.map((e) => '${e.key == 'traderA' ? 'A' : 'B'}: ${e.value.stageLabel}').join(' · ');
    if (item.status == 'Completado') return 'Liberado · $shipmentText';
    if (item.status == 'En entrega') return 'Pago liberado · $shipmentText';
    if (item.isReleased) return 'Liberado, ${_payoutLabel(item.payoutStatus)}${shipmentText.isEmpty ? '' : ' · $shipmentText'}';
    return shipmentText.isEmpty ? 'Esperando verificación' : shipmentText;
  }

  String _payoutLabel(String? payoutStatus) {
    switch (payoutStatus) {
      case 'awaiting_seller_onboarding':
        return 'esperando la cuenta de cobro del vendedor';
      case 'transfer_failed':
        return 'falló la transferencia';
      default:
        return 'transfiriendo';
    }
  }
}
