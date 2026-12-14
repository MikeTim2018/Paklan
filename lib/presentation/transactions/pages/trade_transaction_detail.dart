import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_stepper/easy_stepper.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:paklan/common/bloc/button/button_state.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/widgets/image_gallery.dart';
import 'package:paklan/core/configs/assets/app_vectors.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/transactions/models/trade_transaction.dart';
import 'package:paklan/domain/transactions/entity/trade_transaction.dart';
import 'package:paklan/domain/transactions/usecases/get_trade_transaction.dart';
import 'package:paklan/domain/transactions/usecases/update_trade_transaction.dart';
import 'package:paklan/service_locator.dart';

class TradeTransactionDetail extends StatefulWidget {
  final TradeTransactionEntity trade;
  const TradeTransactionDetail({super.key, required this.trade});

  @override
  State<TradeTransactionDetail> createState() => _TradeTransactionDetailState();
}

class _TradeTransactionDetailState extends State<TradeTransactionDetail> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      sl<GetTradeTransactionUseCase>().call(widget.trade.transactionId);
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  int _step(TradeTransactionEntity t) {
    if (t.status == 'Completado') return 5;
    if (t.status == 'Productos enviados') return 3;
    if (t.traderAConfirmation && t.traderBConfirmation) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Icon(Icons.horizontal_rule, size: 45)),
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
    if (t.status == 'Completado') return const Text('El trueque fue completado, no hay acciones a realizar.');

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
        _button('Aceptar trueque', () => update({'traderAConfirmation': true, 'status': 'Aceptado'})),
        const SizedBox(height: 8),
        _button('Rechazar', () => update({'status': 'Cancelado'}), color: Colors.red),
      ]);
    }

    if (t.status == 'Productos enviados') {
      return const Text(
          'Ambos productos ya fueron enviados al almacén de Paklan. Paklan los está verificando y después serán enviados a cada persona.');
    }

    final iSent = isA ? t.traderASent : t.traderBSent;
    final otherSent = isA ? t.traderBSent : t.traderASent;
    final info = const Text(
        'En el paso "Productos enviados", los productos se enviarán al almacén de Paklan para ser inspeccionados y después serán enviados a cada persona.');
    if (iSent) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        info,
        const SizedBox(height: 8),
        const Text('Ya marcaste tu producto como enviado. Espera a que la otra parte envíe el suyo.'),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      info,
      const SizedBox(height: 8),
      _button('Marcar mi producto como enviado', () {
        update({
          isA ? 'traderASent' : 'traderBSent': true,
          if (otherSent) 'status': 'Productos enviados',
        });
      }),
    ]);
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
        _step(2, const Icon(Icons.local_shipping_outlined, size: 32), 'Productos\n Enviados'),
        _step(3, const Icon(Icons.verified_user_outlined, size: 32), 'Verificación\n por Paklan'),
        _step(4, _svg(AppVectors.finish), 'Trato\n Completado'),
      ],
    );
  }
}
