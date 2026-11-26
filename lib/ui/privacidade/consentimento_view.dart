import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comum/formato.dart';
import '../comum/view_model.dart';
import '../comum/widgets.dart';
import 'politica_view.dart';
import 'privacidade_viewmodel.dart';

/// Pedido de consentimento no primeiro acesso (ou quando a política muda).
class ConsentimentoView extends StatelessWidget {
  final Future<void> Function() aoConcluir;
  const ConsentimentoView({super.key, required this.aoConcluir});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => PrivacidadeViewModel(c.read(), c.read(), c.read())..carregar(),
        child: Scaffold(
          appBar: AppBar(title: const Text('Sua privacidade')),
          body: Consumer<PrivacidadeViewModel>(
            builder: (context, vm, _) => EstadoView(
              estado: vm.estado,
              mensagemErro: vm.mensagemErro,
              aoTentarDeNovo: vm.carregar,
              conteudo: (_) => LimiteLargura(
                largura: 640,
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  const Text(
                    'Antes de continuar, leia como a Gella Show usa os seus dados e escolha '
                    'o que você autoriza. Você pode mudar isso depois em Configurações.',
                    style: TextStyle(height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('Ler a Política de Privacidade'),
                      onPressed: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => const PoliticaView())),
                    ),
                  ),
                  const Divider(),
                  OpcoesPrivacidade(vm: vm, mostrarPolitica: true),
                  const SizedBox(height: 24),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: vm.ocupado || !vm.aceitePolitica
                        ? null
                        : () async {
                            final r = await vm.salvar();
                            if (!context.mounted) return;
                            if (mostrarResultado(context, r)) await aoConcluir();
                          },
                    child: const Text('Continuar'),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Caixas de consentimento (usadas no primeiro acesso e em Configurações).
class OpcoesPrivacidade extends StatelessWidget {
  final PrivacidadeViewModel vm;
  final bool mostrarPolitica;
  const OpcoesPrivacidade({super.key, required this.vm, this.mostrarPolitica = false});

  @override
  Widget build(BuildContext context) => Column(children: [
        if (mostrarPolitica)
          CheckboxListTile(
            key: const Key('aceite_politica'),
            value: vm.aceitePolitica,
            onChanged: (v) => vm.marcarPolitica(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Li e aceito a Política de Privacidade (obrigatório)'),
          ),
        SwitchListTile(
          value: vm.analytics,
          onChanged: vm.marcarAnalytics,
          title: const Text('Estatísticas de uso e desempenho (opcional)'),
          subtitle: const Text('Google Analytics e Performance Monitoring: quais telas são '
              'usadas e quanto tempo levam para carregar.'),
        ),
        SwitchListTile(
          value: vm.crashlytics,
          onChanged: vm.marcarCrashlytics,
          title: const Text('Relatórios de falhas (opcional)'),
          subtitle: const Text('Firebase Crashlytics: quando o app trava, envia o erro técnico '
              'para corrigirmos. Não inclui suas compras.'),
        ),
        if (vm.atualizadoEm != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Registrado em ${dataHora(vm.aceitoEm ?? vm.atualizadoEm!)}'
              '${vm.aceitoEm != null ? ' · última alteração ${dataHora(vm.atualizadoEm!)}' : ''}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
      ]);
}

/// Configurações > Privacidade (rever consentimentos e excluir a conta).
class ConfiguracoesView extends StatelessWidget {
  final bool podeExcluirConta;
  const ConfiguracoesView({super.key, required this.podeExcluirConta});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => PrivacidadeViewModel(c.read(), c.read(), c.read())..carregar(),
        child: Scaffold(
          appBar: AppBar(title: const Text('Configurações')),
          body: Consumer<PrivacidadeViewModel>(
            builder: (context, vm, _) => EstadoView(
              estado: vm.estado,
              mensagemErro: vm.mensagemErro,
              aoTentarDeNovo: vm.carregar,
              conteudo: (_) => LimiteLargura(
                largura: 640,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Semantics(
                      header: true,
                      child: Text('Privacidade', style: Theme.of(context).textTheme.titleLarge)),
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('Política de Privacidade'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const PoliticaView())),
                  ),
                  OpcoesPrivacidade(vm: vm),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: vm.ocupado
                          ? null
                          : () async {
                              final r = await vm.salvar();
                              if (context.mounted) mostrarResultado(context, r);
                            },
                      child: const Text('Salvar preferências'),
                    ),
                  ),
                  if (podeExcluirConta) ...[
                    const Divider(height: 40),
                    Semantics(
                        header: true,
                        child: Text('Minha conta', style: Theme.of(context).textTheme.titleLarge)),
                    const SizedBox(height: 8),
                    const Text('Excluir a conta apaga seu cadastro, suas compras, seus pagamentos e '
                        'seus consentimentos. Só é possível quando não há valores em aberto.'),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade800, minimumSize: const Size.fromHeight(48)),
                      icon: const Icon(Icons.delete_forever),
                      label: const Text('Excluir minha conta e meus dados'),
                      onPressed: vm.ocupado ? null : () => _excluir(context, vm),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );

  Future<void> _excluir(BuildContext context, PrivacidadeViewModel vm) async {
    final ok = await confirmar(context,
        titulo: 'Excluir conta?',
        mensagem: 'Esta ação não pode ser desfeita. Seu cadastro e todo o histórico serão apagados.',
        botao: 'Excluir definitivamente');
    if (!ok || !context.mounted) return;
    final Resultado r = await vm.excluirConta();
    if (context.mounted && mostrarResultado(context, r)) {
      Navigator.of(context).popUntil((rota) => rota.isFirst);
    }
  }
}
