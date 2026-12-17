import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_stepper/easy_stepper.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:paklan/presentation/help/widgets/help_button.dart';
import 'package:paklan/common/bloc/button/button_state.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/widgets/image_gallery.dart';
import 'package:paklan/core/configs/assets/app_vectors.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/addresses/address_service.dart';
import 'package:paklan/data/transactions/models/trade_transaction.dart';
import 'package:paklan/domain/transactions/entity/trade_transaction.dart';
import 'package:paklan/domain/transactions/usecases/get_trade_transaction.dart';
import 'package:paklan/domain/transactions/usecases/update_trade_transaction.dart';
import 'package:paklan/presentation/addresses/widgets/address_picker.dart';
import 'package:paklan/presentation/fulfillment/shipments_section.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';
import 'package:paklan/service_locator.dart';

class TradeTransactionDetail extends StatefulWidget {
  final TradeTransactionEntity trade;
  const TradeTransactionDetail({super.key, required this.trade});

  @override
  State<TradeTransactionDetail> createState() => _TradeTransactionDetailState();
}

const double _tradeShippingFee = 130;
const double _tradePlatformFee = 170;
const double _tradeMoneyFeeRate = 0.08;

class _TradeTransactionDetailState extends State<TradeTransactionDetail> {
  final StripeService _stripeService = StripeService();
  bool _paying = false;
  UserAddress? _address;

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      sl<GetTradeTransactionUseCase>().call(widget.trade.transactionId);
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  int _step(TradeTransactionEntity t) {
    if (t.status == 'Completado') return 5;
    if (t.status == 'En verificación' || t.status == 'Liberar') return 3;
    if (t.traderAConfirmation && t.traderBConfirmation) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Icon(Icons.horizontal_rule, size: 45),
        trailing: Material(
          type: MaterialType.transparency,
          child: HelpButton(
            kind: 'trade',
            transactionId: widget.trade.transactionId,
            transactionName: widget.trade.name,
          ),
        ),
      ),
      child: BlocProvider(
        create: (_) => ButtonStateCubit(),
        child: BlocListener<ButtonStateCubit, ButtonState>(
          listener: (context, state) {
            if (state is ButtonFailureState) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(state.errorMessage),
                behavior: SnackBarBehavior.floating,
              ));
            }
          },
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(child: Text('Ha ocurrido un error, por favor intenta más tarde'));
                }
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final data = snap.data!.data();
                if (data == null) return const Center(child: Text('El trueque ya no existe'));
                final trade = TradeTransactionModel.fromMap({...data, 'transactionId': snap.data!.id}).toEntity();
                return _body(context, trade);
              },
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, TradeTransactionEntity t) {
    final step = _step(t);
    final isA = t.traderAId == _uid;
    final other = isA ? t.traderBDisplayName : t.traderADisplayName;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stepper(step: step),
          const SizedBox(height: 12),
          if (t.imageUrls.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ImageGallery(
                images: t.imageUrls,
                height: MediaQuery.sizeOf(context).height * 0.3,
                expandable: true,
              ),
            ),
          const SizedBox(height: 12),
          Text(t.productOffered, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          Text('Trueque con $other', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 12),
          _section('${t.traderADisplayName} busca a cambio', t.itemsWanted),
          _section('${t.traderBDisplayName} ofrece', [
            ...t.itemsReceiving,
            if (t.money != null) '\$${t.money!.toStringAsFixed(2)}',
          ]),
          const SizedBox(height: 8),
          Text('Estado: ${t.status}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          const Text('Acciones a realizar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _actions(context, t, isA),
        ],
      ),
    );
  }

  Widget _section(String title, List<String> items) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          Wrap(spacing: 6,  children: items.map((e) => Chip(label: Text(e), backgroundColor: AppColors.secondBackground,)).toList()),
        ],
      ),
    );
  }

  Widget _actions(BuildContext context, TradeTransactionEntity t, bool isA) {
    if (t.status == 'Cancelado') return const Text('El trueque fue cancelado, no hay acciones disponibles.');
    if (t.status == 'Completado') {
      return Column(children: [
        const Text('El trueque fue completado. Paklan envía cada producto a su destino; sigue el envío abajo.'),
        ShipmentsSection(kind: 'trade', transactionId: t.transactionId, currentUserId: _uid),
      ]);
    }

    final cubit = context.read<ButtonStateCubit>();
    void update(Map<String, dynamic> data) => cubit.execute(
          usecase: UpdateTradeTransactionUseCase(),
          params: {'transactionId': t.transactionId, 'data': data},
        );

    if (!(t.traderAConfirmation && t.traderBConfirmation)) {
      if (!isA) {
        return _withCancel(const Text('Espera a que la otra parte acepte el trueque.'), () => update({'status': 'Cancelado'}));
      }
      return Column(children: [
        const Text('Revisa la oferta y decide si aceptas el trueque.'),
        const SizedBox(height: 8),
        _button('Aceptar trueque', () async {
          if (await ensureHasAddress(context)) {
            update({'traderAConfirmation': true, 'status': 'Aceptado'});
          }
        }),
        const SizedBox(height: 8),
        _button('Rechazar', () => update({'status': 'Cancelado'}), color: Colors.red),
      ]);
    }

    if (t.status == 'En verificación' || t.status == 'Liberar') {
      final hasMoney = (t.money ?? 0) > 0;
      return Column(children: [
        Text(t.status == 'Liberar'
            ? 'Paklan verificó el trueque. Estamos liberando el dinero a la otra parte y enviando los productos a su destino.'
            : 'Ambos pagos fueron recibidos y el trueque está en revisión por Administración. Cada parte enviará su producto '
                'al Centro de verificación Paklan con una guía prepagada; ahí lo revisamos, la otra parte da su visto bueno '
                'y después lo enviamos a su dirección${hasMoney ? ' y liberamos el dinero' : ''}.'),
        ShipmentsSection(kind: 'trade', transactionId: t.transactionId, currentUserId: _uid),
      ]);
    }

    final iPaid = isA ? t.traderAPaid : t.traderBPaid;
    final money = isA ? 0.0 : (t.money ?? 0);
    final moneyFee = (money * _tradeMoneyFeeRate * 100).roundToDouble() / 100;
    final total = _tradeShippingFee + _tradePlatformFee + moneyFee + money;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Para continuar, ambas partes deben pagar el envío y la cuota de Paklan.'),
      const SizedBox(height: 8),
      _feeRow('Envío', _tradeShippingFee),
      _feeRow('Cuota Paklan', _tradePlatformFee),
      if (money > 0) _feeRow('Comisión por dinero (8%)', moneyFee),
      if (money > 0) _feeRow('Dinero del trueque', money),
      const Divider(),
      _feeRow('Total a pagar', total, bold: true),
      const SizedBox(height: 12),
      if (iPaid)
        const Text('Ya realizaste tu pago. Espera a que la otra parte pague para pasar a verificación.')
      else ...[
        AddressPicker(onChanged: (address) => setState(() => _address = address)),
        const SizedBox(height: 12),
        _paying
            ? const Center(child: CircularProgressIndicator())
            : Opacity(
                opacity: _address == null ? 0.5 : 1,
                child: _button('Pagar \$${total.toStringAsFixed(0)} mxn', () => _pay(t)),
              ),
      ],
      const SizedBox(height: 8),
      if (!iPaid && !(isA ? t.traderBPaid : t.traderAPaid))
        _button('Cancelar trueque', () => update({'status': 'Cancelado'}), color: Colors.red),
    ]);
  }

  Widget _feeRow(String label, double amount, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: style),
        Text('\$${amount.toStringAsFixed(2)} mxn', style: style),
      ]),
    );
  }

  Future<void> _pay(TradeTransactionEntity t) async {
    final messenger = ScaffoldMessenger.of(context);
    if (_address == null) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Elige o agrega una dirección de entrega para pagar'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() => _paying = true);
    try {
      await _stripeService.payTrade(t.transactionId, addressId: _address!.id);
      messenger.showSnackBar(const SnackBar(content: Text('Pago realizado'), behavior: SnackBarBehavior.floating));
    } on StripePaymentException catch (e) {
      if (!e.cancelled) {
        messenger.showSnackBar(SnackBar(content: Text(e.message), behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Widget _withCancel(Widget child, VoidCallback onCancel) => Column(children: [
        child,
        const SizedBox(height: 8),
        _button('Cancelar oferta', onCancel, color: Colors.red),
      ]);

  Widget _button(String text, VoidCallback onTap, {Color? color}) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryButton),
        onPressed: onTap,
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  final int step;
  const _Stepper({required this.step});

  EasyStep _step(int i, Widget icon, String title) => EasyStep(
        enabled: false,
        customStep: Opacity(opacity: step >= i ? 1 : 0.3, child: icon),
        customTitle: Text(title,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
      );

  Widget _svg(String asset) => ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: SvgPicture.asset(asset, height: 38, width: 38),
      );

  @override
  Widget build(BuildContext context) {
    return EasyStepper(
      stepRadius: 20.0,
      borderThickness: 2.0,
      padding: const EdgeInsets.symmetric(horizontal: 9.0),
      activeStepBackgroundColor: AppColors.primary,
      unreachedStepBackgroundColor: AppColors.secondBackground,
      finishedStepBackgroundColor: Colors.green[200],
      activeStep: step,
      direction: Axis.horizontal,
      steps: [
        _step(0, _svg(AppVectors.check), 'Trato\n Envíado'),
        _step(1, _svg(AppVectors.handshake), 'Trato\n Confirmado'),
        _step(2, const Icon(Icons.payments_outlined, size: 32), 'Pago de\n cuotas'),
        _step(3, const Icon(Icons.verified_user_outlined, size: 32), 'Verificación\n por Paklan'),
        _step(4, _svg(AppVectors.finish), 'Trato\n Completado'),
      ],
    );
  }
}
