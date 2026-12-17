import 'package:flutter/material.dart';
import 'package:paklan/data/addresses/address_service.dart';
import 'package:paklan/presentation/addresses/pages/address_form_page.dart';
import 'package:paklan/presentation/addresses/widgets/address_card.dart';

/// Opens the address form when the user has no saved address yet.
/// Returns true when the user has (or just added) at least one address.
Future<bool> ensureHasAddress(BuildContext context) async {
  final service = AddressService();
  try {
    if (await service.hasAny()) return true;
  } catch (_) {
    return true; // The server validates the address at payment time.
  }
  if (!context.mounted) return false;
  final add = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Agrega una dirección'),
      content: const Text(
        'Los tratos con envío llegan a tu domicilio desde el Centro de verificación Paklan. '
        'Necesitas una dirección para continuar.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Ahora no')),
        TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Agregar dirección')),
      ],
    ),
  );
  if (add != true || !context.mounted) return false;
  final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AddressFormPage()));
  return saved == true;
}

/// Address cards to choose where a purchase will be delivered.
class AddressPicker extends StatefulWidget {
  final ValueChanged<UserAddress?> onChanged;
  const AddressPicker({super.key, required this.onChanged});

  @override
  State<AddressPicker> createState() => _AddressPickerState();
}

class _AddressPickerState extends State<AddressPicker> {
  late final Stream<List<UserAddress>> _stream = AddressService().watch();
  String? _selectedId;

  void _select(UserAddress? address) {
    _selectedId = address?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged(address);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserAddress>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final addresses = snapshot.data!;
        UserAddress? selected = addresses.where((a) => a.id == _selectedId).firstOrNull;
        if (selected == null && addresses.isNotEmpty) {
          selected = addresses.where((a) => a.isDefault).firstOrNull ?? addresses.first;
          _select(selected);
        } else if (addresses.isEmpty && _selectedId != null) {
          _select(null);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Dirección de entrega', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            if (addresses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Aún no tienes direcciones guardadas. Agrega una para poder pagar.'),
              ),
            for (final address in addresses)
              AddressCard(
                address: address,
                selected: address.id == selected?.id,
                onTap: () => setState(() => _select(address)),
              ),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddressFormPage()),
              ),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Agregar dirección'),
            ),
          ],
        );
      },
    );
  }
}
