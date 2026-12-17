import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/presentation/addresses/widgets/address_picker.dart';
import 'package:paklan/common/bloc/button/button_state.dart';
import 'package:paklan/common/bloc/button/button_state_cubit.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/common/widgets/button/basic_reactive_button.dart';
import 'package:paklan/data/transactions/models/new_transaction.dart';
import 'package:paklan/domain/auth/entity/user.dart';
import 'package:paklan/domain/sell/entity/sell.dart';
import 'package:paklan/domain/transactions/usecases/create_transaction.dart';
import 'package:paklan/presentation/transactions/pages/transaction_success_wo_confirmation.dart';

class SellSendDeal extends StatelessWidget {
  final TextEditingController _amountCon = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final UserEntity userEntity;
  final UserEntity currentUser;
  final SellEntity sellEntity;

  SellSendDeal({
    super.key,
    required this.userEntity,
    required this.currentUser,
    required this.sellEntity,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ButtonStateCubit(),
      child: BlocListener<ButtonStateCubit, ButtonState>(
        listener: (context, state) {
          if (state is ButtonFailureState) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.errorMessage,
                  style: const TextStyle(color: Colors.white70),
                ),
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.black87,
                showCloseIcon: true,
                closeIconColor: Colors.white70,
              ),
            );
          }
          if (state is ButtonSuccessState) {
            AppNavigator.pushAndRemove(context, TransactionSuccessWoConfirmation());
          }
        },
        child: Scaffold(
          appBar: BasicAppbar(height: 60),
          bottomNavigationBar: const BottomAppBar(
            height: 20,
            color: Colors.transparent,
            child: SizedBox(height: 5),
          ),
          body: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title(sellEntity.name ?? ''),
                  _summary(),
                  const SizedBox(height: 10),
                  _title('¿Cuánto quieres ofrecer por el producto?'),
                  _amountField(),
                  const SizedBox(height: 10),
                  _sendDeal(),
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
      child: Text(
        text,
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _summary() {
    final images = sellEntity.imageUrls ?? [];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (images.isNotEmpty)
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(images[index], width: 130, fit: BoxFit.cover),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text(sellEntity.details ?? '', style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 8),
          Text('Tipo de producto: ${sellEntity.typeOfProduct ?? ''}'),
          Text('Tipo de trato: ${sellEntity.typeOfDeal ?? ''}'),
          Text('Vendedor: ${sellEntity.sellerDisplayName ?? userEntity.displayName}'),
          Text('Precio publicado: \$${sellEntity.price ?? ''}'),
        ],
      ),
    );
  }

  Widget _amountField() {
    return Padding(
      padding: const EdgeInsets.all(13.0),
      child: TextFormField(
        keyboardType: TextInputType.number,
        validator: (value) {
          if (value == null || value.isEmpty || RegExp(r'\D+').hasMatch(value)) {
            return 'Ingresa una cantidad correcta';
          }
          return null;
        },
        controller: _amountCon,
        decoration: const InputDecoration(hintText: "\$1000.00"),
      ),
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
                if (!_formKey.currentState!.validate()) return;
                if (sellEntity.typeOfDeal != 'En persona') {
                  final hasAddress = await ensureHasAddress(context);
                  if (!hasAddress || !context.mounted) return;
                }
                NewTransactionModel newTransaction = NewTransactionModel(
                  name: sellEntity.name!,
                  amount: '${_amountCon.text}.00',
                  sellerDisplayName: sellEntity.sellerDisplayName ?? userEntity.displayName,
                  sellerId: sellEntity.sellerId ?? userEntity.userId,
                  buyerDisplayName: currentUser.displayName,
                  buyerId: currentUser.userId,
                  sellerConfirmation: false,
                  buyerConfirmation: true,
                  details: "En caso de no ser aceptado el trato dentro de 24hrs se cancelará",
                  status: "Enviado",
                  dealDetails: sellEntity.details ?? '',
                  images: [],
                  imageUrls: sellEntity.imageUrls ?? [],
                  typeOfProduct: sellEntity.typeOfProduct,
                  typeOfDeal: sellEntity.typeOfDeal,
                  sellId: sellEntity.transactionId,
                );
                context.read<ButtonStateCubit>().execute(
                  usecase: CreateTransactionUseCase(),
                  params: newTransaction,
                );
              },
              title: 'Enviar Trato',
            );
          },
        ),
      ),
    );
  }
}
