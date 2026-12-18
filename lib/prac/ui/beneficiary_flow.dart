import 'package:bus_koi/core/services/connectivity_service.dart';
import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/repo/beneficiary_repository.dart';
import 'package:bus_koi/prac/ui/add_beneficiary_screen.dart';
import 'package:bus_koi/prac/ui/beneficiary_details_screen.dart';
import 'package:bus_koi/prac/ui/beneficiary_list_screen.dart';
import 'package:bus_koi/prac/ui/edit_beneficiary_screen.dart';
import 'package:bus_koi/prac/ui/vm/beneficiary_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class BeneficiaryRoutes {
  BeneficiaryRoutes._();

  static const list = '/';
  static const add = '/add';
  static const details = '/details';
  static const edit = '/edit';
}

class BeneficiaryFlow extends StatefulWidget {
  const BeneficiaryFlow({super.key});

  @override
  State<BeneficiaryFlow> createState() => _BeneficiaryFlowState();
}

class _BeneficiaryFlowState extends State<BeneficiaryFlow> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => BeneficiaryViewmodel(
        context.read<BeneficiaryRepository>(),
        connectivityService: context.read<ConnectivityService>(),
      )..loadInitialBeneficiaries(showFullScreenLoader: true),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final nestedNav = _navigatorKey.currentState;
          if (nestedNav != null && nestedNav.canPop()) {
            nestedNav.pop();
          } else if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            SystemNavigator.pop();
          }
        },
        child: Navigator(
          key: _navigatorKey,
          initialRoute: BeneficiaryRoutes.list,
          onGenerateRoute: _onGenerateRoute,
        ),
      ),
    );
  }

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case BeneficiaryRoutes.add:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const AddBeneficiaryScreen(),
        );
      case BeneficiaryRoutes.details:
        final id = settings.arguments as int;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => BeneficiaryDetailsScreen(id: id),
        );
      case BeneficiaryRoutes.edit:
        final beneficiary = settings.arguments as Beneficiary;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => EditBeneficiaryScreen(beneficiary: beneficiary),
        );
      case BeneficiaryRoutes.list:
      default:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const BeneficiaryListScreen(),
        );
    }
  }
}
