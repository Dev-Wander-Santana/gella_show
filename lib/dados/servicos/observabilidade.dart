import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';

import '../../dominio/modelos.dart';

/// Relatórios de falhas, eventos de uso e medição de desempenho.
/// Tudo começa DESLIGADO e só é ativado conforme o consentimento (LGPD).
abstract class ObservabilidadeServico {
  Future<void> aplicarConsentimento(Consentimento? c);
  void registrarErro(Object erro, StackTrace? pilha, {bool fatal = false});
  Future<void> evento(String nome, [Map<String, Object>? parametros]);
  Future<void> definirUsuario(String? uid);

  /// Mede o tempo de uma operação (trace do Performance Monitoring).
  Future<T> medir<T>(String nome, Future<T> Function() operacao);
}

/// Usada nos testes e quando o Firebase não está disponível.
class ObservabilidadeNula implements ObservabilidadeServico {
  final List<String> eventos = [];
  @override
  Future<void> aplicarConsentimento(Consentimento? c) async {}
  @override
  void registrarErro(Object erro, StackTrace? pilha, {bool fatal = false}) {}
  @override
  Future<void> evento(String nome, [Map<String, Object>? parametros]) async => eventos.add(nome);
  @override
  Future<void> definirUsuario(String? uid) async {}
  @override
  Future<T> medir<T>(String nome, Future<T> Function() operacao) => operacao();
}

class ObservabilidadeFirebase implements ObservabilidadeServico {
  bool _usoPermitido = false;

  /// Na web o Analytics só funciona se o projeto tiver measurementId.
  FirebaseAnalytics? get _analytics {
    if (kIsWeb && Firebase.app().options.measurementId == null) return null;
    return FirebaseAnalytics.instance;
  }

  @override
  Future<void> aplicarConsentimento(Consentimento? c) async {
    _usoPermitido = c?.analytics ?? false;
    try {
      await _analytics?.setAnalyticsCollectionEnabled(_usoPermitido);
    } catch (e) {
      debugPrint('Analytics: $e');
    }
    try {
      await FirebasePerformance.instance.setPerformanceCollectionEnabled(_usoPermitido);
    } catch (e) {
      debugPrint('Performance: $e');
    }
    if (!kIsWeb) {
      try {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(c?.crashlytics ?? false);
      } catch (e) {
        debugPrint('Crashlytics: $e');
      }
    }
  }

  @override
  void registrarErro(Object erro, StackTrace? pilha, {bool fatal = false}) {
    debugPrint('Erro${fatal ? ' fatal' : ''}: $erro');
    if (kIsWeb) return; // Crashlytics não tem versão web
    FirebaseCrashlytics.instance.recordError(erro, pilha, fatal: fatal).ignore();
  }

  @override
  Future<void> evento(String nome, [Map<String, Object>? parametros]) async {
    if (!_usoPermitido) return;
    try {
      await _analytics?.logEvent(name: nome, parameters: parametros);
    } catch (e) {
      debugPrint('Analytics: $e');
    }
  }

  @override
  Future<void> definirUsuario(String? uid) async {
    if (kIsWeb) return;
    try {
      await FirebaseCrashlytics.instance.setUserIdentifier(uid ?? '');
    } catch (_) {}
  }

  @override
  Future<T> medir<T>(String nome, Future<T> Function() operacao) async {
    Trace? trace;
    try {
      trace = FirebasePerformance.instance.newTrace(nome);
      await trace.start();
    } catch (_) {
      trace = null;
    }
    try {
      return await operacao();
    } finally {
      try {
        await trace?.stop();
      } catch (_) {}
    }
  }
}
