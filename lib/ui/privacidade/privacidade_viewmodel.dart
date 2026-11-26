import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

/// Consentimento (LGPD), configurações de privacidade e exclusão de conta.
class PrivacidadeViewModel extends ViewModelBase with ExecutaAcoes {
  final AuthRepositorio auth;
  final ConsentimentoRepositorio repo;
  final ObservabilidadeServico obs;

  PrivacidadeViewModel(this.auth, this.repo, this.obs);

  EstadoTela estado = EstadoTela.carregando;
  String mensagemErro = '';

  /// Caixas começam DESMARCADAS: consentimento só por ação afirmativa.
  bool aceitePolitica = false;
  bool analytics = false;
  bool crashlytics = false;
  DateTime? aceitoEm;
  DateTime? atualizadoEm;

  Future<void> carregar() async {
    final uid = auth.uidAtual;
    if (uid == null) return;
    try {
      final c = await repo.carregar(uid);
      if (c != null) {
        aceitePolitica = c.versaoPolitica == ConsentimentoRepositorio.versaoPoliticaAtual;
        analytics = c.analytics;
        crashlytics = c.crashlytics;
        aceitoEm = c.aceitoEm;
        atualizadoEm = c.atualizadoEm;
      }
      estado = EstadoTela.sucesso;
    } catch (e) {
      mensagemErro = mensagemDeErro(e);
      estado = EstadoTela.erro;
    }
    notificar();
  }

  void marcarPolitica(bool v) {
    aceitePolitica = v;
    notificar();
  }

  void marcarAnalytics(bool v) {
    analytics = v;
    notificar();
  }

  void marcarCrashlytics(bool v) {
    crashlytics = v;
    notificar();
  }

  Future<Resultado> salvar() {
    if (!aceitePolitica) {
      return Future.value(const Resultado.erro('Para usar o app, leia e aceite a Política de Privacidade.'));
    }
    return acao(() async {
      final c = Consentimento(
        analytics: analytics,
        crashlytics: crashlytics,
        versaoPolitica: ConsentimentoRepositorio.versaoPoliticaAtual,
      );
      await repo.salvar(auth.uidAtual!, c);
      await obs.aplicarConsentimento(c);
      atualizadoEm = DateTime.now();
      return true;
    }, sucesso: 'Preferências de privacidade salvas');
  }

  Future<Resultado> excluirConta() => acao(() async {
        await auth.excluirMinhaConta();
        return true;
      }, sucesso: 'Conta e dados excluídos');
}
