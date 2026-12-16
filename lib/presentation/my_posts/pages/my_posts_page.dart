import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';
import 'package:paklan/presentation/my_posts/pages/edit_post_page.dart';

class MyPostsPage extends StatelessWidget {
  const MyPostsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final service = MyPostsService();
    return DefaultTabController(
      length: PostKind.values.length,
      child: Scaffold(
        appBar: BasicAppbar(
          height: 80,
          title: const Text('Mis publicaciones'),
        ),
        body: Column(
          children: [
            TabBar(
              tabs: [for (final kind in PostKind.values) Tab(text: kind.label)],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final kind in PostKind.values) _PostsTab(kind: kind, service: service),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostsTab extends StatefulWidget {
  final PostKind kind;
  final MyPostsService service;
  const _PostsTab({required this.kind, required this.service});

  @override
  State<_PostsTab> createState() => _PostsTabState();
}

class _PostsTabState extends State<_PostsTab> with AutomaticKeepAliveClientMixin {
  late final Stream<List<MyPost>> _posts = widget.service.watch(widget.kind);
  Map<String, bool>? _locks;
  String _lockedFor = '';
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  Future<void> _loadLocks() async {
    try {
      final locks = await widget.service.lockState(widget.kind);
      if (mounted) setState(() => _locks = locks);
    } catch (_) {
      if (mounted) setState(() => _locks = {});
    }
  }

  void _syncLocks(List<MyPost> posts) {
    final signature = posts.map((p) => p.id).join(',');
    if (signature == _lockedFor) return;
    _lockedFor = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadLocks());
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

  Future<void> _edit(MyPost post) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditPostPage(post: post, service: widget.service)),
    );
    if (saved == true) {
      _toast('Publicación actualizada');
      _loadLocks();
    }
  }

  Future<void> _delete(MyPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar publicación'),
        content: Text('¿Seguro que quieres eliminar "${post.name}"? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await widget.service.delete(post);
      _toast('Publicación eliminada');
    } on MyPostsException catch (e) {
      _toast(e.message);
      _loadLocks();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<MyPost>>(
      stream: _posts,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('No pudimos cargar tus publicaciones'));
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final posts = snapshot.data!;
        if (posts.isEmpty) {
          return Center(child: Text('Aún no tienes publicaciones de ${widget.kind.label.toLowerCase()}'));
        }
        _syncLocks(posts);
        return RefreshIndicator(
          onRefresh: _loadLocks,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              final locked = _locks?[post.id];
              return _PostCard(
                post: post,
                locked: locked,
                busy: _busy,
                onEdit: () => _edit(post),
                onDelete: () => _delete(post),
              );
            },
          ),
        );
      },
    );
  }
}

class _PostCard extends StatelessWidget {
  final MyPost post;
  final bool? locked;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PostCard({
    required this.post,
    required this.locked,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  String get _subtitle {
    switch (post.kind) {
      case PostKind.sell:
        return post.amount.isEmpty ? '' : '\$${post.amount} MXN';
      case PostKind.iso:
        return post.amount.isEmpty ? 'Recompensa por definir' : 'Pago máx. \$${post.amount} MXN';
      case PostKind.trade:
        return post.exchangeProducts.isEmpty ? '' : 'Busco: ${post.exchangeProducts.join(', ')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAct = locked == false && !busy;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: post.imageUrls.isEmpty
                        ? const ColoredBox(color: Colors.black12, child: Icon(Icons.image_not_supported_outlined))
                        : Image.network(
                            post.imageUrls.first,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image_outlined)),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(post.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      if (_subtitle.isNotEmpty) Text(_subtitle),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        children: [
                          Chip(
                            label: Text(post.status),
                            visualDensity: VisualDensity.compact,
                          ),
                          if (locked == true)
                            const Chip(
                              avatar: Icon(Icons.lock_outline, size: 16),
                              label: Text('Trato confirmado'),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (locked == true)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Ya tiene un trato aceptado o confirmado, por lo que no se puede editar ni eliminar.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: canAct ? onEdit : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar'),
                ),
                TextButton.icon(
                  onPressed: canAct ? onDelete : null,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Eliminar'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
