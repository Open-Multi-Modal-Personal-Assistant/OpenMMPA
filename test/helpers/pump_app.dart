import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:inspector_gadget/l10n/arb/app_localizations.dart';
import 'package:inspector_gadget/preferences/service/preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pref/pref.dart';

extension PumpApp on WidgetTester {
  Future<void> pumpApp(Widget widget) {
    final mockPreferences = GetIt.I.get<PreferencesService>();
    return pumpWidget(
      PrefService(
        service: mockPreferences.prefService!,
        child: MaterialApp(
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            GlobalMaterialLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            // Bridges theme & localizations for legacy packages
            // (e.g. listview_utils_plus).
            // ignore: deprecated_member_use
            return MaterialUiCompatibilityBridge(
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: widget,
        ),
      ),
    );
  }

  Future<void> pumpAndSettleEx([int minTimes = 1]) async {
    var count = 0;
    var wasThereError = false;
    do {
      wasThereError = false;
      try {
        await pumpAndSettle();
        // Catching FlutterError allows for animations to finish across retries
        // ignore: avoid_catching_errors
      } on FlutterError {
        wasThereError = true;
      }
      count += 1;
    } while (wasThereError && count < minTimes);
  }
}
