# PeerattV

PeerattV é um aplicativo de IPTV legal e moderno construído com Flutter para Android e compatível com telas grandes e Android TV.

O aplicativo consome a API pública do [iptv-org](https://github.com/iptv-org/iptv) e exibe canais disponíveis com suporte a streams HLS (.m3u8), Guia Eletrônico de Programação (EPG) automático, histórico de canais recentes, controle de proporção de vídeo e filtros avançados.

> **Aviso Legal:** Este aplicativo utiliza apenas streams públicos e autorizados listados pela API iptv-org. A responsabilidade pela verificação das licenças de conteúdo é do operador do aplicativo. Nem todos os canais do iptv-org estão liberados para redistribuição comercial. Não afirmamos que todo conteúdo é livre para uso comercial. Verifique sempre as licenças e termos de cada canal.

## Funcionalidades

- ✅ **Consumo da API pública iptv-org:**
  - `https://iptv-org.github.io/api/channels.json`
  - `https://iptv-org.github.io/api/streams.json`
  - `https://iptv-org.github.io/api/logos.json`
  - `https://iptv-org.github.io/api/guides.json`
- ✅ **Guia de Programação Automático (EPG):**
  - Identificação em tempo real do programa atual ("Ao Vivo Agora") com barra de progresso e tempo restante.
  - Prévia do próximo programa da grade ("A seguir").
  - Modal interativo com a grade completa de programação 24h por canal (Hoje e Amanhã).
  - Parser de XMLTV e gerador de grade horária dinâmica com fallback offline resiliente a quedas de servidores externos.
- ✅ **Player Avançado HLS:**
  - `video_player` + `chewie` com suporte a headers HTTP (`Referer`, `User-Agent`).
  - **Alternância de Proporção de Tela (Aspect Ratio):** 16:9 (Padrão), 4:3 (Clássico), Preencher (Zoom / Cover), Esticar e Original (Fit).
  - **Fallback Automático de Streams:** Caso o stream principal falhe, o player tenta automaticamente os streams alternativos do canal antes de emitir erro.
  - **Troca Rápida de Canal:** Carrossel de canais recentes diretamente na tela de reprodução.
- ✅ **Histórico de Assistidos Recentemente:**
  - Seção rápida na tela inicial e no player para os últimos canais assistidos (persistido em `SharedPreferences`).
- ✅ **UI/UX & Identidade Visual:**
  - Bandeiras dos países com emojis e nomes em português (ex: `🇧🇷 Brasil (BR)`).
  - Ícones e cores temáticas por categoria (`Notícias`, `Esportes`, `Filmes`, `Música`, `Infantil`, `Documentários`, etc.).
  - Barra de busca com debounce inteligente para digitação fluida.
  - Filtros por País, Categoria e "Apenas HLS".
  - Alternância de visualização entre Lista e Grade.
- ✅ **Favoritos Persistentes:**
  - Salvos localmente com `shared_preferences`.
  - Botão de favorito em 1 toque nos cards, no player e tela dedicada de favoritos.
- ✅ **Resiliência e Cache Offline:**
  - Cache local completo com timestamp.
  - Fallback automático para dados em cache quando a conexão falhar ou houver degradação em serviços externos.

## GradeCanais / RedeCanais

- A busca de GradeCanais filtra nome, categoria e descrição, ignorando acentos.
- `assets/rede_canais_catalog.json` é um snapshot somente de metadados (nome, grupo, descrição SEO, ETV e URLs oficiais); ele não contém streams nem URLs HLS.
- A reprodução usa primeiro somente um HLS com `authorizedHlsUrl` explícito. Sem essa autorização, abre o player oficial do RedeCanais dentro do aplicativo: WebView no Android e iframe embutido na versão web. Não há redirecionamento para assistir em outro player ou navegador.
- Se a fonte bloquear a embed ou a reprodução oficial falhar, o aplicativo informa a indisponibilidade em vez de simular um stream.

## Tecnologias

- Flutter estável (3.24+)
- Dart com null safety
- Arquitetura em camadas (models, services, repositories, providers, utils, screens, widgets)
- `http` para chamadas API
- `shared_preferences` para favoritos, canais recentes e cache EPG
- `video_player` + `chewie` para HLS
- `provider` para gerenciamento de estado reativo
- `cached_network_image` para logos

## Kodi isolado no Android (estrutura)

A home e a sidebar possuem o cartão **Kodi Isolado**, que abre uma tela de controle com botões para verificar o runtime, abrir o Kodi, listar/executar add-ons já instalados e parar players de vídeo. A ponte usa um canal nativo para abrir a Activity Kodi do próprio APK e JSON-RPC para as operações. O payload nativo do Kodi **ainda não está empacotado**; portanto, player e add-ons não são anunciados como funcionando até o build e os testes no dispositivo. A versão web não usa `localhost` e mantém o player atual. Consulte [docs/kodi-android.md](docs/kodi-android.md) para o passo a passo de teste, arquitetura, payload e validação obrigatória.

## Estrutura

```
lib/
  main.dart
  models/
    channel.dart
    stream.dart
    logo.dart
    enriched_channel.dart
    epg_program.dart
    epg_guide.dart
  services/
    iptv_api_service.dart
    epg_service.dart
  repositories/
    channel_repository.dart
  providers/
    channel_provider.dart
    favorites_provider.dart
    recent_channels_provider.dart
    epg_provider.dart
  utils/
    country_helper.dart
    category_helper.dart
  screens/
    home_screen.dart
    player_screen.dart
    video_player_widget.dart
    favorites_screen.dart
  widgets/
    channel_card.dart
    search_bar.dart
    loading_view.dart
    error_view.dart
    epg_widget.dart
    epg_timeline_sheet.dart
```

## Como executar

### Pré-requisitos
- Flutter SDK estável instalado (https://docs.flutter.dev/get-started/install)
- Android Studio ou Android SDK
- Dispositivo ou emulador Android

### Passos

```bash
# Clonar repositório
git clone https://github.com/HOWCKs/PeerattV.git
cd PeerattV

# Instalar dependências
flutter pub get

# Verificar ambiente
flutter doctor

# Executar análise
flutter analyze

# Executar testes
flutter test

# Rodar no dispositivo
flutter run

# Gerar APK release
flutter build apk --release
```

O APK será gerado em `build/app/outputs/flutter-apk/app-release.apk`.

## CI/CD (GitHub Actions)

Workflows em `.github/workflows/`:
- `build-apk.yml`: Compilação, análise, testes e geração do artefato APK Release.
- `deploy-web.yml`: Deploy automatizado da versão web.
- `codeql.yml`: Varredura e análise estática de segurança.
- `deploy-worker.yml`: Testes e deploy opcional do Worker Cloudflare de metadados.

## GitHub + Cloudflare Worker

O diretório `worker/` contém um Worker de somente metadados para o catálogo público do iptv-org, com cache, CORS, timeout e lista fixa de endpoints. Ele não faz proxy de vídeo nem executa scripts de páginas externas. Para ativar o acesso web pelo Worker, configure `WORKER_API_URL` e as credenciais do Cloudflare conforme `worker/README.md`. Sem essa variável, o APK e o build web mantêm o endpoint direto do iptv-org.

## Licença e responsabilidade

Este projeto é um aplicativo aberto e educacional. Os streams são públicos e listados pela comunidade iptv-org. **Não hospedamos nem redistribuímos conteúdo**. O operador do aplicativo deve verificar se possui direitos para exibir cada canal em sua jurisdição.

---

Desenvolvido com Flutter 💜
