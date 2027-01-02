# BurnTV / Kodi isolado no Android

## Estado desta implementação

Há dois caminhos de build:

- o workflow comum gera o APK do BurnTV sem o payload nativo; nesse build, `KodiBridge.start()` pode falhar com `kodi_runtime_missing`;
- o workflow dedicado **Build APK with Kodi runtime** compila o Kodi oficial na tag fixa `21.3-Omega`, integra o payload ao mesmo APK e envia `peerattv-apk-kodi-release`.

O build dedicado usa `APP_PACKAGE=com.howcks.peerattv` somente no checkout temporário do Kodi, mantém o Kodi no processo `:kodi` e entra pelo `Splash` oficial antes do player nativo. A reprodução real só é considerada validada depois dos testes em dispositivo com uma fonte autorizada. Nenhum frame, add-on ou stream é simulado; `isAvailable()` só retorna `true` depois de uma resposta real de `JSONRPC.Version`. A versão web não faz chamada para `localhost` e mantém o player atual.

## Como testar a interaction no aplicativo

1. Na home, toque no cartão **Kodi Isolado** (ou no item equivalente da sidebar em telas largas).
2. Toque em **Verificar runtime** para consultar o JSON-RPC real.
3. Toque em **Abrir Kodi** para solicitar o `Splash` do runtime no próprio APK. No build dedicado, ele descompacta os assets e abre o player nativo; no build comum, o erro `kodi_runtime_missing` é esperado.
4. Quando o runtime responder, use **Listar add-ons instalados**, toque em um add-on para enviar o comando de abertura e use **Parar player** para enviar o comando de parada.

A tela mostra o status e o código de qualquer erro real. **Logs e diagnóstico** abre a tela com eventos Flutter/Java/native, permite copiar/exportar e compartilhar o texto, e informa explicitamente a causa registrada. O overlay nativo mostra status, tempo desde a inicialização e último erro sobre a Activity Kodi.

**Listar add-ons** e **Parar player** também continuam clicáveis para testar a ponte; se o runtime estiver ausente, elas exibem o erro retornado, em vez de ficarem silenciadas. No APK comum, sem payload nativo, **Abrir Kodi** pode mostrar `kodi_runtime_missing`; isso é o resultado correto desse build, não uma reprodução simulada. No APK dedicado, a reprodução real só será considerada validada depois dos testes em dispositivo.

## Arquitetura

```text
Flutter (UI atual)
  |
  | MethodChannel: com.howcks.peerattv/kodi
  |
  +--> Android: KodiHostChannel / KodiHostLauncher
  |                 |
  |                 +--> com.howcks.peerattv.Splash no próprio APK
  |                 |     (processo isolado :kodi no payload)
  |                 |     |
  |                 |     +--> com.howcks.peerattv.Main (player nativo)
  |
  +--> KodiRpcClient (somente adaptador Android/IO)
                    |
                    +--> http://127.0.0.1:8080/jsonrpc
                          |
                          +--> Kodi JSON-RPC no runtime isolado
```

O launcher usa um `ComponentName` com o package `com.howcks.peerattv`, que foi preservado. Ele não abre o aplicativo externo `org.xbmc.kodi` e não usa uma intent implícita. No build dedicado, `Splash` e `Main` são Activities internas do próprio APK, deklaradas no processo `:kodi`; somente o `MainActivity` permanece como launcher. O nome visível é **BurnTV**, sem renomear o pacote Android.

O D-pad é tratado pelo Flutter quando a interface Flutter está em primeiro plano. Quando `Main` do Kodi está em primeiro plano, o controle remoto é recebido diretamente pela Activity nativa; o Flutter não intercepta essas teclas. O launcher Leanback aponta para o `MainActivity` do BurnTV.

## Diagnóstico persistido

`PeerattNativeDiagnostics` é carregado antes do Flutter/Kodi e instala handlers Java e nativos para `SIGSEGV`, `SIGABRT`, `SIGBUS`, `SIGILL` e `SIGFPE`. Erros Java são gravados como eventos JSON em `files/peerattv_diagnostics`; crashes nativos geram `crash-*.log` com sinal, PID/TID, endereço e backtrace best-effort quando disponível pela API do Android. O handler não engole o crash: depois de gravar o relatório, restaura a ação padrão do sinal.

O Flutter lê esses arquivos pelo MethodChannel `getDiagnostics`, deduplica pelo nome do arquivo e oferece cópia/exportação e compartilhamento na tela **Logs e diagnóstico**. A leitura não apaga os relatórios; a limpeza é uma ação explícita do usuário. A causa real do crash ainda depende desse relatório ou do logcat do dispositivo — a instrumentação não prova a causa.

## Fluxo de uso após o payload ser integrado

```dart
final bridge = KodiBridge();

await bridge.start();
// Aguarde isAvailable() tornar-se true antes de listar ou executar.
final available = await bridge.isAvailable();
if (available) {
  final addons = await bridge.listVideoAddons();
  if (addons.isNotEmpty) {
    await bridge.openAddon(addons.first.id);
  }
}

final stopped = await bridge.stopVideoPlayback();
bridge.dispose();
```

O endpoint padrão do adaptador Android é `http://127.0.0.1:8080/jsonrpc`. O servidor JSON-RPC do Kodi deve ser configurado para escutar somente em loopback; não exponha essa interface na rede.

## Operações JSON-RPC utilizadas

- `JSONRPC.Version`: verifica se o motor está respondendo;
- `Addons.GetAddons`: lista somente add-ons de vídeo instalados e habilitados;
- `Addons.ExecuteAddon`: executa um add-on depois de confirmá-lo nessa listagem;
- `Player.GetActivePlayers` e `Player.Stop`: param somente players de vídeo ativos.

Não existe neste trecho um método genérico para instalar ZIP, adicionar repositório ou reproduzir uma URL arbitrária. Add-ons já instalados continuam sendo código de terceiros: o usuário deve revisar origem, license e autorização do conteúdo antes de instalá-los.

## Payload nativo e build dedicado

O build do payload segue uma versão fixa do código oficial [`xbmc/xbmc`](https://github.com/xbmc/xbmc), não o branch móvel `master`. O workflow dedicado compila a tag `21.3-Omega` para `armeabi-v7a` (32 bits ARM) por padrão no PR e também aceita `arm64-v8a` no dispatch manual, montando um único APK com:

1. `com.howcks.peerattv.Splash` e `com.howcks.peerattv.Main`, declaradas no manifesto integrado e isoladas no processo `:kodi`;
2. bibliotecas nativas, assets, recursos e add-ons binários oficiais compatíveis com essa versão;
3. configuração do JSON-RPC em loopback, a ser confirmada em dispositivo;
4. identidade visual BurnTV no shell, preservando o package `com.howcks.peerattv`, sem abrir outro aplicativo;
5. `libpeerattv_diagnostics.so` compilada com o mesmo NDK/ABI do Kodi.

O workflow também verifica a presença de `libkodi.so`, `libpeerattv_diagnostics.so`, `libflutter.so` e `libapp.so` no ABI selecionado, valida o cabeçalho ELF de todas as libraries extraídas do APK e confere os assets Kodi/Flutter antes de enviar o artifact `peerattv-apk-kodi-release`. Ele não instala ZIPs, repositórios ou streams de terceiros. O núcleo Kodi é GPLv2; as licenses de cada add-on devem ser verificadas separadamente.

Para executar o build manualmente, abra **Actions → Build APK with Kodi runtime → Run workflow** no branch deste PR. O input `abi` aceita `armeabi-v7a` (32 bits) ou `arm64-v8a` (64 bits). Para publicar um artifact já gerado sem recompilar, informe `artifact_id` e, opcionalmente, `asset_name`. O artifact comum `peerattv-apk-release` não deve ser confundido com o artifact dedicado.

## Validação obrigatória no dispositivo

Depois que o payload for empacotado, valide em emulador ou dispositivo:

1. build APK e ausência de crashes na primeira frame do Flutter;
2. `JSONRPC.Version` respondendo pelo runtime isolado;
3. listagem de um add-on de teste conhecido;
4. execução desse add-on e reprodução real de uma fonte autorizada;
5. parada do player e retorno seguro ao shell Flutter;
6. comportamento quando o processo Kodi é encerrado;
7. abertura pelo launcher Leanback e navegação D-pad no Flutter;
8. controle remoto recebido diretamente pelo Kodi nativo em primeiro plano;
9. geração e leitura de um relatório de diagnóstico, sem afirmar a causa sem logcat;
10. instalação do APK `armeabi-v7a` em dispositivo físico e teste de playback real.

Até esses testes passarem, a existência do APK dedicado não significa **player e add-ons funcionando**; a reprodução real continua pendente de evidência em dispositivo.
