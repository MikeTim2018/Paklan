import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/presentation/help/widgets/help_cases_list.dart';

/// Menu > Ayuda: every case the user has reported.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: BasicAppbar(height: 80, title: Text('Ayuda')),
      body: HelpCasesList(),
    );
  }
}
