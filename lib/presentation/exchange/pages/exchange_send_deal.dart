import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/presentation/addresses/widgets/address_picker.dart';
import 'package:paklan/common/bloc/button/button_state.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/common/widgets/button/basic_reactive_button.dart';
import 'package:paklan/data/transactions/models/new_trade_transaction.dart';
import 'package:paklan/domain/auth/entity/user.dart';
import 'package:paklan/domain/exchange/entity/exchange.dart';
import 'package:paklan/domain/transactions/usecases/create_trade_transaction.dart';
import 'package:paklan/presentation/transactions/pages/transaction_success_wo_confirmation.dart';

class ExchangeSendDeal extends StatefulWidget {
  final UserEntity userEntity;
  final UserEntity currentUser;
  final ExchangeEntity exchangeEntity;

  const ExchangeSendDeal({
    super.key,
    required this.userEntity,
    required this.currentUser,
    required this.exchangeEntity,
  });

  @override
  State<ExchangeSendDeal> createState() => _ExchangeSendDealState();
}

class _ExchangeSendDealState extends State<ExchangeSendDeal> {
  static const String _otherLabel = 'Otro';
  static const String _moneyLabel = 'Dinero';

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _otherCon = TextEditingController();
  final TextEditingController _moneyCon = TextEditingController();
  final Set<String> _selected = {};

  @override
  void dispose() {
    _otherCon.dispose();
    _moneyCon.dispose();
    super.dispose();
  }

  void _toggle(String option, bool value) {
    setState(() {
      value ? _selected.add(option) : _selected.remove(option);
    });
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white70)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.black87,
        showCloseIcon: true,
        closeIconColor: Colors.white70,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.exchangeEntity.exchangeProducts ?? [];
    return BlocProvider(
      create: (context) => ButtonStateCubit(),
      child: BlocListener<ButtonStateCubit, ButtonState>(
        listener: (context, state) {
          if (state is ButtonFailureState) {
            _snack(context, state.errorMessage);
          }
          if (state is ButtonSuccessState) {
            AppNavigator.pushAndRemove(context, TransactionSuccessWoConfirmation());
          }
        },
        child: Scaffold(
          appBar: BasicAppbar(height: 60),
          body: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title(widget.exchangeEntity.name ?? ''),
                  _title('¿Qué ofreces a cambio?'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 13.0),
                    child: Text(
                      'Selecciona una o varias opciones de lo que busca el publicador.',
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                  ),
                  ...products.map((p) => CheckboxListTile(
                        value: _selected.contains(p),
                        title: Text(p),
                        onChanged: (v) => _toggle(p, v ?? false),
                      )),
                  CheckboxListTile(
                    value: _selected.contains(_otherLabel),
                    title: const Text(_otherLabel),
                    onChanged: (v) => _toggle(_otherLabel, v ?? false),
                  ),
                  if (_selected.contains(_otherLabel))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: TextFormField(
                        controller: _otherCon,
                        decoration: const InputDecoration(hintText: 'Describe tu opción'),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty) ? 'Ingresa tu opción' : null,
                      ),
                    ),
                  CheckboxListTile(
                    value: _selected.contains(_moneyLabel),
                    title: const Text(_moneyLabel),
                    onChanged: (v) => _toggle(_moneyLabel, v ?? false),
                  ),
                  if (_selected.contains(_moneyLabel))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: TextFormField(
                        controller: _moneyCon,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(hintText: '1000.00'),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return 'Ingresa una cantidad';
                          if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(v)) return 'Ingresa solo números';
                          if (double.parse(v) <= 0) return 'La cantidad debe ser mayor a 0';
                          return null;
                        },
                      ),
                    ),
                  const SizedBox(height: 20),
                  _sendDeal(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(String text) {
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: Text(text, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
    );
  }

  Widget _sendDeal() {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        child: Builder(
          builder: (context) {
            return BasicReactiveButton(
              onPressed: () async {
                if (_selected.isEmpty) {
                  _snack(context, 'Selecciona al menos una opción para ofrecer');
                  return;
                }
                if (!_formKey.currentState!.validate()) return;
                if (!await ensureHasAddress(context) || !context.mounted) return;
                final receiving = <String>[
                  ..._selected.where((e) => e != _otherLabel && e != _moneyLabel),
                  if (_selected.contains(_otherLabel)) _otherCon.text.trim(),
                ];
                final trade = NewTradeTransactionModel(
                  name: widget.exchangeEntity.name ?? '',
                  status: 'Enviado',
                  details: 'En caso de no ser aceptado el trueque dentro de 24hrs se cancelará',
                  traderAId: widget.exchangeEntity.sellerId ?? widget.userEntity.userId,
                  traderADisplayName:
                      widget.exchangeEntity.sellerDisplayName ?? widget.userEntity.displayName,
                  traderBId: widget.currentUser.userId,
                  traderBDisplayName: widget.currentUser.displayName,
                  traderAConfirmation: false,
                  traderBConfirmation: true,
                  itemsWanted: widget.exchangeEntity.exchangeProducts ?? [],
                  itemsReceiving: receiving,
                  productOffered: widget.exchangeEntity.name ?? '',
                  money: _selected.contains(_moneyLabel)
                      ? double.parse(_moneyCon.text.trim())
                      : null,
                  imageUrls: widget.exchangeEntity.imageUrls ?? [],
                  exchangeId: widget.exchangeEntity.transactionId,
                );
                context.read<ButtonStateCubit>().execute(
                      usecase: CreateTradeTransactionUseCase(),
                      params: trade,
                    );
              },
              title: 'Enviar Trueque',
            );
          },
        ),
      ),
    );
  }
}
