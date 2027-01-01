# PeerattV Cloudflare Worker

Worker de **somente metadados** para o catálogo público do iptv-org. Ele não executa os scripts HTML/JavaScript enviados como referência, não faz scraping de páginas e não oferece proxy de vídeo.

## Rotas

- `GET /api/health`
- `GET /api/iptv/channels.json`
- `GET /api/iptv/streams.json`
- `GET /api/iptv/logos.json`
- `GET /api/iptv/guides.json`
- `GET /api/iptv/index.m3u`

As URLs HLS presentes em `streams.json` são retornadas sem alteração. O Worker possui lista fixa de destinos, timeout, cache de metadados e CORS para leitura pública. Não existe rota para um URL arbitrário ou para playlists/segmentos de vídeo.

## Testes locais

Requer Node.js 22 ou superior; não há dependências de runtime:

```bash
cd worker
npm test
```

Para executar localmente com Wrangler:

```bash
cd worker
npx wrangler@4 dev
```

## Deploy no GitHub + Cloudflare

1. Configure os segredos do repositório `CLOUDFLARE_API_TOKEN` e `CLOUDFLARE_ACCOUNT_ID`.
2. Defina a variável `CLOUDFLARE_DEPLOY_ENABLED=true` para liberar o deploy automático após pushes em `main` e execuções manuais do workflow.
3. Defina a variável `WORKER_API_URL` com a URL pública do Worker, por exemplo:
   `https://peerattv-api.workers.dev/api/iptv` (sem barra final).
4. O workflow `deploy-worker.yml` executa os testes e faz o deploy quando habilitado. O workflow `deploy-web.yml` envia `WORKER_API_URL` como `API_BASE_URL` no build Flutter web.

Sem `WORKER_API_URL`, os serviços Flutter continuam usando `https://iptv-org.github.io/api` diretamente. A interface e o comportamento padrão do APK não são alterados.

O deploy real requer credenciais do Cloudflare configuradas pelo usuário no GitHub; elas não devem ser informadas no código ou no chat.
