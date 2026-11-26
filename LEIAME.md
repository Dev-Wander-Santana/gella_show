# Gella Show – Controle de vendas fiado

App Flutter (Android + Web) com Firebase (Authentication + Firestore).

- **Funcionário**: entra com o **PIN de acesso** (que é o telefone dele) e vê quanto já comprou, quanto já pagou e o que ainda deve, picolé por picolé.
- **Admin**: cadastra picolés e estoque, lança vendas fiado, registra pagamentos por unidade, edita/exclui lançamentos e acompanha o painel com gráficos.

---

## 1. Instalar as ferramentas (uma vez só)

1. Flutter: https://docs.flutter.dev/get-started/install
2. Node.js (para o Firebase CLI): https://nodejs.org
3. No terminal:
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   ```

## 2. Criar o projeto no Firebase

1. Acesse https://console.firebase.google.com e clique em **Adicionar projeto** (ex.: `gella-show`). O plano gratuito (Spark) é suficiente.
2. **Authentication → Começar → Método de login → E-mail/senha → Ativar.**
3. **Firestore Database → Criar banco de dados** → modo produção → região `southamerica-east1 (São Paulo)`.

## 3. Preparar o projeto Flutter

Dentro desta pasta:

```bash
# gera as pastas android/ e web/ (não apaga o código que já está em lib/)
flutter create . --org br.com.gellashow --project-name gella_show --platforms android,web

flutter pub get

# conecta ao seu projeto Firebase (escolha android e web);
# isso substitui lib/firebase_options.dart
flutterfire configure

# ícone do app (coração da logo)
dart run flutter_launcher_icons
```

Ajustes manuais depois do `flutter create`:

- `android/app/build.gradle` (ou `build.gradle.kts`): em `defaultConfig`, use `minSdk = 23` (exigência do Firebase Auth).
- `android/app/src/main/AndroidManifest.xml`: troque `android:label="gella_show"` por `android:label="Gella Show"`.
- `web/index.html` e `web/manifest.json`: troque o título `gella_show` por `Gella Show`.

> Se o `flutter pub get` reclamar de versão de algum pacote, rode:
> `flutter pub upgrade --major-versions`

## 4. Publicar as regras de segurança

```bash
firebase use --add          # escolha o projeto gella-show
firebase deploy --only firestore:rules
```

(Ou copie o conteúdo de `firestore.rules` em **Firestore → Regras** no console e clique em Publicar.)

## 5. Criar o administrador

1. Console → **Authentication → Usuários → Adicionar usuário**: coloque o e-mail e a senha do admin.
2. Copie o **UID** do usuário criado.
3. Console → **Firestore → Iniciar coleção** com o nome `admins`. **ID do documento = o UID copiado**, com um campo `nome` (string) com o nome da dona.

Pronto: ao entrar como administrador pela primeira vez, o app cadastra sozinho os 11 produtos do cardápio (com estoque zero).

## 6. Rodar e publicar

```bash
flutter run -d chrome            # testar na web
flutter run                      # testar no celular Android conectado

flutter build apk --release      # gera build/app/outputs/flutter-apk/app-release.apk
flutter build web --release
firebase deploy --only hosting   # publica em https://SEU-PROJETO.web.app
```

O APK pode ser enviado pelo WhatsApp para os funcionários instalarem. Para o dashboard, a versão web abre em qualquer computador.

---

## Como usar (admin)

1. **Produtos → Entrada**: lance os picolés que chegaram. A saída é automática a cada venda.
2. **Funcionários → Novo funcionário**: nome + telefone. O telefone vira o PIN de acesso.
3. **Vendas → Nova venda**: escolha o funcionário e as quantidades. O app não deixa vender mais do que tem no estoque.
4. **Pagamentos → Registrar pagamento**: escolha o funcionário e quantas unidades de cada produto ele está pagando. A baixa começa pelas compras mais antigas.
5. **Corrigir erros**: toque numa venda ou num pagamento para editar ou excluir.
   - Excluir uma venda devolve os picolés ao estoque.
   - Venda com pagamento não pode ser editada nem excluída. Exclua o pagamento primeiro.
   - Excluir um pagamento faz as unidades voltarem a ficar devidas.
6. **Produtos → Ajustar estoque**: depois de uma contagem, coloca o número real.
7. **Mudar preço**: vale só para as próximas vendas. As dívidas antigas mantêm o preço do dia.

## Como funciona por dentro

| Coleção | O que guarda |
|---|---|
| `admins/{uid}` | quem é administrador |
| `acessos/{telefone}` | liga o PIN de acesso à conta do funcionário |
| `funcionarios/{uid}` | nome, telefone e totais (comprado, pago, saldo, unidades pendentes) |
| `produtos/{id}` | nome, categoria, preço (em centavos), estoque |
| `vendas/{id}` | itens com quantidade, preço do dia e quantidade já paga |
| `pagamentos/{id}` | quais unidades de quais vendas foram pagas |
| `movimentacoes_estoque/{id}` | histórico de entradas, vendas, estornos e ajustes |

- Valores em **centavos** (número inteiro) para não ter erro de arredondamento.
- Toda venda e todo pagamento são gravados numa **transação**: estoque, venda e conta do funcionário mudam juntos ou não mudam.
- Cada funcionário tem uma conta interna no Firebase Auth (e-mail `f...@gellashow.app`, senha derivada do telefone). Ninguém precisa saber disso: ele só digita o PIN.

### Sobre a segurança do PIN

Como combinado, o PIN de acesso é o telefone. Quem souber o telefone de um colega consegue ver a conta dele. As regras do banco garantem que cada funcionário só enxerga os próprios dados e que ninguém consegue listar os telefones cadastrados. Se um dia quiserem mais segurança, dá para trocar por um PIN próprio de 6 dígitos sem mudar o resto do app.
