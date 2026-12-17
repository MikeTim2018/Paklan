import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/addresses/address_service.dart';

class AddressFormPage extends StatefulWidget {
  final UserAddress? address;
  const AddressFormPage({super.key, this.address});

  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c = {
    'label': TextEditingController(text: widget.address?.label),
    'recipientName': TextEditingController(text: widget.address?.recipientName),
    'phone': TextEditingController(text: widget.address?.phone),
    'street': TextEditingController(text: widget.address?.street),
    'extNumber': TextEditingController(text: widget.address?.extNumber),
    'intNumber': TextEditingController(text: widget.address?.intNumber),
    'colonia': TextEditingController(text: widget.address?.colonia),
    'postalCode': TextEditingController(text: widget.address?.postalCode),
    'city': TextEditingController(text: widget.address?.city),
    'state': TextEditingController(text: widget.address?.state),
    'references': TextEditingController(text: widget.address?.references),
  };
  late bool _isDefault = widget.address?.isDefault ?? false;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _c.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _t(String key) => _c[key]!.text.trim();

  String? _required(String? value) => (value ?? '').trim().isEmpty ? 'Campo obligatorio' : null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await AddressService().save(UserAddress(
        id: widget.address?.id ?? '',
        label: _t('label'),
        recipientName: _t('recipientName'),
        phone: _t('phone'),
        street: _t('street'),
        extNumber: _t('extNumber'),
        intNumber: _t('intNumber'),
        colonia: _t('colonia'),
        postalCode: _t('postalCode'),
        city: _t('city'),
        state: _t('state'),
        references: _t('references'),
        isDefault: _isDefault,
      ));
      navigator.pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(const SnackBar(
        content: Text('No se pudo guardar la dirección, intenta de nuevo'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Widget _field(
    String key,
    String label, {
    TextInputType? keyboard,
    int? maxLength,
    int maxLines = 1,
    String? Function(String?)? validator,
    List<TextInputFormatter>? formatters,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _c[key],
        keyboardType: keyboard,
        maxLength: maxLength,
        maxLines: maxLines,
        inputFormatters: formatters,
        validator: validator,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), counterText: ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            height: 40,
          ),
        ),
      ),
      appBar: BasicAppbar(height: 80, title: Text(widget.address == null ? 'Nueva dirección' : 'Editar dirección')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _field('label', 'Nombre de la dirección (Casa, Oficina...)', maxLength: 40),
              _field('recipientName', 'Nombre de quien recibe', maxLength: 100, validator: _required),
              _field(
                'phone',
                'Teléfono de contacto (10 dígitos)',
                keyboard: TextInputType.phone,
                maxLength: 10,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) => (v ?? '').trim().length == 10 ? null : 'Ingresa 10 dígitos',
              ),
              _field('street', 'Calle', maxLength: 120, validator: _required),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _field('extNumber', 'Núm. exterior', maxLength: 20, validator: _required)),
                  const SizedBox(width: 12),
                  Expanded(child: _field('intNumber', 'Núm. interior', maxLength: 20)),
                ],
              ),
              _field('colonia', 'Colonia', maxLength: 100, validator: _required),
              _field(
                'postalCode',
                'Código postal',
                keyboard: TextInputType.number,
                maxLength: 5,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) => (v ?? '').trim().length == 5 ? null : 'Ingresa 5 dígitos',
              ),
              _field('city', 'Ciudad / Municipio', maxLength: 100, validator: _required),
              _field('state', 'Estado', maxLength: 60, validator: _required),
              _field('references', 'Referencias (entre calles, color de la casa...)', maxLength: 200, maxLines: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usar como dirección principal'),
                value: _isDefault,
                onChanged: (v) => setState(() => _isDefault = v),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryButton),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Guardar dirección', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
