# Gella Show – Controle de vendas fiado (v1.1.0)

App Flutter (Android + Web) com Firebase: Authentication, Cloud Firestore, Crashlytics, Analytics e Performance Monitoring.

- **Funcionário:** entra com o **PIN de acesso** (o telefone dele) e vê quanto comprou, quanto pagou e o que ainda deve, picolé por picolé.
- **Administrador:** entra com e-mail/senha (com verificação de e-mail) ou com Google. Ele:
  - cadastra picolés e lança entradas de estoque;
  - lança vendas fiado e registra pagamentos por unidade;
  - edita e exclui lançamentos;
  - vê o painel e o registro de atividades.

---

## Arquitetura (MVVM em camadas)

```
lib/
├── main.dart                 Inicialização + injeção de dependências (Provider)
├── firebase_options.dart     Gerado pelo flutterfire configure
├── dominio/                  Regras de negócio puras (sem Flutter, sem Firebase)
│   ├── modelos.dart          Modelos imutáveis (Produto, Venda, Pagamento…)
│   ├── erros.dart            ErroNegocio (mensagem para o usuário)
│   └── regras/
│       ├── ciclo_venda.dart       Estados da venda e transições permitidas
│       ├── montagem_venda.dart    Venda nova/edição: preço do dia e estoque
│       ├── alocacao_pagamento.dart Pagamento por unidade (FIFO) e estorno
│       ├── validacoes.dart        Validação de formulários
│       └── indicadores.dart       Cálculos do painel
├── dados/                    Camada de dados
│   ├── repositorios.dart     CONTRATOS (classes abstratas)
│   ├── servicos/observabilidade.dart  Crashlytics/Analytics/Performance (abstrato + Firebase)
│   └── firestore/            Implementações com Firebase
│       ├── infra.dart        Conversores, tradução de erros, retentativa com backoff+jitter,
│       │                     ExecutorAtomico (transação online / lote offline)
│       ├── auth_firebase.dart
│       └── repositorios_firestore.dart
└── ui/                       Camada de interface
    ├── comum/                ViewModel base, lista paginada, componentes, estados de tela
    ├── inicio/               Portão, login, verificação de e-mail
    ├── privacidade/          Política, consentimento LGPD, configurações
    ├── admin/                Painel, vendas, pagamentos, funcionários, produtos, atividades
    └── funcionario/          Extrato do funcionário
```

**Fluxo unidirecional:**

1. A **View** chama um método da **ViewModel**.
2. A ViewModel chama o **repositório abstrato**.
3. O repositório aplica as **regras do domínio** e grava no Firestore.
4. O Firestore emite a mudança em tempo real, a ViewModel atualiza o estado e a View redesenha.

**Ninguém acima da camada de dados conhece o Firebase:** os testes trocam os repositórios por *fakes* (`test/fakes.dart`) sem alterar nenhuma tela.

---

## Instalação (primeira vez)

Veja as etapas detalhadas no histórico do projeto. O resumo:

1. Instale o Flutter, o Git, o Node.js e o Android Studio. Rode `flutter doctor`.
2. Instale as ferramentas do Firebase:
   ```
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   ```
3. Na pasta do projeto:
   ```
   flutter pub get
   flutterfire configure
   ```
   O `flutterfire configure` adiciona também o plugin do Crashlytics no Android.

## Configuração no console do Firebase

1. **Authentication → Método de login:** ative **E-mail/senha** e **Google**.
2. **Google no Android:** em Configurações do projeto → seu app Android → **Adicionar impressão digital**, coloque o **SHA-1**. Para obter o SHA-1:
   ```
   cd android
   ./gradlew signingReport
   ```
3. **Analytics:** em Configurações do projeto → **Integrações** → **Google Analytics** → Ativar. Depois rode `flutterfire configure` de novo, para a web receber o `measurementId`.
4. **Crashlytics:** no menu **Crashlytics**, clique em **Ativar**.
5. **Administrador:**
   - em Authentication → Adicionar usuário;
   - copie o UID;
   - em Firestore, crie a coleção `admins` com um documento cujo ID é esse UID e com o campo `nome`.

   O administrador precisa **confirmar o e-mail**. O app mostra essa tela, e as regras do servidor exigem a confirmação.
6. **Regras e índices:**
   ```
   firebase deploy --only firestore
   ```

## Rodar

```
flutter run -d chrome            # web
flutter run                      # Android
flutter build apk --release      # APK
flutter build web --release      # site (Vercel faz isso sozinha a cada push)
```

## Testes

| Tipo | Onde | Como rodar |
|---|---|---|
| Unidade (regras de negócio e ViewModels) | `test/unidade/` | `flutter test test/unidade` |
| Widget (telas, estados, acessibilidade) | `test/widget/` | `flutter test test/widget` |
| Integração (app inteiro com fakes) | `integration_test/` | `flutter test integration_test` (com celular/emulador conectado) |
| Regras de segurança (permitido/negado por coleção e perfil) | `testes_regras/` | `cd testes_regras`, depois `npm install` e `npm test` (precisa de **Java 11+**) |
| Carga | `carga/` | `firebase emulators:start --only firestore --project demo-gella-show` e, em outro terminal, `k6 run carga/teste_carga.js` |

Para gerar a cobertura de testes: `flutter test --coverage`. O resultado fica em `coverage/lcov.info`.

## Regras de negócio principais

- **Ciclo de vida da venda:** `aberta → parcial → quitada`.
  - O pagamento só **avança** o estado; o estorno (excluir o pagamento) só **volta**.
  - Venda com pagamento **não pode** ser editada nem excluída.
  - Essas regras ficam no domínio (`CicloVenda`) e também no servidor (`statusValido` nas regras).
- **Pagamento por unidade:** baixa nas vendas **mais antigas primeiro**.
- **Estoque:** nunca fica negativo (validado no app e nas regras). A venda baixa o estoque e a exclusão devolve.
- **Preço:** cada venda guarda o preço do dia, então mudar o preço não altera dívidas antigas.
- **Funcionário desativado:** não entra no app e não recebe vendas.

## Offline

- O Firestore guarda os dados no aparelho, com cache ilimitado.
- Sem internet, o app abre e mostra os dados salvos, com a faixa **"Sem conexão"**.
- Vendas e pagamentos feitos offline ficam numa fila, com a faixa **"aguardando envio"**, e são enviados sozinhos quando a conexão volta.

## Privacidade (LGPD)

- A política de privacidade está dentro do app.
- No primeiro acesso, o usuário precisa aceitar a política. Estatísticas e relatórios de falhas são **opcionais** e começam **desligados**.
- O consentimento fica registrado com data e hora do servidor (`consentimentos/{uid}`) e pode ser revogado em Configurações.
- O funcionário pode **excluir a conta e os dados** pelo app quando não houver dívida.

## Registro de atividades

- Coleção `atividades`. Guarda login, logout, cadastros, edições, exclusões, vendas, pagamentos, estoque e consentimento.
- Cada registro tem data e hora do servidor, usuário, ação e entidade.
- As regras impedem **qualquer** alteração ou exclusão.
- O admin consulta pelo ícone de relógio na barra superior.
