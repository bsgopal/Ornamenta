import 'package:flutter/material.dart';

import 'kaarigar_workbench_screen.dart';

/// Unified entry route for `/kaarigar`, rendering the 3-tab Artisan Atelier Workbench.
class KaarigarPortalScreen extends StatelessWidget {
  const KaarigarPortalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const KaarigarWorkbenchScreen();
  }
}
