import 'dart:async';

import 'package:algoliasearch/algoliasearch_lite.dart';
import 'package:flutter/material.dart';
import 'package:paklan/core/configs/algolia_configs.dart';
import 'package:paklan/data/admin/source/admin_service.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';

class AdminPosts extends StatelessWidget {
  const AdminPosts({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: PostKind.values.length,
      child: Column(
        children: [
          TabBar(tabs: [for (final kind in PostKind.values) Tab(text: kind.label)]),
          Expanded(
            child: TabBarView(
              children: [for (final kind in PostKind.values) _PostsSearchTab(kind: kind)],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostsSearchTab extends StatefulWidget {
  final PostKind kind;
  const _PostsSearchTab({required this.kind});

  @override
  State<_PostsSearchTab> createState() => _PostsSearchTabState();
}

class _PostsSearchTabState extends State<_PostsSearchTab> with AutomaticKeepAliveClientMixin {
  final AdminService _service = AdminService();
  final TextEditingController _search = TextEditingController();
  late final SearchClient _client = SearchClient(
    appId: AlgoliaConfigs().appId,
    apiKey: AlgoliaConfigs().apiKey,
  );
  Timer? _debounce;
  List<Map<String, dynamic>> _hits = [];
  bool _loading = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  String get _indexName {
    final configs = AlgoliaConfigs();
    return switch (widget.kind) {
      PostKind.sell => configs.sellIndexName,
      PostKind.iso => configs.isoIndexName,
      PostKind.trade => configs.tradeIndexName,
    };
  }

  @override
  void initState() {
    super.initState();
    _runSearch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _runSearch);
  }

  Future<void> _runSearch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _client.searchIndex(
        request: SearchForHits(indexName: _indexName, query: _search.text.trim(), hitsPerPage: 30),
      );
      if (!mounted) return;
      setState(() => _hits = result.hits.map((h) => Map<String, dynamic>.from(h.toJson())).toList());
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo buscar. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _delete(Map<String, dynamic> hit) async {
    final postId = hit['objectID'] as String? ?? '';
    final reason = await _askReason(hit['name'] as String? ?? '');
    if (reason == null || postId.isEmpty) return;
    try {
      await _service.deletePost(widget.kind.name, postId, reason);
      if (!mounted) return;
      setState(() => _hits.removeWhere((h) => h['objectID'] == postId));
      _message('Publicación eliminada y usuario notificado.');
    } on AdminException catch (e) {
      if (mounted) _message(e.message);
    } catch (_) {
      if (mounted) _message('Ocurrió un error inesperado.');
    }
  }

  Future<String?> _askReason(String postName) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) {
        String? error;
        return StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            title: const Text('Eliminar publicación'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Se eliminará "$postName" y el usuario recibirá una notificación con el motivo.'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  maxLength: 300,
                  decoration: InputDecoration(
                    labelText: 'Motivo de la eliminación',
                    errorText: error,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              TextButton(
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.length < 5) {
                    setLocal(() => error = 'Escribe al menos 5 caracteres');
                    return;
                  }
                  Navigator.pop(context, text);
                },
                child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() => Future.delayed(const Duration(milliseconds: 500), controller.dispose)); // the dialog is still animating out
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar publicaciones de ${widget.kind.label.toLowerCase()}',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _error != null
              ? Center(child: Text(_error!))
              : _hits.isEmpty && !_loading
                  ? const Center(child: Text('Sin resultados'))
                  : ListView.separated(
                      itemCount: _hits.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) => _tile(_hits[i]),
                    ),
        ),
      ],
    );
  }

  Widget _tile(Map<String, dynamic> hit) {
    final urls = (hit['imageUrls'] as List?)?.whereType<String>().toList() ?? const <String>[];
    final owner = (hit['sellerDisplayName'] ?? hit['buyerDisplayName'] ?? '') as String;
    final amount = switch (widget.kind) {
      PostKind.sell => '\$${hit['price'] ?? ''} mxn',
      PostKind.iso => '\$${hit['reward'] ?? ''} mxn',
      PostKind.trade => 'Busca: ${((hit['exchangeProducts'] as List?) ?? const []).join(', ')}',
    };
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 52,
          height: 52,
          child: urls.isEmpty
              ? const ColoredBox(color: Colors.black12, child: Icon(Icons.image_outlined))
              : Image.network(
                  urls.first,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image_outlined)),
                ),
        ),
      ),
      title: Text('${hit['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('$owner · ${hit['status'] ?? ''}\n$amount', maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: true,
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        tooltip: 'Eliminar',
        onPressed: () => _delete(hit),
      ),
    );
  }
}
