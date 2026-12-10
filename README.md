<div align="center">

<img src="./assets/images/mascote.png" alt="Mascote do Acolle" width="140"/>

# Acolle

### Segurança digital acessível para pessoas idosas

[![Flutter](https://img.shields.io/badge/Flutter-stable-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Kotlin](https://img.shields.io/badge/Kotlin-Android%20nativo-7F52FF?logo=kotlin&logoColor=white)](https://kotlinlang.org)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%2B%20Firestore-FFCA28?logo=firebase&logoColor=white)](https://firebase.google.com)
[![Cloudflare Workers](https://img.shields.io/badge/Cloudflare-Workers-F38020?logo=cloudflare&logoColor=white)](https://workers.cloudflare.com)
[![Plataforma](https://img.shields.io/badge/plataforma-Android-3DDC84?logo=android&logoColor=white)](#limitações-conhecidas)
[![Status](https://img.shields.io/badge/status-em%20desenvolvimento-yellow)](#status-do-projeto)

</div>

---

## Sobre o projeto

**Acolle** é um aplicativo Android desenvolvido em **Flutter** com módulos nativos em **Kotlin**, criado como **Trabalho de Conclusão de Curso (TCC)** do curso Técnico em Desenvolvimento de Sistemas (Etec de Itaquaquecetuba).

O objetivo é oferecer **auxílio digital a pessoas idosas**, com foco na **prevenção de golpes** por mensagens, links e ligações, e no apoio à rotina (medicamentos, compromissos e contatos de confiança). Toda a interface segue princípios de **acessibilidade e simplicidade**.

---

## Contextualização do problema

Pessoas idosas estão entre as principais vítimas de golpes digitais: ligações fraudulentas, phishing, links maliciosos e falsos contatos de familiares ou instituições financeiras. Aplicativos convencionais costumam ser complexos e pouco intuitivos para esse público, o que aumenta a vulnerabilidade e reduz a autonomia.

O Acolle foi pensado **desde o início** para esse público, e não adaptado depois.

---

## Objetivo

Tornar o ambiente digital mais seguro e acessível para pessoas idosas, com uma interface simples e humanizada, capaz de ajudar a identificar e prevenir golpes no dia a dia.

## Público-alvo

Pessoas com **70 anos ou mais**, considerando:

- baixa familiaridade com tecnologia;
- dificuldade de leitura de textos pequenos;
- necessidade de navegação simples e direta;
- preferência por linguagem clara e objetiva;
- exposição a golpes por ligação, SMS e aplicativos de mensagem.

---

## Principais funcionalidades

**Proteção contra golpes**
- Análise de mensagens e links (digitados, colados ou falados), com histórico de verificações.
- Avisos automáticos sobre mensagens suspeitas recebidas por WhatsApp e SMS, com versão pública da notificação na tela bloqueada.
- Identificação de chamadas e consulta de reputação de números, incluindo aviso falado quando uma chamada de voz ou vídeo do WhatsApp é suspeita.
- Botão flutuante de proteção rápida e leitura do texto da tela (OCR no aparelho), mediante autorização do usuário.
- Histórico de chamadas verificadas.

**Rotina e cuidado**
- Lembretes de medicamentos com alarme local e opção "sob demanda" (sem alarme).
- Agenda de compromissos (consultas, contas, aniversários e outros), com alarmes e leitura em voz alta.
- Tela "Pedir ajuda": ligar para um contato de confiança (abre o discador para o usuário confirmar).
- Contatos de emergência, cadastrados manualmente ou escolhidos da agenda do Android, com chamada pelo discador e mensagem pronta pelo WhatsApp.

**Acessibilidade e conta**
- Tutorial de 15 passos, dicas de segurança, ajuste do tamanho da letra e alto contraste.
- Cadastro, login, recuperação de senha, edição de perfil e exclusão de conta com confirmação de senha.

---

## Arquitetura

```
┌──────────────────────────── Aparelho Android ────────────────────────────┐
│  Flutter (Dart)  ── MethodChannel / EventChannel ──  Kotlin nativo        │
│  telas, serviços                                      CallScreeningService │
│  alarmes (alarm)                                      NotificationListener │
│  Firebase SDK                                         Overlay / MediaProj. │
│                                                       ML Kit (OCR local)  │
└───────────┬───────────────────────────────────────────────┬───────────────┘
            │                                               │
   Firebase Auth + Firestore                    Cloudflare Workers (HTTPS)
   (usuários, histórico, remédios,              ├─ /analisar  → análise por IA
    contatos, números suspeitos)                └─ /verificar → reputação de número
                                                      │
                                                 OpenSpam (denúncias)
```

**Decisões de projeto**

- **Sanitização:** antes de enviar texto à IA, o app mascara CPF, cartões, e-mails e códigos.
- **Resposta rápida a chamadas:** a ligação é liberada de imediato; a verificação do número é informativa e assíncrona.
- **Workers como intermediários:** mantêm chaves de terceiros fora do aplicativo e oferecem cache (24 h) e limite de requisições.

---

## Estrutura de pastas

```
acolle/
├── android/                 # Projeto Android e código nativo (Kotlin)
│   └── app/src/main/kotlin/com/example/acolle1/
├── assets/                  # Imagens, fontes (Inter) e som de alarme
├── cloudflare-worker/       # Worker de consulta de reputação de números
│   ├── src/index.js
│   └── test/
├── docs/                    # Revisão e roteiro de teste dos alertas
├── lib/
│   ├── main.dart            # Ponto de entrada
│   ├── services/            # Regras de negócio e integrações
│   ├── shared/              # Design system e componentes reutilizáveis
│   └── telas/               # Telas do aplicativo
├── test/                    # Testes automatizados (Dart)
├── firestore.rules          # Regras de segurança do Firestore
├── firestore.indexes.json   # Índices do Firestore
└── pubspec.yaml
```

---

## Tecnologias

| Camada | Tecnologia |
|---|---|
| Aplicativo | [Flutter](https://flutter.dev) / [Dart](https://dart.dev) |
| Recursos nativos | Kotlin, APIs do Android (chamadas, notificações, overlay, MediaProjection) |
| OCR | Google ML Kit (Text Recognition, processamento no aparelho) |
| Autenticação e dados | Firebase Auth e Cloud Firestore |
| Alarmes | Pacote `alarm` |
| Voz | `speech_to_text` (ditado) e `flutter_tts` (leitura de compromissos); TTS do Android nos avisos de chamada |
| Backend leve | Cloudflare Workers |
| Reputação de números | [OpenSpam](https://openspam.es) |

---

## Como instalar

### Pré-requisitos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) compatível com o SDK Dart definido no `pubspec.yaml` (`^3.12.1`);
- Android Studio ou VS Code;
- Aparelho Android (recomendado) ou emulador. Os recursos de chamadas, notificações e overlay exigem aparelho real.

### Passo a passo

```bash
git clone https://github.com/ACOLLE-CORP/acolle-app.git
cd acolle-app
flutter pub get
```

> O projeto usa Firebase. Para rodar com suas próprias credenciais, crie um projeto no [Firebase Console](https://console.firebase.google.com/), registre o app Android e coloque o `google-services.json` em `android/app/`. Atualize também `lib/firebase_options.dart` (FlutterFire CLI).

### Regras do Firestore

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

### Worker de reputação (opcional)

```bash
cd cloudflare-worker
npm install
npx wrangler secret put OPENSPAM_API_KEY
npx wrangler deploy
```

---

## Como executar

```bash
flutter devices
flutter run
```

**Build de depuração:** `flutter build apk --debug`

**Build de distribuição:** crie `android/key.properties` (não versionar):

```properties
storeFile=caminho/para/acolle-upload.jks
storePassword=SENHA_DA_LOJA
keyAlias=acolle
keyPassword=SENHA_DA_CHAVE
```

```bash
flutter build appbundle --release
```

Sem `key.properties`, a variante release é gerada **sem assinatura**.

**Identificador do aplicativo:** o Firebase atual está registrado como `com.example.acolle1`. Para publicar com outro identificador, registre-o no mesmo projeto Firebase, baixe o novo `google-services.json`, defina `acolleApplicationId` (por exemplo, `ORG_GRADLE_PROJECT_acolleApplicationId`) e atualize `lib/firebase_options.dart` e `firebase.json`.

### Permissões solicitadas

| Permissão / acesso | Finalidade |
|---|---|
| Notificações e acesso às notificações | Alertas do Acolle; análise de mensagens do WhatsApp e SMS |
| Exibir sobre outros apps | Botão flutuante e aviso durante chamadas |
| Telefone | Identificação de chamadas recebidas |
| Papel de identificação de chamadas | Permite que o Acolle receba e analise chamadas recebidas (Android 10+) |
| Contatos | Não alertar sobre números já salvos; escolher contatos de emergência |
| Microfone | Comandos e ditado por voz |
| Alarmes exatos | Lembretes de medicamentos e compromissos |
| Captura de tela (sob demanda) | Ler o texto da tela para análise |

Todas as permissões sensíveis são explicadas ao usuário e concedidas por ele.

---

## Testes

```bash
flutter analyze
flutter test
```

Os testes cobrem serviços de compromissos, notificações, emergência, identificação de chamadas, verificação de links, avisos de mensagens, tutorial e fluxos de primeiro acesso. No Android há testes unitários em Kotlin (`android/app/src/test`) e, no Worker, testes em `cloudflare-worker/test`. O roteiro de teste manual dos alertas está em [`docs/TESTE_ALERTAS_MENSAGENS.md`](docs/TESTE_ALERTAS_MENSAGENS.md).

---

## Privacidade e segurança

- Cada documento do Firestore pertence a um usuário e só é acessível por ele (`firestore.rules`).
- Textos enviados à IA passam por sanitização (CPF, cartão, e-mail e códigos).
- O OCR da tela é feito **no aparelho**.
- A exclusão de conta remove perfil, histórico, lembretes e contatos, após confirmação de senha.
- Para consultar a reputação, o número de telefone é enviado ao Worker e à base OpenSpam. O histórico de chamadas e verificações é salvo na conta do usuário.

---

## Limitações conhecidas

- **Somente Android.** Identificação de chamadas, leitura de notificações e sobreposição dependem de APIs que o iOS não oferece.
- **Cobertura de mensagens:** WhatsApp, WhatsApp Business, Mensagens do Google e SMS padrão. Outros aplicativos de SMS ainda não são monitorados.
- **Análise de probabilidade** O Acolle não consegue garantir que uma mensagem, link ou número seja ou não um golpe: ele apenas avalia a **probabilidade de risco** a partir de sinais comuns de fraude (urgência, pedido de código ou Pix, acesso remoto, reputação do número).
- **Depende de serviços externos** (IA e OpenSpam) para a análise completa; sem internet, só a triagem local e a lista de números em cache funcionam.
- Imagens e áudios recebidos não são analisados automaticamente.

---

## Roadmap

- Autenticação nos Workers (Firebase App Check) e regras do Firestore com validação de campos.
- Renovação de lembretes em segundo plano.
- Verificação de e-mail no cadastro.
- Suporte a mais aplicativos de mensagem.
- Calibração da detecção com conjunto de mensagens rotuladas.
- Teste de usabilidade com o público-alvo e modo familiar (cuidador).

---

## Como contribuir

1. Faça um **fork** do projeto;
2. Crie uma branch (`git checkout -b feature/minha-feature`);
3. Commit (`git commit -m 'feat: adiciona minha feature'`);
4. Push (`git push origin feature/minha-feature`);
5. Abra um **Pull Request**.

---

## Status do projeto

Entregue como TCC.

---

## Equipe

| Nome | GitHub |
|------|--------|
| Beatriz Carvalho da Silva | [@Zirtaeb24](https://github.com/Zirtaeb24) |
| Daniel Lucas Silva Paz | [@Danifff6](https://github.com/Danifff6) |
| Gabriel Henrique Xavier Oliveira | [@Hznq](https://github.com/Hznq) |
| Guilherme da Silva Moreira | [@guilhermemoreira23](https://github.com/guilhermemoreira23) |
| Kevin de Souza Novais | [@Kevin20ds](https://github.com/Kevin20ds) |

---

## Licença

Projeto desenvolvido para fins acadêmicos como Trabalho de Conclusão de Curso. Todos os direitos reservados aos autores.

---

<div align="center">

Feito com 💜 pensando em quem mais precisa de cuidado no ambiente digital.

</div>