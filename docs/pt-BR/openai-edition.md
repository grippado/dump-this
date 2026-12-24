# Edição OpenAI

[English](../openai-edition.md)

Uma versão separada do plugin: a mesma skill mais uma conexão opcional com o [servidor do catálogo](catalog-server.md).
Os ZIPs comuns, o plugin do Claude e a versão Community não mudam. Nada aqui foi publicado nem submetido.

## O que a edição acrescenta

- `mcp.json` com um servidor Streamable HTTP e sem autenticação.
- `skills/dump-this/recipes/catalog.md` e uma seção curta no `SKILL.md` que aponta para ele.
- Casos de teste de revisão e notas da versão no `plugin.json`, vindos de `openai/review.json`.

## Gerar

Para teste local, contra o `pnpm dev` em `mcp/`:

```bash
python3 -I scripts/build-openai-edition.py --mcp-url http://127.0.0.1:8787/mcp --local
```

```bash
bash tests/openai-edition-gate.sh
```

Para submissão, só depois que o servidor de produção existir e a demo estiver gravada. `DEMO_URL` é um marcador:

```bash
python3 -I scripts/build-openai-edition.py --mcp-url https://dump-this-mcp.gripp.link/mcp --demo-url DEMO_URL --submission
```

O resultado é `dist-openai/dump-this-openai-catalog.zip`. `--submission` só aceita o servidor de produção e recusa um endereço de demo fictício.

## Conferido localmente

Com o Codex CLI e um servidor local, num projeto descartável e ignorando a configuração do usuário:

| Caso | Resultado |
|---|---|
| edição instalada como plugin num diretório do Codex vazio | o app server lista as quatro ferramentas |
| os outros casos positivos e dois negativos | listou, buscou, recomendou e obteve como esperado; nenhuma ferramenta na pergunta geral nem no pedido de escrita |
| página a partir de sensações | chamou `recommend_combinations` com o estilo `mixxed-feel` e depois `get_catalog_item` para a receita e o estilo, sem pack; o colofão traz ids, versões, autoria, licença e snapshot |
| endereço remoto como fonte de estilo | não chamou o catálogo e pediu o arquivo ou um id do catálogo |
| página com servidor desligado | disse que o catálogo ao vivo não estava disponível, usou os arquivos da skill, registrou isso no colofão e não citou id de catálogo |
| navegação com servidor desligado | avisou, ofereceu os estilos da skill e não criou página |

Os casos de revisão rodaram com a skill copiada num projeto e o servidor configurado à mão.

Não conferido: ChatGPT, servidor remoto, o portal da OpenAI e uma sessão de modelo com o plugin instalado.

## Gates, em ordem

Cada um exige aprovação explícita.

1. Revisar e mergear o catálogo, depois o servidor, depois esta edição.
2. Criar o registro DNS e publicar o Worker de debug em `dump-this-mcp-debug.gripp.link`, com a rota acrescentada em `mcp/wrangler.jsonc`.
3. Testar no ChatGPT e no Codex contra o servidor de debug e gravar a demo.
4. Acrescentar a rota de produção, publicar `dump-this-mcp.gripp.link` com `SOURCE_COMMIT` no commit publicado
   e mergear a atualização das páginas de privacidade, segurança e servidor, que hoje dizem que nada foi publicado.
5. Verificar o publicador e o domínio no portal. O token do domínio vai na variável `OPENAI_CHALLENGE_TOKEN`.
6. Subir a versão, lançar e gerar com `--submission`, que exige o endereço de produção e o link da demo.
7. Instalar exatamente esse pacote e confirmar que as quatro ferramentas aparecem. Se não aparecerem, parar e não submeter.
8. Submeter.

## Risco em aberto no portal

A mensagem vista pelo mantenedor no portal é "We are not accepting more skills-only submissions at this time",
embora a documentação pública ainda descreva esse fluxo. A documentação da OpenAI também diz que acrescentar um servidor
MCP a um plugin só com skills já existente não é suportado. Antes do gate 5, confira se a conta já tem um
rascunho só com skills com este nome. Se tiver, a versão com MCP pode precisar de uma entrada nova.

O guia de submissão coloca `auth` dentro de cada entrada de servidor, em `extensions["com.openai"]`. O schema
público do `mcp.json` não permite essa chave, e o Codex CLI 0.180.0 ignorou o servidor inteiro quando o plugin
instalado a tinha. Por isso o bloco só é escrito com `--submission`. O gate 3 testa o pacote sem o bloco e por
isso não prova nada sobre ele; o gate 7 prova. Se as ferramentas não aparecerem ali, pergunte no portal se o bloco
pode ficar fora.

## Roteiro da demo

1. Mostrar o plugin instalado e a conexão listada com quatro ferramentas.
2. Rodar o primeiro caso positivo: listar os style packs. Nenhuma página é criada.
3. Rodar o caso de recomendação e ler os motivos.
4. Rodar o caso da página e mostrar o colofão com ids, versões e licença.
5. Rodar o segundo caso negativo e mostrar que o endereço remoto não é seguido.
6. Desligar o servidor, pedir uma página de novo e mostrar o aviso de fallback.

## Checklist de revisão

- [ ] O servidor responde por HTTPS com certificado válido no hostname de produção.
- [ ] `tools/list` mostra quatro ferramentas, cada uma com `readOnlyHint`, `destructiveHint` false e `openWorldHint` false.
- [ ] O pacote gerado com `--submission`, instalado, lista as quatro ferramentas.
- [ ] Os cinco casos positivos e os três negativos passam no ChatGPT e no Codex.
- [ ] A gravação da demo abre para um revisor sem conta nossa.
- [ ] Os links de privacidade, termos e suporte abrem e batem com o que o servidor faz.
- [ ] O texto da listagem não afirma comunidade, números ou popularidade que não existem.
- [ ] O desafio de domínio devolve o token como texto puro.
- [ ] Atestações do painel e países revisados por quem publica.
