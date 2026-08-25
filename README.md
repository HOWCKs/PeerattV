# PeerattV

PeerattV é um MVP de IPTV legal construído com Flutter, inicialmente para Android, com possibilidade futura de compatibilidade com Android TV.

O aplicativo consome a API pública do [iptv-org](https://github.com/iptv-org/iptv) e exibe canais disponíveis com suporte a streams HLS (.m3u8).

> **Aviso Legal:** Este aplicativo utiliza apenas streams públicos e autorizados listados pela API iptv-org. A responsabilidade pela verificação das licenças de conteúdo é do operador do aplicativo. Nem todos os canais do iptv-org estão liberados para redistribuição comercial. Não afirmamos que todo conteúdo é livre para uso comercial. Verifique sempre as licenças e termos de cada canal.

## Funcionalidades do MVP

- ✅ Consumo da API pública iptv-org:
  - `https://iptv-org.github.io/api/channels.json`
  - `https://iptv-org.github.io/api/streams.json`
  - `https://iptv-org.github.io/api/logos.json`
  - `https://iptv-org.github.io/iptv/index.m3u` (fallback opcional)
- ✅ Exibição de canais disponíveis com logo, nome e país
- ✅ Pesquisa por nome
- ✅ Filtro por país e categoria
- ✅ Abertura de streams compatíveis com HLS .m3u8
- ✅ Tela de reprodução com `video_player` + `chewie`
- ✅ Favoritos persistentes com `shared_preferences`
- ✅ Mensagens amigáveis quando stream indisponível
- ✅ Interface moderna, simples, responsiva com tema escuro apropriado para TV
- ✅ Tratamento de erro: timeout, estado de carregamento, estado vazio, botão tentar novamente, cache local

## Tecnologias

- Flutter estável (3.24+)
- Dart com null safety
- Arquitetura organizada por camadas (models, services, repositories, providers, screens, widgets)
- `http` para chamadas API
- `shared_preferences` para favoritos e cache
- `video_player` + `chewie` para HLS
- `provider` para gerenciamento de estado
- `cached_network_image` para logos

## Estrutura

```
lib/
  main.dart
  models/
    channel.dart
    stream.dart
    logo.dart
    enriched_channel.dart
  services/
    iptv_api_service.dart
  repositories/
    channel_repository.dart
  providers/
    channel_provider.dart
    favorites_provider.dart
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

## Permissões Android

O `AndroidManifest.xml` inclui:

```xml
<uses-permission android:name="android.permission.INTERNET" />
```

Necessária para acessar a API e reproduzir streams.

## GitHub Actions

Workflow em `.github/workflows/build-apk.yml`:

- Executa em push na branch `main`
- Permite execução manual com `workflow_dispatch`
- Instala Flutter
- `flutter pub get`
- `flutter analyze`
- `flutter test`
- Gera APK de release
- Publica APK como artefato

## Tratamento de API instável

A API iptv-org é tratada como fonte externa instável:

- Timeout de 15 segundos
- Tratamento de erro com `ApiException`
- Estados de carregamento, vazio e erro
- Botão para tentar novamente
- Cache local via `shared_preferences` (canais, streams, logos + timestamp)
- Fallback para cache quando rede falha

## Player HLS

- Usa `video_player` com `VideoPlayerController.networkUrl`
- Suporte a headers `Referer` e `User-Agent` quando fornecidos pela API
- `chewie` para controles, fullscreen, progresso
- Mensagens amigáveis:
  - Stream indisponível
  - Bufferizando
  - Erro de reprodução com retry
  - Lista de streams alternativos por canal

## Favoritos

- Salvos localmente com `shared_preferences`
- Toggle na lista e na tela de player
- Tela dedicada de favoritos
- Opção para limpar todos

## Tema

- Tema escuro (`Brightness.dark`) com `ColorScheme.fromSeed(seedColor: deepPurple)`
- `scaffoldBackgroundColor: #121212`
- Cards `#1E1E1E`
- Apropriado para televisão e uso noturno

## Testes

```bash
flutter test --reporter=expanded
```

Cobertura:

- `Channel`, `ChannelStream`, `ChannelLogo`, `EnrichedChannel` models
- `IptvApiService` com mock HTTP client
- `FavoritesProvider` com `SharedPreferences.setMockInitialValues`
- `ChannelProvider` filtros
- Widget smoke test

## Próximos passos (fora do MVP)

- Suporte Android TV com foco D-pad
- EPG (guia de programação) via `https://iptv-org.github.io/api/guides.json`
- Categorias dinâmicas com ícones
- Player com seleção de qualidade e áudio
- Cache de imagens mais agressivo
- Busca por idioma
- Modo offline com m3u local

## Licença e responsabilidade

Este projeto é um MVP educacional. Os streams são públicos e listados pela comunidade iptv-org. **Não hospedamos nem redistribuímos conteúdo**. O operador do aplicativo deve verificar se possui direitos para exibir cada canal em sua jurisdição. Não use para fins comerciais sem verificar licenças.

Não há servidores privados, credenciais ou links do UniTV. Não há engenharia reversa.

## Contribuição

Pull requests são bem-vindos. Mantenha o foco em streams legais e código limpo.

---

Desenvolvido com Flutter 💜
