import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/addresses/address_service.dart';
import 'package:paklan/presentation/addresses/pages/address_form_page.dart';
import 'package:paklan/presentation/addresses/widgets/address_card.dart';

class AddressesPage extends StatefulWidget {
  const AddressesPage({super.key});

  @override
  State<AddressesPage> createState() => _AddressesPageState();
}

class _AddressesPageState extends State<AddressesPage> {
  final AddressService _service = AddressService();
  late final Stream<List<UserAddress>> _stream = _service.watch();

  Future<void> _openForm([UserAddress? address]) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => AddressFormPage(address: address)));

  Future<void> _delete(UserAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar dirección'),
        content: Text('¿Deseas eliminar "${address.title}"? Los tratos en curso conservan la dirección con la que pagaron.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirmed == true) await _service.delete(address.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(height: 80, title: Text('Mis direcciones')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryButton,
        onPressed: _openForm,
        icon: const Icon(Icons.add_location_alt_outlined, color: Colors.white),
        label: const Text('Agregar', style: TextStyle(color: Colors.white)),
      ),
      body: StreamBuilder<List<UserAddress>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Ha ocurrido un error, por favor intenta más tarde'));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final addresses = snapshot.data!;
          if (addresses.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aún no tienes direcciones. Agrega una para poder comprar y recibir tus productos por envío.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              for (final address in addresses)
                AddressCard(
                  address: address,
                  onTap: () => _openForm(address),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') _openForm(address);
                      if (value == 'default') _service.setDefault(address.id);
                      if (value == 'delete') _delete(address);
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Editar')),
                      if (!address.isDefault) const PopupMenuItem(value: 'default', child: Text('Hacer principal')),
                      const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
