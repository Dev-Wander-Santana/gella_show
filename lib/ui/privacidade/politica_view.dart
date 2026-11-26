import 'package:flutter/material.dart';

import '../../dados/repositorios.dart';
import '../comum/widgets.dart';

/// Política de Privacidade exibida dentro do app (LGPD, art. 9º).
class PoliticaView extends StatelessWidget {
  const PoliticaView({super.key});

  static const _secoes = [
    (
      'Quem trata os dados',
      'Gella Show Picolés e Sorvetes ("Gella Show") é a controladora dos dados tratados neste '
          'aplicativo. Dúvidas e pedidos sobre seus dados podem ser feitos diretamente ao '
          'administrador da Gella Show.'
    ),
    (
      'Quais dados coletamos',
      'Funcionários: nome, telefone (usado como PIN de acesso), compras feitas a prazo e '
          'pagamentos. Administrador: nome e e-mail. Registro de atividades: data e hora, '
          'identificador do usuário e a ação realizada (ex.: login, venda registrada). '
          'Não coletamos localização, fotos, contatos nem dados bancários.'
    ),
    (
      'Para que usamos',
      'Para controlar as vendas a prazo e mostrar a cada funcionário quanto comprou, quanto '
          'pagou e quanto deve (execução de contrato, art. 7º, V). O registro de atividades '
          'serve para segurança e auditoria (legítimo interesse, art. 7º, IX).'
    ),
    (
      'Coletas opcionais (só com o seu consentimento)',
      'Estatísticas de uso e desempenho (Google Analytics e Firebase Performance Monitoring) '
          'e relatórios de falhas (Firebase Crashlytics). Ajudam a melhorar o app. Ficam '
          'desligados até você marcar, e podem ser desligados a qualquer momento em '
          'Configurações > Privacidade.'
    ),
    (
      'Onde os dados ficam',
      'No Google Firebase. O banco de dados fica em São Paulo (southamerica-east1). Os '
          'serviços opcionais de estatísticas e falhas podem processar dados fora do Brasil, '
          'nos servidores do Google, conforme as garantias do art. 33 da LGPD.'
    ),
    (
      'Por quanto tempo',
      'Enquanto você trabalhar com a Gella Show e houver valores em aberto. Registros de '
          'compras podem ser mantidos pelo prazo exigido para cumprimento de obrigações legais '
          '(art. 16, I). O registro de atividades é mantido para auditoria.'
    ),
    (
      'Seus direitos',
      'Você pode ver seus dados no próprio app, corrigir (pedindo ao administrador), revogar '
          'consentimentos em Configurações e excluir sua conta e seus dados pelo app (quando não '
          'houver valores em aberto). Também pode reclamar à ANPD.'
    ),
    (
      'Segurança',
      'Acesso por login, regras de segurança no servidor que impedem um funcionário de ver '
          'dados de outro, conexão criptografada e registro de atividades que não pode ser '
          'alterado.'
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Política de Privacidade')),
        body: LimiteLargura(
          largura: 760,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Versão ${ConsentimentoRepositorio.versaoPoliticaAtual}',
                  style: const TextStyle(color: Colors.black54)),
              for (final (titulo, texto) in _secoes) ...[
                const SizedBox(height: 20),
                Semantics(
                    header: true,
                    child: Text(titulo, style: Theme.of(context).textTheme.titleMedium)),
                const SizedBox(height: 6),
                Text(texto, style: const TextStyle(height: 1.4)),
              ],
            ],
          ),
        ),
      );
}
