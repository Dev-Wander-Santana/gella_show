import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../../dominio/regras/validacoes.dart';
import '../comum/formato.dart';
import '../comum/listas_viewmodels.dart';
import '../comum/view_model.dart';
import '../comum/widgets.dart';
import '../funcionario/extrato_view.dart';
import '../tema.dart';
import 'funcionarios_viewmodel.dart';
import 'nova_venda_view.dart';
import 'novo_pagamento_view.dart';

class FuncionariosView extends StatelessWidget {
  const FuncionariosView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => FuncionariosViewModel(c.read())..iniciar(),
        child: Consumer<FuncionariosViewModel>(
          builder: (context, vm, _) => Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: FloatingActionButton.extended(
              heroTag: 'fab_funcionarios',
              icon: const Icon(Icons.person_add),
              label: const Text('Novo funcionário'),
              onPressed: () => abrirFormFuncionario(context, aoSalvar: vm.criar),
            ),
            body: Column(children: [
              BannerConexao(doCache: vm.doCache, pendente: vm.pendente),
              Expanded(
                child: LimiteLargura(
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(children: [
                        TextField(
                          decoration: const InputDecoration(
                              labelText: 'Buscar por nome ou telefone', prefixIcon: Icon(Icons.search), isDense: true),
                          onChanged: vm.buscar,
                        ),
                        Row(children: [
                          Expanded(
                            child: Text('Total a receber: ${reais(vm.totalAReceber)}',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          const Text('Mostrar inativos'),
                          Switch(value: vm.mostrarInativos, onChanged: vm.alternarInativos),
                        ]),
                      ]),
                    ),
                    Expanded(
                      child: EstadoView(
                        estado: vm.estado,
                        mensagemErro: vm.mensagemErro,
                        aoTentarDeNovo: vm.iniciar,
                        mensagemVazio: 'Nenhum funcionário encontrado.',
                        iconeVazio: Icons.people_outline,
                        conteudo: (_) => ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                          children: [for (final f in vm.filtrados) _CartaoFuncionario(f)],
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}

class _CartaoFuncionario extends StatelessWidget {
  final Funcionario f;
  const _CartaoFuncionario(this.f);

  @override
  Widget build(BuildContext context) => Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.black12)),
        child: ListTile(
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => FuncionarioDetalheView(funcionarioId: f.id))),
          leading: CircleAvatar(
            backgroundColor: f.ativo ? const Color(0xFFFBE9E7) : Colors.black12,
            child: Text(f.nome.isEmpty ? '?' : f.nome[0].toUpperCase(),
                style: const TextStyle(color: corMarca, fontWeight: FontWeight.w700)),
          ),
          title: Text(f.ativo ? f.nome : '${f.nome} (inativo)'),
          subtitle: Text(telefoneFormatado(f.telefone)),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(reais(f.saldoCentavos),
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: f.saldoCentavos > 0 ? corMarca : corSucesso)),
              Text('${f.unidadesPendentes} un', style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ],
          ),
        ),
      );
}

/// Formulário de funcionário. [aoSalvar] vem da ViewModel de quem abriu.
Future<void> abrirFormFuncionario(BuildContext context,
    {Funcionario? funcionario, required Future<Resultado> Function(String nome, String telefone) aoSalvar}) {
  final nome = TextEditingController(text: funcionario?.nome ?? '');
  final tel = TextEditingController(text: funcionario?.telefone ?? '');
  final chave = GlobalKey<FormState>();
  var salvando = false;

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(funcionario == null ? 'Novo funcionário' : 'Editar funcionário'),
        content: SizedBox(
          width: 400,
          child: Form(
            key: chave,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: nome,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nome'),
                validator: Validacoes.nome,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: tel,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
                decoration: const InputDecoration(
                  labelText: 'Telefone com DDD',
                  hintText: '11912345678',
                  helperText: 'Este número é o PIN de acesso do funcionário.',
                ),
                validator: Validacoes.telefone,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: salvando
                ? null
                : () async {
                    if (!chave.currentState!.validate()) return;
                    setLocal(() => salvando = true);
                    final r = await aoSalvar(nome.text, tel.text);
                    if (!ctx.mounted) return;
                    setLocal(() => salvando = false);
                    if (mostrarResultado(ctx, r)) Navigator.pop(ctx);
                  },
            child: salvando
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}

class FuncionarioDetalheView extends StatelessWidget {
  final String funcionarioId;
  const FuncionarioDetalheView({super.key, required this.funcionarioId});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => FuncionarioViewModel(c.read(), funcionarioId)..iniciar(),
        child: Consumer<FuncionarioViewModel>(builder: (context, vm, _) {
          final f = vm.funcionario;
          return Scaffold(
            appBar: AppBar(
              title: Text(f?.nome ?? 'Funcionário'),
              actions: [
                if (f != null) ...[
                  IconButton(
                    tooltip: 'Editar funcionário',
                    icon: const Icon(Icons.edit),
                    onPressed: () => abrirFormFuncionario(context, funcionario: f, aoSalvar: vm.editar),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Mais opções',
                    onSelected: (_) async {
                      final ok = await confirmar(
                        context,
                        titulo: f.ativo ? 'Desativar funcionário?' : 'Reativar funcionário?',
                        mensagem: f.ativo
                            ? '${f.nome} não vai mais conseguir entrar nem receber vendas. '
                                'O histórico e a dívida continuam guardados.'
                            : '${f.nome} volta a poder entrar com o PIN de acesso.',
                      );
                      if (ok && context.mounted) mostrarResultado(context, await vm.alterarAtivo());
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'ativo', child: Text(f.ativo ? 'Desativar' : 'Reativar')),
                    ],
                  ),
                ],
              ],
            ),
            body: EstadoView(
              estado: vm.estado,
              mensagemErro: vm.mensagemErro,
              aoTentarDeNovo: vm.iniciar,
              mensagemVazio: 'Funcionário não encontrado.',
              conteudo: (_) => LimiteLargura(
                largura: 900,
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('PIN de acesso: ${telefoneFormatado(f!.telefone)}',
                          style: const TextStyle(color: Colors.black54)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.add_shopping_cart),
                          label: const Text('Nova venda'),
                          onPressed: f.ativo
                              ? () => Navigator.push(context,
                                  MaterialPageRoute(builder: (_) => NovaVendaView(funcionarioId: f.id)))
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Pagamento'),
                          onPressed: f.saldoCentavos > 0
                              ? () => Navigator.push(context,
                                  MaterialPageRoute(builder: (_) => NovoPagamentoView(funcionarioId: f.id)))
                              : null,
                        ),
                      ),
                    ]),
                  ),
                  Expanded(child: ExtratoView(funcionarioId: f.id, modoAdmin: true)),
                ]),
              ),
            ),
          );
        }),
      );
}
