# Servidor do catálogo

[English](../catalog-server.md)

Um servidor [MCP](https://modelcontextprotocol.io) somente leitura para o [catálogo](marketplace.md), em
`mcp/`. É código-fonte com testes. Não está publicado e ainda não existe endereço público.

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
503, e o ambiente sem nome tem outro nome de Worker. Um pedido com cabeçalho `Origin`
fora da lista recebe 403. Fora de `/mcp` existe só o caminho do desafio de domínio da OpenAI, que responde 404
enquanto não houver token configurado.

O limite de taxa usa o binding de rate limiting da Cloudflare, por endereço do cliente (o prefixo /64 no IPv6): 120 pedidos por minuto
em debug e 600 em produção. Ele é aproximado e contado por local da Cloudflare. Muitos usuários de um mesmo
serviço de IA podem compartilhar um endereço, então o valor de produção precisa ser observado.

## O que fica registrado

O código do servidor não grava log de pedidos, não tem banco, não usa cookie e não chama outro serviço. A
observabilidade do Workers está desligada em `mcp/wrangler.jsonc`. A Cloudflare, que o hospedaria, continua
processando metadados de rede como o endereço do cliente, mantém registros próprios de segurança e uso
agregado nos termos dela, e o limite de taxa conta pedidos por endereço durante um minuto. Isto não é uma
promessa de que não há logs.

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

| Ambiente | Worker | Hostname proposto |
|---|---|---|
| debug | `dump-this-mcp-debug` | `dump-this-mcp-debug.gripp.link` |
| production | `dump-this-mcp` | `dump-this-mcp.gripp.link` |

Nenhum dos dois hostnames existe. Os dois ambientes têm `workers_dev` desligado e nenhuma rota, então um
deploy acidental não ganha endereço público. O catálogo vai dentro do Worker: um deploy troca tudo de uma vez
e um rollback é um novo deploy. O plano gratuito do Workers permite 100.000 pedidos por dia e 10 ms de CPU por
pedido; o pago começa em 5 dólares por mês. O tempo de CPU na Cloudflare não foi medido.
