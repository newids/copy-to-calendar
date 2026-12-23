import 'package:c2c_app/l10n/app_localizations.dart';
import 'package:c2c_app/ui/compose_page.dart';
import 'package:material_ui/material_ui.dart';

class C2cApp extends StatelessWidget {
  const C2cApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const ComposePage(),
    );
  }
}
