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
- ✅ **Player Avançado HLS (compatível com IPTV real):**
  - **HTTP puro liberado** (`usesCleartextTraffic`) — a maioria das listas IPTV usa `http://`, bloqueado por padrão no Android 9+.
  - **User-Agent próprio do app** em toda reprodução (o `Dalvik` padrão do ExoPlayer é recusado por muitos servidores), com override por entrada (`#EXTVLCOPT`/atributos do EXTINF).
  - **Erros traduzidos** para linguagem humana (Source error → canal offline/UA bloqueado/link expirado, 403, 404, timeout, DRM, codec...).
  - **Painel lateral arrastável durante a reprodução**: abre arrastando da borda esquerda (ou botão ☰) com todos os canais separados por categoria + busca; troca de canal sem sair da tela cheia; fecha com X, arrastando para a esquerda ou tocando fora (sem fechamento automático).
  - **Banner informativo suspenso** abaixo dos controles: canal, grupo, programa atual (com barra de progresso e tempo restante) e próximo — aparece a cada troca de canal; com EPG carregado fica fixo na tela (fecha com X) e sem EPG some após alguns segundos.
  - **EPG XMLTV das listas** (url-tvg): botão 📅 no player baixa o guia (xml/xml.gz, parse em isolate) e mostra agora/a seguir casando por tvg-id ou nome do canal.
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

## Novidades v1.16 — Motor libmpv: buffer de 10 MINUTOS à frente

- 🛡 **SOLUÇÃO DEFINITIVA contra travamento**: substituído o ExoPlayer (video_player) pelo motor **libmpv** via `media_kit` no player de listas M3U.
- **Por quê?** O ExoPlayer tem buffer máximo de ~50 segundos. Quando a rede oscila, esse buffer esvazia em segundos → o vídeo congela obrigatoriamente.
- **libmpv** permite configurar buffer de até **600 segundos (10 minutos) à frente** da posição atual. Quedas de rede de vários minutos ficam **completamente invisíveis**.
- Configuração:
  - `demuxer-cache-duration = 600s` (10 min à frente)
  - `demuxer-max-bytes = 256 MB`
  - `demuxer-readahead-secs = 300` (5 min mínimo antes de iniciar)
  - `cache = yes` + `cache-secs = 300`
- Aceleração de hardware ativa, suporte a HLS/MPEG-TS/MP4/MKV.
- PlaybackGuard v2 mantido como camada adicional de recuperação.

## Novidades v1.15 — Playback Guard Pro: zero travamento

- 🛡 **PlaybackGuard v2** — sistema de resiliência em **4 níveis progressivos**:
  1. **<2s**: retoma o `play()` automaticamente (travamentos leves);
  2. **5s**: "nudge" — seek mínimo que reacorda o demuxer (VOD) ou volta à borda ao vivo (live);
  3. **12s**: limpa buffer e retoma;
  4. **25s**: reload completo com backoff exponencial (2s, 4s, 8s, 16s, 30s).
- 🧵 **Parse de listas M3U em isolate** — listas de 20.000+ canais não travam mais a UI durante o download/processamento.
- 📴 **Não interfere** quando o usuário pausa de propósito (distingue pausa intencional de stall).
- 📊 **Recuperação silenciosa** em erros de live (até 10 tentativas) antes de mostrar erro ao usuário.
- **Zero dependências externas** — tudo Dart puro, sem pacotes adicionais.

## Novidades v1.14 — Seção "Onde Assistir" (Watchmode)

- 🎬 **Nova seção no menu**: busque qualquer filme ou série e descubra **em quais serviços** está disponível (Netflix, Prime Video, Disney+, Globoplay…), com **link direto** para abrir.
- Metadados completos: nota, ano, duração e sinopse.
- Fontes deduplicadas por serviço e agrupadas por tipo: Assinatura / Grátis / Alugar / Comprar.
- Integração via **Watchmode API** (região BRA) com atribuição visível na tela.
- Constante da chave em `lib/services/watchmode_service.dart` → `WatchmodeConfig.apiKey`.

## Novidades v1.13 — Neumorphic refinado + foco no essencial

- ✨ **Botões físicos aprimorados**: afundam de verdade ao toque — **scale 0.96** + sombra **inset** (invertida para dentro) + gradiente côncavo. Soltou? Volta a flutuar.
- 🔤 **Ícones lineares em relevo**: traço fino (outline) com realce claro em cima e sombra escura embaixo — aparência de ícone gravado na superfície.
- 🧹 **Add-ons e Navegador removidos** — foco total na experiência IPTV: TV ao Vivo, Listas M3U, VOD, EPG, Favoritos e Player.
- Neumorphic aplicado em toda a interface restante.

## Novidades v1.12 — Neumorphic UI

- 🎨 **Design system Neumorphic próprio** (`lib/ui/neu.dart`): botões convexos/côncavos com sombras duplas, cartões flutuantes, campos de entrada com aparência física, ícones em relevo, barras de progresso e interruptores táteis — tudo em dark neumorphism roxo/teal, com variante OLED.
- Aplicado em **todas as telas**: menu principal, Configurações, ativação, Gerenciador de M3U, navegador, player, **Add-ons** (catálogo/repos com botões Instalar em relevo), **TV ao Vivo** (barra de busca côncava global) e estados vazios.

## Novidades v1.11 — Patch anti-travamento (buffer watchdog universal)

- 🔧 **Recuperação em 3 níveis para travamentos** (ao vivo **E** VOD):
  1. posição parada <6s → retoma o play sozinho;
  2. 6–20s → "nudge" (seek mínimo que reacorda o demux; live volta à borda);
  3. 20s+ → reload completo do stream.
  O watchdog monitora a posição real a cada 2s e **não interfere quando você pausa de propósito**.
- 📊 **Indicador de qualidade**: FHD / HD+ / SD detectado da resolução real do stream, exibido no player.
- 🩺 **Diagnóstico de travamento**: se o canal não conectar em 12s, o player informa a origem provável — *"a lista carregou bem, o problema é o stream/servidor deste canal"* vs *"verifique o Gerenciador de M3U"*.
- 🔆 Wakelock garantido no player de listas (tela não apaga mais durante a reprodução).
- ⬆️ chewie 1.10 + video_player 2.9.5.

## Novidades v1.10 — Teste grátis 3h + ativação manual + LEADS + fallback do navegador

- 🔐 **Licenciamento sem servidor**: o app abre na **tela de ativação** — cliente inicia **teste grátis de 3 horas** (acesso completo, contagem regressiva visível no menu). Ao terminar, o acesso é **cortado na hora** até ativar.
- 🧾 **Ativação manual por código**: o operador abre o painel admin oculto (7 toques no título "PEERATTV" + PIN), cola o **ID do aparelho** do cliente, escolhe o plano (1/3/7/30/90/180/365 dias) e gera um **código HMAC** impossível de adivinhar — validação 100% offline.
- 📇 **Gestão de LEADS**: cada aparelho registra ID + data + se iniciou teste; o painel lista e copia tudo. O botão de WhatsApp na tela de ativação já envia o ID do cliente pré-preenchido.
- 🌐 **Navegador com fallback definitivo**: se a página não renderizar em 15s (tela branca de alguns aparelhos), o app oferece **"Abrir no navegador do aparelho"** + tentar novamente — e o menu ⋮ ganhou "Abrir fora do app".
- 🔧 Constantes do operador em `lib/services/license_service.dart`: `kSupportWhatsApp` (seu número) e `kAdminPin`.

## Novidades v1.9 — Pacote C: conforto e acessibilidade

- ⚫ **Tema OLED (preto puro)** em ⚙ Configurações — economiza bateria em telas AMOLED (fundo, barras e cards em preto real).
- 🔠 **Tamanho do texto ajustável**: Pequeno / Normal / Grande / Muito grande (afeta o app inteiro).
- 🔉 **Sons de navegação (TV)**: beep sutil ao mover o foco com o controle (D-pad) — desligado por padrão.
- 👆 **Gestos no player de listas**: deslize **vertical na esquerda** = **volume**; **na direita** = **brilho** (HUD com percentual; brilho é overlay local, não mexe no sistema).

## Novidades v1.8.1 — Player estável: Ao vivo vs VOD

- 🔴 **O app agora distingue AO VIVO de conteúdo gravado (VOD)** nas listas: duração do `#EXTINF`, extensão do arquivo (`.mp4/.mkv/…`) e grupos (Filmes/Séries/Novelas…) — badge **AO VIVO** (vermelho) ou **VOD** nos cards e no player.
- 🔄 **Recuperação automática de transmissões ao vivo**: quando o buffer encosta na borda ou o stream pausa sozinho, o player volta para a borda ao vivo e retoma **sem tocar em nada**; em erros de live, recarrega até 5 vezes antes de reportar.
- 🎛 **Controles de transporte próprios e grandes** (play/pause 56px) no player de listas; barra de progresso real **apenas em VOD** (com ↺10/↻10) — no ao vivo, pill **AO VIVO** sem barra enganosa (adeus barra travada saindo da tela).
- ✅ TV ao Vivo (iptv-org) com as mesmas recuperação e semântica de live.

## Novidades v1.8 — Gerenciador M3U premium + Pacote B no player

- 📋 **Gerenciador de M3U redesenhado**:
  - affordance clara de onde está o conteúdo: **"Ver canais desta lista"** (botão + card inteiro tocável + ícone ▶) com haptics;
  - **⭐ favoritar listas** (aparecem no topo) e **data/hora de adição** em cada card;
  - ordenação **favoritas → mais recentes → mais antigas**;
  - menu por lista: **Renomear**, **Atualizar agora**, **Ver canais**, **Excluir**.
- ▶️ **Player (Pacote B)**:
  - **Double-tap** nas laterais para **∓10s** com ripple e haptics;
  - **Etapas de conexão visíveis** ("Conectando ao canal… autenticando e preparando") até o primeiro frame — fim da dúvida "travou?";
  - **EPG com sinopse**: toque no banner "Agora" para ver a descrição completa do programa (agora extraída do XMLTV);
  - painel lateral e banner mantidos (fecham só com X/arrasto).

## Novidades v1.7 — Pacote de UX (feedback tátil + skeletons + microcopy)

- 📳 **Feedback tátil central** (com toggle em ⚙ Configurações no menu): toque nos tiles, foco por D-pad, **tick ao trocar de canal**, **duplo pulso ao favoritar**, pulso grave em erros, confirmação em importações
- 💀 **Skeletons animados** (shimmer próprio, sem dependências): grid do menu e cards de canais com a forma real do conteúdo durante o carregamento
- ✨ **Entrada em cascata** dos tiles do menu + **contador animado** de canais (0 → 40.8k)
- 💬 **Microcopy que ensina**: estados vazios com ilustração e ação no lugar ("Nenhum favorito → Explorar TV ao Vivo", "Nenhuma lista M3U → Instalar add-ons", "Nenhum add-on → ir ao Catálogo")
- 🎨 **SnackBars padronizados**: sucesso (teal), erro (vermelho) e info (neutro), com ícone e haptics

## Novidades v1.6 — Ícone novo + Navegador integrado

- 🎨 **Novo ícone do app**: monograma R+V em cetim azul-petróleo com filete dourado, rosa dos ventos e gotas d'água sobre azulejo branco (adaptive icon Android em todas as densidades).
- 🌐 **Navegador integrado** (tile no menu):
  - Barra de endereço/busca com **Google, Bing, DuckDuckGo e Startpage**;
  - **Modo privado**: não grava histórico/favoritos e **apaga os cookies ao fechar** — logins (Netflix, Globoplay etc.) não permanecem no aparelho;
  - **Modo desktop** (User-Agent de desktop) para sites que exigem player completo;
  - **Histórico** (exclusão individual e total), **favoritos** com gerenciamento, atalhos de serviços de streaming (Netflix, Globoplay, YouTube/CazéTV, Prime, Disney+, Max) e atalhos de sites recentes;
  - Vídeos reproduzem na própria página (gire o aparelho para tela cheia). Conteúdo 100% do usuário — o app não redistribui nada.

## Novidades v1.1 — Menu Principal, Add-ons (estilo Kodi) e Gerenciador de M3U

- ✅ **MainMenuScreen (estilo Kodi / Android TV):**
  - Nova tela inicial com grid de "tiles" navegável por toque **e D-pad/controle remoto** (foco animado estilo Kodi).
  - Badges em tempo real: canais iptv-org carregados, listas M3U ativas e add-ons instalados.
  - Auto-refresh das listas M3U desatualizadas (> 6h) em background e sincronização add-ons ⇄ listas no arranque.
- ✅ **Motor de Add-ons estilo Kodi (Vikings / KelTec) — com suporte a `addons.xml` NATIVO do Kodi:**
  - **Fontes no formato Kodi** (igual xbmc/repo-plugins, repo-scripts, repo-resources, repo-scrapers): informe o endereço da fonte (ex.: `https://vikingskoditeam.github.io`) e o app descobre automaticamente o `addons.xml` (`/addons.xml`, `/matrix/`, `/nexus/`, `/leia/`, raw do GitHub, `.gz`).
  - **Preset Vikings oficial** no catálogo (fonte verificada: `vikingskoditeam.github.io` → `matrix/addons.xml`, 100+ add-ons BR/PT).
  - **Add-ons de repositório** (`xbmc.addon.repository`, com `<dir minversion>`): ao instalar, a fonte é registrada para navegar/instalar — como o "Instalar via repositório" do Kodi.
  - **Plugins/scripts Kodi** (Python): listados com ícone, versão, autor, descrição em pt_br, dependências e `<provides>` (vídeo/áudio).
  - **Analisador de conteúdo de add-ons** (botão 🔍 nos plugins instalados): baixa o zip do add-on testando múltiplas bases (datadir auto-referente, diretório do addons.xml e datadirs declarados — essencial em meta-repositórios como o Vikings que misturam zips próprios e externos), des-ofusca camadas comuns (`zlib+base64+reverse`, até 8 níveis) e **extrai listas reproduzíveis** — URLs `.m3u/.m3u8`, endpoints Xtream (`get.php`/`player_api`) e EPG XMLTV — oferecendo importação direta para o Gerenciador de M3U. Add-ons *scraper* puros (sem lista embutida, ex. agregadores que navegam sites) recebem um relatório honesto: esse conteúdo roda somente dentro do Kodi.
  - **Sistema de configuração estilo Kodi (`resources/settings.xml`) com formulário nativo**: lê os campos declarados do add-on (text/senha/bool/enum/labelenum, formatos v1 e v2), renderiza um formulário Flutter e **salva as credenciais do usuário no aparelho**. Com servidor/usuário/senha preenchidos, o **construtor Xtream→M3U** monta `get.php?type=m3u_plus` + `xmltv.php` (EPG) e importa a playlist completa no Gerenciador — add-ons IPTV baseados em Xtream funcionam no PeerattV **sem executar Python**, seguindo a arquitetura do Kodi com identidade visual própria.
  - Detalhes tratados: BBCode nos nomes (`[B][COLOR]...`), idiomas `pt_br`→`pt`→`en`, ícones resolvidos no datadir do mirror, gzip.
  - **Repositórios no estilo Kodi:** adicione qualquer repo por URL — aceita **manifest JSON** (formato abaixo) ou um **arquivo M3U direto** (vira add-on de lista única). Links `github.com/blob` são convertidos para `raw.githubusercontent.com` automaticamente; a instalação **valida a URL baixando o repositório** e mostra o conteúdo (add-ons) com instalação por item — sem instalação às cegas.
  - **Catálogo embutido:** presets iptv-org oficiais instaláveis em 1 toque (🇧🇷 Brasil, 🇵🇹 Portugal, Notícias, Esportes, Filmes, Infantil, Música, Documentários, Língua Portuguesa) **+ presets comunitários Vikings ⚔️ e KelTec 🛠️** (URL do repo informada por você na instalação, pois endereços comunitários mudam com frequência).
  - Instalar / Ativar / Desativar / Desinstalar / Detalhes por add-on, tudo persistido localmente.
  - Cada add-on de playlist cria e sincroniza automaticamente sua lista no Gerenciador de M3U; add-ons de EPG registram a fonte XMLTV do repositório.

  Formato de manifest aceito (`addons.json`):
  ```json
  {
    "repository": { "id": "repo-vikings", "name": "Vikings Repo", "author": "comunidade", "version": "1.0.0" },
    "addons": [
      { "id": "vikings.tv", "name": "Vikings TV", "type": "playlist", "url": "https://.../lista.m3u", "epg": "https://.../epg.xml.gz", "icon": "https://.../logo.png", "description": "Lista principal" },
      { "id": "vikings.epg", "name": "Vikings EPG", "type": "epg", "url": "https://.../epg.xml.gz" }
    ]
  }
  ```
- ✅ **Gerenciador de M3U:**
  - Adicione playlists por URL (com EPG XMLTV opcional), ative/desative, atualize, exclua — tudo com contagem de canais, status e última atualização.
  - **Parser M3U compatível Kodi:** `#EXTINF` (tvg-id, tvg-logo, group-title), `#EXTGRP`, `#EXTVLCOPT` (User-Agent/Referer), `#KODIPROP`, atributos sem aspas, EPG via `url-tvg`.
  - Cache offline dos canais por lista (resiliente a quedas), com proteção de tamanho.
  - **Navegador de canais das listas:** busca com debounce, filtro por grupos, alternância lista/grade e **player dedicado** com canal anterior/próximo, cabeçalhos HTTP da entrada e alternância de proporção.

## Tecnologias

- Flutter estável (3.24+)
- Dart com null safety
- Arquitetura em camadas (models, services, repositories, providers, utils, screens, widgets)
- `http` para chamadas API
- `shared_preferences` para favoritos, canais recentes e cache EPG
- `video_player` + `chewie` para HLS
- `provider` para gerenciamento de estado reativo
- `cached_network_image` para logos

## Estrutura

```
lib/
  main.dart
  models/
    addon.dart
    m3u_playlist.dart
    m3u_channel.dart
    channel.dart
    stream.dart
    logo.dart
    enriched_channel.dart
    epg_program.dart
    epg_guide.dart
  services/
    iptv_api_service.dart
    epg_service.dart
    m3u_parser_service.dart
    m3u_service.dart
    addon_service.dart
  repositories/
    channel_repository.dart
  providers/
    channel_provider.dart
    m3u_playlist_provider.dart
    addon_provider.dart
    favorites_provider.dart
    recent_channels_provider.dart
    epg_provider.dart
  utils/
    country_helper.dart
    category_helper.dart
  screens/
    main_menu_screen.dart
    home_screen.dart
    addons_screen.dart
    m3u_manager_screen.dart
    m3u_channel_browser_screen.dart
    m3u_player_screen.dart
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

## Licença e responsabilidade

Este projeto é um aplicativo aberto e educacional. Os streams são públicos e listados pela comunidade iptv-org. **Não hospedamos nem redistribuímos conteúdo**. O operador do aplicativo deve verificar se possui direitos para exibir cada canal em sua jurisdição.

---

Desenvolvido com Flutter 💜
