import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'dados/firestore/auth_firebase.dart';
import 'dados/firestore/infra.dart';
import 'dados/firestore/repositorios_firestore.dart';
import 'dados/repositorios.dart';
import 'dados/servicos/observabilidade.dart';
import 'firebase_options.dart';
import 'ui/inicio/portao_view.dart';
import 'ui/inicio/portao_viewmodel.dart';
import 'ui/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await initializeDateFormatting('pt_BR');

  // Cache local ilimitado: o app abre e mostra dados mesmo sem internet.
  FirebaseFirestore.instance.settings =
      const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);

  final obs = ObservabilidadeFirebase();
  await obs.aplicarConsentimento(null); // tudo desligado até o consentimento

  // Falhas não tratadas vão para o Crashlytics (se o usuário consentiu).
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    obs.registrarErro(d.exception, d.stack, fatal: true);
  };
  PlatformDispatcher.instance.onError = (erro, pilha) {
    obs.registrarErro(erro, pilha, fatal: true);
    return true;
  };

  runApp(GellaShowApp.comFirebase(obs));
}

class GellaShowApp extends StatelessWidget {
  final List<SingleChildWidget> dependencias;
  const GellaShowApp({super.key, required this.dependencias});

  /// Injeção de dependências: as telas pedem os CONTRATOS (classes
  /// abstratas); aqui decidimos que a implementação é o Firebase.
  factory GellaShowApp.comFirebase(ObservabilidadeServico obs) {
    final db = FirebaseFirestore.instance;
    final auth = FirebaseAuth.instance;
    final executor = ExecutorAtomico(db, aoFalharEnvio: (e, s) => obs.registrarErro(e, s));
    final vendas = VendaFirestore(db, auth, executor);
    return GellaShowApp(dependencias: [
      Provider<ObservabilidadeServico>.value(value: obs),
      Provider<AuthRepositorio>.value(value: AuthFirebase(auth, db)),
      Provider<ProdutoRepositorio>.value(value: ProdutoFirestore(db, auth, executor)),
      Provider<FuncionarioRepositorio>.value(value: FuncionarioFirestore(db, auth, executor)),
      Provider<VendaRepositorio>.value(value: vendas),
      Provider<PagamentoRepositorio>.value(value: PagamentoFirestore(db, auth, executor, vendas)),
      Provider<AtividadeRepositorio>.value(value: AtividadeFirestore(db, auth, executor)),
      Provider<ConsentimentoRepositorio>.value(value: ConsentimentoFirestore(db)),
    ]);
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ...dependencias,
          ChangeNotifierProvider(create: (c) => PortaoViewModel(c.read(), c.read(), c.read(), c.read())..iniciar()),
        ],
        child: MaterialApp(
          title: 'Gella Show',
          debugShowCheckedModeBanner: false,
          theme: temaGella(),
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const PortaoView(),
        ),
      );
}
