import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/common/bloc/photo_selection/photo_selection_cubit.dart';
import 'package:paklan/common/bloc/photo_selection/photo_selection_state.dart';
import 'package:paklan/common/helper/photo_upload/photo_helper_functions.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';

const _maxImages = 6;

class EditPostPage extends StatelessWidget {
  final MyPost post;
  final MyPostsService service;
  const EditPostPage({super.key, required this.post, required this.service});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ImagePickerCubit(maxImageLimit: _maxImages),
      child: _EditPostForm(post: post, service: service),
    );
  }
}

class _EditPostForm extends StatefulWidget {
  final MyPost post;
  final MyPostsService service;
  const _EditPostForm({required this.post, required this.service});

  @override
  State<_EditPostForm> createState() => _EditPostFormState();
}

class _EditPostFormState extends State<_EditPostForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.post.name);
  late final _details = TextEditingController(text: widget.post.details);
  late final _amount = TextEditingController(text: widget.post.amount);
  final _product = TextEditingController();
  late List<String> _products = [...widget.post.exchangeProducts];
  late List<String> _existingImages = [...widget.post.imageUrls];
  late String _typeOfProduct = widget.post.typeOfProduct;
  late String _typeOfDeal = widget.post.typeOfDeal;
  bool _saving = false;

  PostKind get _kind => widget.post.kind;

  @override
  void dispose() {
    _name.dispose();
    _details.dispose();
    _amount.dispose();
    _product.dispose();
    super.dispose();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(color: Colors.white70)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.black87,
      showCloseIcon: true,
      closeIconColor: Colors.white70,
    ));
  }

  void _addProduct() {
    final value = _product.text.trim();
    if (value.isEmpty || _products.contains(value)) return;
    setState(() => _products = [..._products, value]);
    _product.clear();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final cubit = context.read<ImagePickerCubit>();
    final newImages = cubit.getCurrentImages();
    if (_existingImages.length + newImages.length == 0) {
      _toast('Debes tener al menos una foto del producto');
      return;
    }
    if (_existingImages.length + newImages.length > _maxImages) {
      _toast('Solo puedes tener hasta $_maxImages fotos');
      return;
    }
    if (_kind == PostKind.trade && _products.isEmpty) {
      _toast('Agrega al menos un artículo que buscas a cambio');
      return;
    }

    setState(() => _saving = true);
    try {
      final urls = [..._existingImages, ...await _uploadNew(newImages)];
      final fields = <String, dynamic>{
        'name': _name.text.trim(),
        'details': _details.text.trim(),
        'typeOfProduct': _typeOfProduct,
        'imageUrls': urls,
      };
      switch (_kind) {
        case PostKind.sell:
          fields['price'] = _amount.text.trim();
          fields['typeOfDeal'] = _typeOfDeal;
        case PostKind.iso:
          fields['reward'] = _amount.text.trim();
          fields['typeOfDeal'] = _typeOfDeal;
        case PostKind.trade:
          fields['exchangeProducts'] = _products;
      }
      await widget.service.update(widget.post, fields);
      if (mounted) Navigator.of(context).pop(true);
    } on MyPostsException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('No pudimos guardar los cambios, intenta de nuevo');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<List<String>> _uploadNew(List<File> images) {
    if (images.isEmpty) return Future.value([]);
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final helper = PhotoHelperFunctions();
    return helper.uploadImagesAndWaitForResize(
      images: images,
      originalPaths: images.map((f) => helper.generateSinglePath(f.path, uid)).toList(),
      resizeSuffix: '_700x700',
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(13, 16, 13, 6),
        child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );

  Widget _padded(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: child);

  Widget _choices(List<String> options, String selected, ValueChanged<String> onSelected) {
    return _padded(Wrap(
      spacing: 10,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(option),
            selected: option == selected,
            onSelected: (_) => onSelected(option),
          ),
      ],
    ));
  }

  Widget _photos() {
    return _padded(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final url in _existingImages)
              _thumb(
                Image.network(url, fit: BoxFit.cover),
                () => setState(() => _existingImages = _existingImages.where((u) => u != url).toList()),
              ),
            BlocBuilder<ImagePickerCubit, ImagePickerState>(
              builder: (context, state) {
                if (state is ImagePickerLoadingState) return const CircularProgressIndicator();
                final images = state is ImagePickerLoadedState ? state.images : <File>[];
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < images.length; i++)
                      _thumb(
                        Image.file(images[i], fit: BoxFit.cover),
                        () => context.read<ImagePickerCubit>().deleteImage(i),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => context.read<ImagePickerCubit>().pickCameraImage(),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Cámara'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => context.read<ImagePickerCubit>().pickMultipleImages(),
              icon: const Icon(Icons.photo_library),
              label: const Text('Galería'),
            ),
          ],
        ),
      ],
    ));
  }

  Widget _thumb(Widget image, VoidCallback onRemove) {
    return SizedBox(
      width: 90,
      height: 90,
      child: Stack(
        children: [
          Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: image)),
          Positioned(
            top: 2,
            right: 2,
            child: GestureDetector(
              onTap: onRemove,
              child: const CircleAvatar(
                radius: 12,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amountSection() {
    final isSell = _kind == PostKind.sell;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(isSell ? 'Precio' : 'Precio máximo que pagarías (opcional)'),
        _padded(TextFormField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: '\$1000.00'),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) return isSell ? 'Ingresa el precio' : null;
            final number = double.tryParse(text);
            return number == null || number <= 0 ? 'Ingresa una cantidad correcta' : null;
          },
        )),
      ],
    );
  }

  Widget _productsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('¿Qué buscas a cambio?'),
        _padded(TextField(
          controller: _product,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _addProduct(),
          decoration: InputDecoration(
            hintText: 'Ej. Bicicleta, consola, etc.',
            suffixIcon: IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: _addProduct),
          ),
        )),
        _padded(Wrap(
          spacing: 8,
          children: [
            for (final p in _products)
              Chip(label: Text(p), onDeleted: () => setState(() => _products = _products.where((i) => i != p).toList())),
          ],
        )),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(height: 60, title: Text('Editar publicación')),
      body: AbsorbPointer(
        absorbing: _saving,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label('Nombre del producto'),
                _padded(TextFormField(
                  controller: _name,
                  validator: (value) {
                    final length = value?.trim().length ?? 0;
                    if (length < 3) return 'El campo debe tener al menos 3 caracteres';
                    if (length > 24) return 'El campo debe tener menos de 25 caracteres';
                    return null;
                  },
                )),
                _label('Descripción'),
                _padded(TextFormField(
                  controller: _details,
                  maxLines: 4,
                  validator: (value) {
                    final length = value?.trim().length ?? 0;
                    if (length < 5) return 'El campo debe tener al menos 5 caracteres';
                    if (length > 250) return 'El campo debe tener menos de 250 caracteres';
                    return null;
                  },
                )),
                _label('Tipo de producto'),
                _choices(['Original', 'Reproducción'], _typeOfProduct, (v) => setState(() => _typeOfProduct = v)),
                if (_kind != PostKind.trade) ...[
                  _label('Tipo de trato'),
                  _choices(['Envío', 'En persona'], _typeOfDeal, (v) => setState(() => _typeOfDeal = v)),
                  _amountSection(),
                ] else
                  _productsSection(),
                _label('Fotos'),
                _photos(),
                const SizedBox(height: 24),
                _padded(SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Guardar cambios'),
                  ),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
