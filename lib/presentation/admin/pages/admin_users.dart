import 'package:flutter/material.dart';
import 'package:paklan/data/admin/source/admin_service.dart';

class AdminUsers extends StatefulWidget {
  final bool isOwner;
  const AdminUsers({super.key, required this.isOwner});

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> {
  final AdminService _service = AdminService();
  final TextEditingController _search = TextEditingController();

  List<AdminUser> _results = [];
  List<AdminUser> _blocked = [];
  List<AdminUser> _admins = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refreshLists();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      if (!mounted) return;
      _showMessage(success);
      await _refreshLists();
      if (_search.text.trim().length >= 3) await _doSearch();
    } on AdminException catch (e) {
      if (mounted) _showMessage(e.message);
    } catch (_) {
      if (mounted) _showMessage('Ocurrió un error inesperado.');
    }
  }

  Future<void> _refreshLists() async {
    try {
      final blocked = await _service.blockedUsers();
      final admins = widget.isOwner ? await _service.admins() : <AdminUser>[];
      if (!mounted) return;
      setState(() {
        _blocked = blocked;
        _admins = admins;
      });
    } on AdminException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _doSearch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _service.searchUsers(_search.text);
      if (!mounted) return;
      setState(() => _results = results);
    } on AdminException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _block(AdminUser user) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Bloquear a ${user.displayName.isEmpty ? user.email : user.displayName}'),
        content: TextField(
          controller: reason,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Motivo'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bloquear')),
        ],
      ),
    );
    final text = reason.text.trim();
    Future.delayed(const Duration(milliseconds: 500), reason.dispose); // the dialog is still animating out
    if (confirmed != true) return;
    await _run(() => _service.setBlocked(user.uid, true, reason: text), 'Usuario bloqueado');
  }

  Widget _userTile(AdminUser user) {
    final actions = <Widget>[];
    if (user.role == null) {
      actions.add(user.blocked
          ? TextButton(
              onPressed: () => _run(() => _service.setBlocked(user.uid, false), 'Usuario desbloqueado'),
              child: const Text('Desbloquear'),
            )
          : TextButton(
              onPressed: () => _block(user),
              child: const Text('Bloquear', style: TextStyle(color: Colors.redAccent)),
            ));
      if (widget.isOwner && !user.blocked) {
        actions.add(TextButton(
          onPressed: () => _run(() => _service.addAdmin(user.uid), 'Administrador agregado'),
          child: const Text('Hacer admin'),
        ));
      }
    } else if (widget.isOwner && user.role == 'admin') {
      actions.add(TextButton(
        onPressed: () => _run(() => _service.removeAdmin(user.uid), 'Administrador removido'),
        child: const Text('Quitar admin', style: TextStyle(color: Colors.redAccent)),
      ));
    }
    return Column(
      children: [
        ListTile(
          title: Text(user.displayName.isEmpty ? user.email : user.displayName),
          subtitle: Text([
            user.email,
            if (user.role != null) user.role == 'owner' ? 'Propietario' : 'Administrador',
            if (user.blocked) 'Bloqueado${user.blockedReason == null ? '' : ': ${user.blockedReason}'}',
          ].join('\n')),
          isThreeLine: user.role != null || user.blocked,
        ),
        if (actions.isNotEmpty)
          Align(alignment: Alignment.centerRight, child: Wrap(children: actions)),
        const Divider(height: 1),
      ],
    );
  }

  Widget _list(List<AdminUser> users, String empty) => users.isEmpty
      ? Center(child: Text(empty))
      : ListView(children: users.map(_userTile).toList());

  @override
  Widget build(BuildContext context) {
    final tabs = <Tab>[
      const Tab(text: 'Buscar'),
      const Tab(text: 'Bloqueados'),
      if (widget.isOwner) const Tab(text: 'Admins'),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          TabBar(tabs: tabs),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _doSearch(),
                        decoration: InputDecoration(
                          hintText: 'Correo del usuario',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _doSearch),
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                      ),
                    Expanded(
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : _list(_results, 'Busca un usuario por correo'),
                    ),
                  ],
                ),
                _list(_blocked, 'No hay usuarios bloqueados'),
                if (widget.isOwner)
                  _list(_admins, 'Aún no hay administradores adicionales (máx. 3)'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
