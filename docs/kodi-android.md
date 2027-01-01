# Kodi isolado no Android

## Estado desta implementação

Esta alteração cria a **estrutura de integração**, não o binário do Kodi e não uma reprodução validada. O payload nativo oficial do Kodi ainda precisa ser compilado e integrado ao APK em um build dedicado. Enquanto isso:

- `KodiBridge.start()` pode falhar com `kodi_runtime_missing`;
- `isAvailable()` só retorna `true` depois de uma resposta real de `JSONRPC.Version`;
- nenhum frame, add-on ou stream é simulado;
- a versão web não faz chamada para `localhost` e mantém o player atual.

## Como testar a interaction no aplicativo

1. Na home, toque no cartão **Kodi Isolado** (ou no item equivalente da sidebar em telas largas).
2. Toque em **Verificar runtime** para consultar o JSON-RPC real.
3. Toque em **Abrir Kodi** para solicitar a Activity do runtime no próprio APK.
4. Quando o runtime responder, use **Listar add-ons instalados**, toque em um add-on para enviar o comando de abertura e use **Parar player** para enviar o comando de parada.

A tela mostra o status e o código de qualquer erro real. **Listar add-ons** e **Parar player** também continuam clicáveis para testar a ponte; se o runtime estiver ausente, elas exibem o erro retornado, em vez de ficarem silenciadas. Como o payload nativo ainda não está empacotado, **Abrir Kodi** pode mostrar `kodi_runtime_missing`; isso é o resultado correto dessa versão, não uma reprodução simulada. A reprodução real só será possível depois da integração e validação do payload.

## Arquitetura

```text
Flutter (UI atual)
  |
  | MethodChannel: com.howcks.peerattv/kodi
  |
  +--> Android: KodiHostChannel / KodiHostLauncher
  |                 |
  |                 +--> org.xbmc.kodi.Main no próprio APK
  |                 |     (processo isolado :kodi no payload)
  |
  +--> KodiRpcClient (somente adaptador Android/IO)
                    |
                    +--> http://127.0.0.1:8080/jsonrpc
                          |
                          +--> Kodi JSON-RPC no runtime isolado
```

O launcher usa um `ComponentName` com o package do PeerattV. Ele não abre o aplicativo externo `org.xbmc.kodi` e não usa uma intent implícita. A Activity Kodi precisa existir no manifesto integrado do APK e no processo `:kodi` para isolamento real.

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

## Payload nativo necessário

O build do payload precisa seguir uma versão fixa do código oficial [`xbmc/xbmc`](https://github.com/xbmc/xbmc), não o branch móvel `master`. O payload precisa conter:

1. Activity `org.xbmc.kodi.Main`, declarada no manifesto integrado e isolada no processo `:kodi`;
2. bibliotecas nativas, assets, recursos e add-ons binários compatíveis com essa versão;
3. configuração do JSON-RPC em loopback;
4. identidade PeerattV no shell e, se desejada, uma skin ou recurso próprio para não duplicar a identidade visual do Kodi.

Não basta copiar um APK de outro aplicativo. A integração exige um build Android nativo personalizado e testes de integração de manifesto, recursos, bibliotecas nativas e ciclo de vida. O núcleo Kodi é GPLv2; as licenses de cada add-on devem ser verificadas separadamente.

## Validação obrigatória no dispositivo

Depois que o payload for empacotado, valide em emulador ou dispositivo:

1. build APK e ausência de crashes na primeira frame do Flutter;
2. `JSONRPC.Version` respondendo pelo runtime isolado;
3. listagem de um add-on de teste conhecido;
4. execução desse add-on e reprodução real de uma fonte autorizada;
5. parada do player e retorno seguro ao shell Flutter;
6. comportamento quando o processo Kodi é encerrado.

Até esses testes passarem, o status correto é **estrutura pronta para integração**, não **player e add-ons funcionando**.
