import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/admin/source/admin_service.dart';
import 'package:paklan/presentation/admin/pages/admin_home.dart';
import 'package:paklan/presentation/documents/pages/my_documents_page.dart';
import 'package:paklan/presentation/home/bloc/user_info_display_cubit.dart';
import 'package:paklan/presentation/home/bloc/user_info_display_state.dart';
import 'package:paklan/presentation/my_posts/pages/my_posts_page.dart';
import 'package:paklan/presentation/notifications/pages/notification_center.dart';
import 'package:paklan/presentation/payments/pages/payments_page.dart';
import 'package:paklan/presentation/profile/pages/profile_home.dart';
import 'package:paklan/presentation/terms/pages/terms_page.dart';
import 'package:paklan/presentation/transactions/pages/transaction_history.dart';
import 'package:paklan/presentation/wishlist/pages/wishlist_page.dart';

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  late final Future<String> _role = AdminService().getRole();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(hideBack: true, height: 80, title: Text('Menú')),
      body: ListView(
        children: [
          _option(context, Icons.person_outline, 'Perfil', const ProfileHome()),
          _notificationsOption(context),
          _option(context, Icons.payments_outlined, 'Pagos', const PaymentsPage()),
          _option(context, Icons.storefront_outlined, 'Mis publicaciones', const MyPostsPage()),
          _option(context, Icons.favorite_border, 'Lista de deseos', const WishlistPage()),
          _option(context, Icons.description_outlined, 'Mis Documentos', const MyDocumentsPage()),
          _option(context, Icons.history, 'Transacciones pasadas',
              _SubPage(title: 'Transacciones pasadas', child: TransactionHistory())),
          _option(context, Icons.star_outline, 'Reseñas',
              const _SubPage(title: 'Reseñas', child: _ComingSoon('Aún no tienes reseñas'))),
          _option(context, Icons.help_outline, 'Ayuda',
              const _SubPage(title: 'Ayuda', child: _ComingSoon('Próximamente centro de ayuda'))),
          _option(context, Icons.gavel_outlined, 'Términos y condiciones', const TermsPage()),
          FutureBuilder<String>(
            future: _role,
            builder: (context, snapshot) {
              final role = snapshot.data;
              if (role != 'owner' && role != 'admin') return const SizedBox.shrink();
              return _option(context, Icons.admin_panel_settings_outlined, 'Administración',
                  AdminHome(role: role!));
            },
          ),
        ],
      ),
    );
  }

  Widget _notificationsOption(BuildContext context) {
    return BlocBuilder<UserInfoDisplayCubit, UserInfoDisplayState>(
      builder: (context, state) {
        final count = state is UserInfoLoaded ? state.user.notificationNumber : 0;
        return _option(
          context,
          Icons.notifications_outlined,
          'Notificaciones',
          const NotificationCenter(),
          badge: count,
        );
      },
    );
  }

  Widget _option(BuildContext context, IconData icon, String label, Widget page, {int badge = 0}) {
    return Column(
      children: [
        ListTile(
          leading: Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            child: Icon(icon, color: Colors.black87),
          ),
          title: Text(label),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => AppNavigator.push(context, page),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _SubPage extends StatelessWidget {
  final String title;
  final Widget child;
  const _SubPage({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BasicAppbar(height: 80, title: Text(title)),
      body: child,
    );
  }
}

class _ComingSoon extends StatelessWidget {
  final String text;
  const _ComingSoon(this.text);

  @override
  Widget build(BuildContext context) => Center(child: Text(text));
}
