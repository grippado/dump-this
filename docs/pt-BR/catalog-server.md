# Servidor do catálogo

[English](../catalog-server.md)

Um servidor [MCP](https://modelcontextprotocol.io) somente leitura para o [catálogo](marketplace.md), em
`mcp/`. É código-fonte com testes, publicado em [produção](#produção-no-workers-paid-publicado-em-2026-12-26) em 2026-12-26.
Nenhuma release publicada do dump-this aponta para ele ainda.

## Ferramentas

| Ferramenta | Entrada | Saída |
|---|---|---|
| `list_catalog` | tipo, cursor, limite até 20 | a versão mais nova de cada item, sem o texto dos arquivos |
| `search_catalog` | até 5 palavras-chave e 5 etiquetas, tipo, cursor, limite | o mesmo formato, filtrado |
| `get_catalog_item` | id, versão, versão da skill | arquivos com SHA-256, autoria, licença, compatibilidade, proveniência |
| `recommend_combinations` | receita ou objetivos, até 2 sensações, estilo, versão da skill | referências de receita, estilo e pack com os motivos |

Os itens do catálogo são servidos exatamente como estão no snapshot. Quando `SOURCE_COMMIT` é um SHA de commit
completo em minúsculas, toda resposta bem-sucedida traz também `deployment.commit` ao lado de `snapshotId`. Ele
informa qual código foi publicado, não faz parte de nenhum item e nenhum checksum o cobre.

Para conferir um item, pegue `item` de `get_catalog_item`, remova `itemSha256`, serialize o resto em JSON com as
chaves ordenadas, sem espaços e mantendo os caracteres fora do ASCII, e calcule o SHA-256 dos bytes em UTF-8.
`list_catalog` e `search_catalog` omitem `files`, então as entradas deles não podem ser conferidas sozinhas.

As quatro declaram `readOnlyHint: true`, `destructiveHint: false` e `openWorldHint: false`. As entradas são
fechadas: ids, etiquetas fixas e palavras-chave curtas em minúsculas. Não há campo de texto livre, URL ou
arquivo. Um estilo explícito nunca é trocado por uma recomendação.

## Protocolo e limites

Streamable HTTP em `POST /mcp`, com o SDK oficial em TypeScript. Atende a revisão 2026-07-28 e o handshake
antigo `initialize`, sem sessões. O corpo de um pedido é limitado a 16 KiB, um lote de mensagens é recusado e nenhum
stream de assinatura é aberto, então um pedido é uma chamada. Sem o binding de limite de taxa o Worker responde
503, assim como em `/mcp` na produção sem um commit de origem completo. O ambiente sem nome tem outro nome de
Worker. Um pedido com cabeçalho `Origin`
fora da lista recebe 403. Fora de `/mcp` existe só o caminho do desafio de domínio da OpenAI, que responde 404
enquanto não houver token configurado.

O limite de taxa usa o binding de rate limiting da Cloudflare, por endereço do cliente (o prefixo /64 no IPv6): 120 pedidos por minuto
em debug e 600 em produção. Ele é aproximado e contado por local da Cloudflare. Muitos usuários de um mesmo
serviço de IA podem compartilhar um endereço, então o valor de produção precisa ser observado.

O binding deixa passar rajadas curtas: no piloto de debug, 160 pedidos em 3 segundos passaram todos. Por isso o
Worker também recusa mais de 100 pedidos em 10 segundos do mesmo endereço, contados na memória de cada isolate, com
429 e `retry-after: 10`. É melhor esforço, não um teto global, e um pedido recusado continua contando como pedido do
Worker. Na Cloudflare, em 2026-12-26, nem uma rajada de 115 pedidos nem 700 pedidos em cerca de 50 segundos do mesmo
endereço receberam 429, então **nenhum dos dois limites é um teto garantido** de custo ou de abuso. Para um limite global
estrito a Cloudflare indica [Durable Objects](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/);
é uma opção, não implementada. Um endereço compartilhado, como o de um serviço de IA, pode bater na proteção de rajada num pico curto
mesmo longe do limite por minuto.

## Antes da produção

Estes são os limiares do plano Free. A produção roda no Workers Paid, [abaixo](#produção-no-workers-paid-publicado-em-2026-12-26). No
plano Free, pare a publicação e decida de novo se algum destes aparecer na primeira janela de produção:

| Sinal | Parar quando |
|---|---|
| CPU excedida, erro 1102 | qualquer ocorrência |
| Invocação que falhou | qualquer ocorrência |
| Tempo de CPU P99 | acima de 10 ms |
| Pedidos diários da conta | acima de 50.000, metade do plano gratuito |
| Limite diário de pedidos, erro 1027 | qualquer ocorrência |
| 429 visto por usuários de um serviço de IA | qualquer relato confirmado |

O piloto não viu 1102 em 563 pedidos, com P99 de 8,7 ms e P999 de 25,5 ms, muitos deles recusas baratas. Uma leitura posterior do
mesmo Worker, com 938 pedidos num dia, mostrou P99 de 14,6 ms, acima do limite. Nenhuma das duas
leituras mostra o comportamento sob carga. O limite de 100.000 pedidos por dia do plano gratuito é dividido pela conta
inteira. Uma regra de limite de taxa da zona no plano gratuito conta por caminho e endereço durante 10 segundos e
não filtra por hostname, então uma regra para `/mcp` atingiria também outros serviços da zona com esse caminho;
nenhuma é proposta.

## O que fica registrado

O código do servidor não grava log de pedidos, não tem banco, não usa cookie e não chama outro serviço. A
observabilidade do Workers está desligada em todos os arquivos do Wrangler. A Cloudflare, que hospeda qualquer publicação, continua
processando metadados de rede como o endereço do cliente, mantém registros próprios de segurança e uso
agregado nos termos dela, o limite de taxa conta pedidos por endereço durante um minuto, e cada isolate conta pedidos por endereço em janelas de 10 segundos. O endereço pode ficar nessa memória até
outros endereços o empurrarem para fora ou o isolate terminar, no máximo 1.000 endereços. O mantenedor consegue ler os
totais e os dados amostrados da Cloudflare para o hostname e, ao testar, acompanhar os pedidos ao vivo com `wrangler tail`,
que mostra cabeçalhos, inclusive o endereço do cliente, e dados de localização. A retenção verificada está em
[Privacidade](privacy.md#servidor-de-catálogo-opcional-edição-openai). Isto não é uma promessa de que não há logs.

## Rodar localmente

```bash
cd mcp
```

```bash
pnpm install --frozen-lockfile
```

```bash
pnpm test
```

```bash
pnpm dev
```

O último comando atende em `http://127.0.0.1:8787/mcp`. Não precisa de conta nem de login na Cloudflare.

## Ambientes e custo

| Ambiente | Worker | Hostname |
|---|---|---|
| local, `env.debug` | `dump-this-mcp-local` | nenhum |
| debug temporário, `wrangler.debug.jsonc` | `dump-this-mcp-debug` | `dump-this-mcp-debug.gripp.link` |
| produção, `wrangler.production.paid.jsonc` (arquivo Free: `wrangler.production.jsonc`) | `dump-this-mcp` | `dump-this-mcp.gripp.link` |

O endereço de produção foi publicado em 2026-12-26. `mcp/wrangler.jsonc` não tem rota e tem `workers_dev` desligado,
então um deploy acidental a partir desse arquivo não ganha endereço público. O
catálogo vai dentro do Worker: um deploy troca tudo de uma vez e um rollback é um novo deploy. O plano
gratuito do Workers permite 100.000 pedidos por dia e 10 ms de CPU por pedido; o pago começa em 5 dólares por
mês. Os números de CPU na
Cloudflare vêm do piloto de debug, acima, e do primeiro dia de produção, abaixo.

## Endereço temporário de debug

**Removido em 2026-12-25.** Os passos abaixo ficam para repetir um piloto.

`mcp/wrangler.debug.jsonc` roteia o custom domain `dump-this-mcp-debug.gripp.link`, para testar com ChatGPT e
Codex. Merge e CI não publicam nada. O deploy é um
passo manual depois de aprovação, a partir de um checkout limpo de um commit que está na `main`. Isto mostra o
que seria publicado, sem login:

```bash
bash scripts/deploy-mcp-debug.sh --dry-run
```

O deploy em si precisa de login no Wrangler e de uma confirmação explícita:

```bash
CONFIRM_DEBUG_DEPLOY=dump-this-mcp-debug.gripp.link bash scripts/deploy-mcp-debug.sh --days 7
```

**Validade.** O script define `EXPIRES_AT`, 7 dias à frente por padrão e 14 no máximo, e `SOURCE_COMMIT`.
Depois desse instante o Worker responde 410 em todos os caminhos. Ele também responde 410 se for publicado por
esse arquivo sem uma data válida. A validade interrompe o conteúdo, mas o Worker continua ligado ao endereço e
os pedidos continuam contando na conta, então remova quando os testes acabarem.

**Carga.** 120 pedidos por minuto por endereço e local da Cloudflare (aproximado), 16 KiB por pedido, sem
lotes, sem streams e páginas de no máximo 20 itens. Não há um teto total próprio: no plano gratuito o limite
diário de pedidos é dividido pelos Workers da conta que executam código, e passar dele gera erros.

**CPU.** No Node, numa máquina de desenvolvimento, uma chamada leva cerca de 1 ms depois de aquecido e a primeira
de um processo novo leva dezenas de milissegundos. Os números do piloto na Cloudflare estão acima. Se a Cloudflare
acusar CPU excedida (erro 1102), pare os testes.

**Binding de limite de taxa.** O deploy do piloto o aceitou no plano gratuito. Se algum deploy o recusar, pare:
não publique sem ele.

**Privacidade.** A observabilidade do Workers e o Logpush estão desligados e o código não grava log. A
Cloudflare continua processando metadados de rede, e o hostname fica nos logs públicos de transparência de
certificados mesmo depois da remoção.

**Conferir depois do deploy.** Um 404 em `/` sozinho não prova nada. Espere o corpo `not found`, quatro
ferramentas e uma chamada que devolva o `deployment.commit` do commit publicado:

```bash
curl -s https://dump-this-mcp-debug.gripp.link/
```

```bash
npx @modelcontextprotocol/inspector@2.20.0 --cli https://dump-this-mcp-debug.gripp.link/mcp --transport http --method tools/list
```

```bash
npx @modelcontextprotocol/inspector@2.20.0 --cli https://dump-this-mcp-debug.gripp.link/mcp --transport http --method tools/call --tool-name list_catalog
```

**Remover.** Na pasta `mcp/`:

```bash
pnpm exec wrangler delete --config wrangler.debug.jsonc
```

Depois confirme no painel da Cloudflare que o Worker, o custom domain e o registro DNS desse nome exato
sumiram, e apague o certificado do nome em SSL/TLS, Edge Certificates, que não é removido sozinho.
`wrangler rollback` só funciona a partir do segundo deploy.

## Endereço de produção

`mcp/wrangler.production.jsonc` prepara o Worker `dump-this-mcp` no custom domain `dump-this-mcp.gripp.link`.
Ele foi publicado em 2026-12-26 com o arquivo Paid da seção abaixo. Merge ou CI não publicam nada.
**Nesta conta os comandos desta seção levam `--plan paid`**, tanto no script de deploy quanto no monitor. O endereço não tem validade nem origem listada (um pedido com
cabeçalho `Origin` recebe 403), tem limite de 600 pedidos por minuto por endereço e a proteção de rajada acima.
Precisa continuar público e sem autenticação, então regras de Access, WAF ou bot não podem cobri-lo.

**Deploy.** Manual, depois de aprovação, a partir de um checkout limpo de um commit da `main` com CI verde. A
simulação não precisa de login nem de rede:

```bash
bash scripts/deploy-mcp-production.sh --dry-run
```

```bash
CONFIRM_PRODUCTION_DEPLOY=dump-this-mcp.gripp.link bash scripts/deploy-mcp-production.sh
```

O script recusa CI, árvore alterada, commit que não está em `origin/main` e execução sem terminal: sem terminal, o
Wrangler substitui um domínio ou registro DNS existente sem perguntar. Ele também desliga a detecção de CI do
Wrangler e limpa `CLOUDFLARE_ENV`, que fariam as perguntas se responderem sozinhas ou subiriam outro nome de Worker
neste endereço.

Logo antes do Wrangler ele roda `scripts/mcp-production-preflight.py`, que só lê e precisa de
`CLOUDFLARE_API_TOKEN` (que também precisa de leitura de cobrança) e `CLOUDFLARE_ACCOUNT_ID`, os mesmos que o Wrangler usa. Só segue se o Worker, o custom
domain e o registro DNS estiverem todos sem uso, ou todos já ligados entre si. Estado misto, rota que cubra o nome,
outra conta, lista que não dá para ler inteira ou erro da API param o deploy. Ele não fecha a janela entre a leitura
e o envio. O script também descarta as outras variáveis `CLOUDFLARE_*`, `WRANGLER_*` e `CF_*` e recusa um
arquivo `.env` em `mcp/`, para o Wrangler não ser desviado.

O Wrangler envia o Worker antes de ligar o domínio. Se a segunda etapa falhar num primeiro deploy, ou você responder
`n`, sobra um Worker sem domínio e a próxima execução é recusada: confira no painel, apague e comece de novo. **Se o Wrangler pedir para substituir qualquer coisa, digite `n`: o padrão é sim, então Enter
substitui.** Um commit atrás de `origin/main` exige `--rollback`. Um deploy do arquivo sem o script responde 503 em
`/mcp`; essa proteção só confere que um commit foi informado, não de onde o código veio. Só os dois arquivos de produção
declaram o nome `dump-this-mcp`, mas a opção `--name` em qualquer comando do Wrangler passa por cima do arquivo, então não a
use.

**Conferir**, de um checkout do commit publicado. A última opção manda 115 pedidos, 20 por vez, e espera 429, que bloquearia o seu endereço por um tempo. Em
produção nenhum veio:

```bash
python3 -I scripts/mcp-verify.py https://dump-this-mcp.gripp.link/mcp --commit "$(git rev-parse HEAD)" --burst
```

Ele confere a raiz, as quatro ferramentas, um `Origin` não listado, os itens listados, cada item do snapshot com o
SHA-256, o commit publicado, três chamadas recusadas, a busca por `announce` e a proteção de rajada.

**Primeiras 24 horas.** Só os testes do mantenedor devem usar o endereço: ele não está listado em diretório nem empacotado em release. Isso não é uma restrição técnica, e o nome aparece nos logs públicos de transparência de certificados.
Logo depois da conferência com `--burst`, leia os agregados da Cloudflare uma vez desde a hora do deploy:

```bash
python3 -I scripts/mcp-production-watch.py --since 2030-01-01T00:00:00Z
```

Saída 4 pode ocorrer nesta primeira leitura se a rajada recebeu 429, mais ou menos tantos quantos a conferência mostrou, e a saída 3 é possível, sobretudo com linhas amostradas. Saída 3 nunca é aprovação: leia mais uma vez se o
dado estiver atrasado e, se continuar 3, não avance de gate e leve ao mantenedor. Uma parada continua valendo. Para as leituras de 1, 6 e 24 horas, rode antes de cada uma a conferência de
novo sem `--burst`, para a janela ter chamadas reais, e ponha em `--since` o instante logo depois da rajada. Se os
agregados ainda não chegaram, leia de novo alguns minutos depois. Leia os agregados também a
cada relato.

O monitor precisa de `CLOUDFLARE_API_TOKEN` (basta leitura de analytics),
`CLOUDFLARE_ACCOUNT_ID` e `CLOUDFLARE_ZONE_ID`, e só lê. Saída 0 é dentro dos limites; 2 é parar, inclusive com
qualquer invocação que falhou; 3 é não deu para saber; 4 é que há respostas 429 ou 5xx para olhar. Só 0 é aprovação.
Ele não tem como saber se um 429 atingiu um cliente legítimo nem qual resposta foi o erro 1027.

Ele diz que não deu para saber quando uma resposta chega ao limite de linhas, quando as respostas na borda e as
invocações diferem em mais de 20% e de 5, quando o total diário é amostrado e passa de 80% do limite, ou quando
falta dado. Diz o mesmo quando as linhas do próprio Worker são amostradas, porque não ver falha deixa de provar
algo. Um limite já ultrapassado continua sendo parada. O total diário soma Workers e Pages Functions, que
dividem a cota. Os analytics da Cloudflare são amostrados e chegam com atraso, então são estimativas. Nem este
script, nem o binding de limite de taxa, nem a proteção de rajada é um teto rígido.

A regra de CPU é dura com pouco tráfego: com menos de 100 pedidos o P99 fica perto do máximo. O Worker de debug
mostrou P99 de 14,6 ms em 938 pedidos num dia, acima do limite de 10 ms. O limite continua valendo no plano Free. A conta do
mantenedor está no Workers Paid, então a produção segue a seção abaixo, inclusive nos comandos. Como linhas amostradas dão saída 3, a menos que haja uma parada, uma janela saudável pode
nunca retornar 0.

**Parar e voltar.** Na pasta `mcp/`. Depois do primeiro deploy não há versão anterior, então parar significa
remover o Worker:

```bash
pnpm exec wrangler delete --config wrangler.production.jsonc --env ""
```

Depois confirme que o Worker, o custom domain e o registro DNS desse nome exato sumiram, e apague o certificado.
A partir do segundo deploy dá para voltar sem remover nada. Liste as publicações, escolha o id da versão para a qual
voltar e informe-o:

```bash
pnpm exec wrangler deployments list --config wrangler.production.jsonc --env ""
```

```bash
pnpm exec wrangler rollback VERSION_ID --config wrangler.production.jsonc --env ""
```

Sem id, o `rollback` pega a publicação anterior, que pode ser o mesmo código sem um secret. Rode a conferência de
novo a partir do commit daquela versão.

Depois que um plugin publicado apontar para cá, remover o endereço o quebra.

**Desafio de domínio.** Defina o token do portal como secret, com aprovação própria, para que os deploys
seguintes o mantenham. Faça isso só com o Worker publicado: sem ele, o Wrangler oferece criar um Worker vazio com
este nome, e a resposta é `n`.

```bash
pnpm exec wrangler secret put OPENAI_CHALLENGE_TOKEN --config wrangler.production.jsonc --env ""
```

## Produção no Workers Paid (publicado em 2026-12-26)

`mcp/wrangler.production.paid.jsonc` é o arquivo de produção mais `limits.cpu_ms: 100`. O Worker, o endereço, o
limite de taxa, as origens e o código são os mesmos, e a observabilidade continua desligada. **O mantenedor contratou o Workers Paid e publicou este arquivo em 2026-12-26.** Os limiares do Free, inclusive a regra de 10 ms, não mudam; o preflight ficou mais
restrito nos dois planos e agora precisa de leitura de cobrança.

**Por que 100 ms.** O padrão do Paid é 30 s de CPU por pedido. O maior pedido amostrado no endereço temporário de
debug usou cerca de 30 ms, então 100 ms deixam folga para um início a frio e ainda limitam o que um pedido pode
custar. Um pedido acima disso falha com o erro 1102. A Cloudflare só aplica o limite na rede dela, então os testes
locais não o exercitam.

**Critério, separado do Free, aprovado pelo mantenedor em 2026-12-26.** Parar e reverter com qualquer invocação que falhe ou
exceda recursos, com CPU P99 acima de 50 ms, com mais de 300 mil pedidos da conta num dia UTC, ou com mais de
8 milhões de pedidos ou 24 milhões de ms de CPU nos últimos 31 dias (80% do que um período inclui). Os 31 dias nunca
são menores que o período de cobrança atual, então nenhuma data de início é digitada à mão. Dado ausente ou cortado
nunca aprova, e o mesmo vale para linhas amostradas do Worker e para totais amostrados acima de 80% de um limite.
Linhas amostradas dão saída 3 quando não há parada, então uma janela saudável pode nunca retornar 0.

```bash
bash scripts/deploy-mcp-production.sh --plan paid --dry-run
```

```bash
CONFIRM_PRODUCTION_DEPLOY=dump-this-mcp.gripp.link bash scripts/deploy-mcp-production.sh --plan paid
```

```bash
python3 -I scripts/mcp-production-watch.py --plan paid --since 2030-01-01T00:00:00Z
```

O monitor não confere em que plano a conta está. Depois de um cancelamento, rode com `--plan free`.

**Preflight.** O token também precisa de leitura de cobrança, nos dois planos. `--plan paid` só segue com uma
assinatura cujo identificador de plano seja exatamente `workers_paid`, como lido na lista de assinaturas depois da
contratação; qualquer outro identificador é recusado. Sem `--plan paid` ele recusa qualquer assinatura não expirada
que tenha preço ou cite Workers, então nesta conta a rota Free recusa. Ele não desfaz uma troca de plano feita entre a
leitura e o envio.

**O que o monitor enxerga e o que não enxerga.** Com `--plan paid` ele também lê os limites que a API declara para os
dois conjuntos de dados e dá saída 3 se uma consulta não puder cobrir 31 dias de histórico (em 2026-12-26: 90 dias
guardados, 32 por consulta). Isso é a janela da consulta, não prova de que todo dia tem linhas: ele imprime o primeiro
dia que tem. As linhas de analytics podem ser amostradas; a Cloudflare diz que
[não há amostragem em volumes pequenos](https://developers.cloudflare.com/analytics/graphql-api/sampling/), sem dar um
número, e uma linha amostrada do Worker continua dando saída 3.

**Custo.** Segundo os [preços do Workers](https://developers.cloudflare.com/workers/platform/pricing/): mínimo de
US$ 5 por mês por conta, com 10 milhões de pedidos e 30 milhões de ms de CPU incluídos, depois US$ 0,30 por milhão de
pedidos e US$ 0,02 por milhão de ms de CPU. Total mensal só deste Worker, antes de impostos e de outros produtos:

| Pedidos por mês | média de 5 ms | média de 25 ms | todo pedido com 100 ms |
|---|---|---|---|
| 100 mil | US$ 5,00 | US$ 5,00 | US$ 5,00 |
| 1 milhão | US$ 5,00 | US$ 5,00 | US$ 6,40 |
| 10 milhões | US$ 5,40 | US$ 9,40 | US$ 24,40 |

As médias são hipóteses, não medições: 5 ms para tráfego quase todo quente, 25 ms para quase todo a frio.
**US$ 5 não é um teto, e o limite de taxa também não é.** Não foi demonstrado que o limite de 600 por minuto se cumpre
(ver [protocolo e limites](#protocolo-e-limites)). Como exemplo, um endereço sustentando 14 pedidos por segundo por um
mês, com 2 ms cada, custaria cerca de US$ 14; mais pedidos ou mais CPU custam mais. Considere que os pedidos recusados são cobrados, já que executam o Worker.

**O que o plano muda na conta inteira.** A assinatura e o uso cobrem todo Worker e Pages Function dela. Versões já
publicadas mantêm os limites até serem publicadas de novo, e aí recebem o padrão pago. Um
[limite de gasto](https://developers.cloudflare.com/workers/platform/spend-management/) não é um máximo exato e,
quando atingido, rejeita invocações de **todos** os Workers da conta, por isso nenhum é configurado aqui. Cancelar
também vale para a conta inteira e passa a valer no
[fim do período de cobrança](https://developers.cloudflare.com/billing/manage/cancel-subscription/), sem devolver o
tempo não usado. Não foi testado o que acontece então com um Worker que declara `cpu_ms`.

**Primeiro dia, 2026-12-26, commit `a57d699`.** Todas as checagens do `scripts/mcp-verify.py` passaram, menos a de rajada: quatro ferramentas, os 17 itens iguais
ao checkout com o SHA-256 e as chamadas recusadas passaram, e nenhum dos 115 pedidos da rajada recebeu 429, e uma rajada posterior de 700 pedidos em cerca de 50 segundos recebeu 700 respostas 200. Nenhuma falha apareceu nas leituras amostradas. O CPU P99, amostrado, foi de 25,7 ms na primeira leitura e 15,3 ms uma hora depois. O monitor deu
**`UNKNOWN`** nas duas, então isso não é aprovação e o P99 não está provado. As leituras de 6 e 24 horas vêm a seguir.

**Leituras de 6 e 24 horas.** A janela começa logo após a rajada, em 2026-12-26 às 18:53Z. Em 6 horas: 224 invocações,
0 erros, CPU P99 de 27,5 ms. Em 24 horas, lida em 2026-12-27 às 18:12Z (cerca de 23 horas de janela): 592 invocações,
0 erros, nenhum recurso excedido, CPU P99 de 26,6 ms (limite de 50 ms) e maior intervalo de amostragem 5. Os totais
de pedidos e de CPU da conta inteira ficaram muito abaixo dos limiares; a consulta de 31 dias só tinha linhas desde
2026-12-25. Nenhum limiar de parada foi atingido. As duas leituras deram **`UNKNOWN`** porque as linhas são amostradas, então
nenhuma é aprovação. Elas medem a versão publicada antes do secret do desafio de domínio.

**Respostas na borda nessa janela**, de agregados somente leitura por caminho, método e status, todos estimativas: 122
respostas 200, 11 de 202, 28 de 403, 454 de 404 e 5 de 405.

| Status | Método e caminho | Quantidade | Barrado por |
|---|---|---|---|
| 403 | `POST /` | 24 | uma regra gerenciada do WAF |
| 403 | `GET`, outro caminho | 1 | Browser Integrity Check |
| 403 | `POST /mcp` | 3 | nenhum produto de segurança registrado |
| 404 | `GET`, outros caminhos | 373 | nenhum |
| 404 | `GET /` | 57 | nenhum |
| 404 | `GET /.well-known/*` | 15 | nenhum |
| 404 | `GET /mcp/*` | 6 | nenhum |
| 404 | `GET /favicon.ico` e `POST /` | 3 | nenhum |
| 405 | `GET /mcp` | 5 | nenhum |

A conferência antes de cada leitura (1, 6 e 24 horas) envia um pedido com `Origin` não listado, e o tail registrou um
403 em cada vez, então as três respostas 403 de `POST /mcp` são compatíveis com essa conferência. Isso não exclui um
cliente legítimo recusado que a amostra não pegou: na hora da conferência de 24 horas a borda mostra 23 `POST /mcp` com
sucesso onde o tail registrou 24. Não se sabe quem enviou os demais pedidos.

As regras gerenciadas do WAF e o Browser Integrity Check da zona valem para este hostname, contra o requisito acima de
que essas regras deixem o endereço aberto. Os bloqueios registrados nesta janela foram fora de `/mcp`; se essas regras
podem recusar uma chamada legítima a `/mcp` não foi verificado, e nenhuma regra foi alterada.

**Desafio de domínio, 2026-12-27.** O secret `OPENAI_CHALLENGE_TOKEN` foi gravado no Worker publicado, sem deploy de
código; gravá-lo criou a versão `2f7c0437-82fb-4c29-894c-d322b120072b`. O caminho do desafio respondeu 200 com o valor
do portal byte a byte, o `scripts/mcp-verify.py` teve 0 falhas com os 17 itens, e uma recomendação bem-sucedida
respondeu com o snapshot `1df7265e0f82` e o commit `a57d699`. É um smoke test, não uma janela de monitoramento.

**Gate do deploy, cada passo com a própria aprovação.**

1. Merge, com o CI verde na `main`, e o mantenedor aprova o critério Paid acima.
2. `--plan paid --dry-run` e depois o preflight sozinho, que só lê:
   `python3 -I scripts/mcp-production-preflight.py --plan paid`.
3. Deploy com `--plan paid` a partir desse commit, num terminal. Se o Wrangler pedir para substituir algo, digite `n`.
4. Na pasta `mcp/`, abra o `wrangler tail` deste Worker antes dos testes. Ele transmite as invocações e o resultado
   delas (`ok`, `exceededCpu`, `exception`) e [não armazena nada](https://developers.cloudflare.com/workers/observability/logs/real-time-logs/);
   com volume alto ele amostra e descarta mensagens. Ele mostra na tela cabeçalhos e dados de localização do pedido,
   então não salve em arquivo.

```bash
pnpm exec wrangler tail --config wrangler.production.paid.jsonc --env "" --format json
```

5. Na raiz do commit publicado, rode a conferência sem `--burst` e depois com ele.
6. Leia o monitor com `--plan paid` logo depois. Ali a saída 4 pode ocorrer, se a rajada recebeu 429. Antes das
   leituras de 1, 6 e 24 horas, rode a conferência sem `--burst` e ponha em `--since` o instante logo após a rajada.

**Aceite da primeira janela.** Saída 0 aprova. Se o único motivo da saída 3 for amostragem, continua não sendo
aprovação: o mantenedor decide com a conferência e os resultados do tail em mãos, e o P99 de CPU fica sem prova. A
documentação do tail não lista o tempo de CPU por invocação. Se os eventos não o trouxerem, prová-lo exige ligar o
Workers Logs por uma janela limitada, o que guarda o endereço de quem chama por 7 dias, muda o que é registrado e
precisa de aprovação própria.

**Alertas.** Estes arquivos não configuram nenhum. Um alerta de uso ou orçamento por e-mail, na página de cobrança, só
avisa. Um limite de gasto para todos os Workers da conta, por isso não é recomendado.

**Rollback.** Todos estes comandos rodam na pasta `mcp/`. No primeiro deploy não há versão anterior, então parar
significa apagar só este Worker, depois confirmar que o Worker, o custom domain e o registro DNS sumiram e apagar o
certificado. Isso não cancela a assinatura.

```bash
pnpm exec wrangler delete --config wrangler.production.paid.jsonc --env ""
```

Do segundo deploy em diante, volte sem remover nada:

```bash
pnpm exec wrangler deployments list --config wrangler.production.paid.jsonc --env ""
```

```bash
pnpm exec wrangler rollback VERSION_ID --config wrangler.production.paid.jsonc --env ""
```

Não volte a um commit anterior a esta seção, cujo script não confere o plano, nem a uma versão enviada sem `cpu_ms`.
