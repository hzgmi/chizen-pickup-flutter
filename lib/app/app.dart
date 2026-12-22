import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/home/home_screen.dart';
import '../state/pickup_controller.dart';
import '../widgets/common.dart';
import 'theme.dart';

class ChizenPickupApp extends StatefulWidget {
  const ChizenPickupApp({super.key});

  @override
  State<ChizenPickupApp> createState() => _ChizenPickupAppState();
}

class _ChizenPickupAppState extends State<ChizenPickupApp> {
  late final PickupController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PickupController();
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CHIZEN Pickup',
      debugShowCheckedModeBanner: false,
      theme: buildPickupTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      scrollBehavior: const _PickupScrollBehavior(),
      home: _RootGate(controller: _controller),
    );
  }
}

class _PickupScrollBehavior extends MaterialScrollBehavior {
  const _PickupScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class _RootGate extends StatelessWidget {
  const _RootGate({required this.controller});

  final PickupController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (controller.bootState == PickupBootState.ready) {
          return PickupHome(controller: controller);
        }
        if (controller.bootState == PickupBootState.failed) {
          return MessageScreen(
            icon: '📡',
            title: 'تعذر الاتصال بالخدمة',
            message: controller.bootError ??
                'تحقق من اتصالك بالإنترنت ثم أعد المحاولة',
            actionLabel: 'إعادة المحاولة',
            onAction: controller.start,
          );
        }
        return const BootScreen(message: 'جارٍ تجهيز نقطة الاستلام...');
      },
    );
  }
}
