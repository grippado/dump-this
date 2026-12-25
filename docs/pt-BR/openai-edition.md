# Edição OpenAI

[English](../openai-edition.md)

Uma versão separada do plugin: a mesma skill mais uma conexão opcional com o [servidor do catálogo](catalog-server.md).
Os ZIPs comuns, o plugin do Claude e a versão Community não mudam. Nada foi submetido e não existe servidor de produção.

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
2. Publicar o [endereço temporário de debug](catalog-server.md#endereço-temporário-de-debug); o custom domain cria o registro DNS e o certificado.
3. Testar no ChatGPT e no Codex contra o servidor de debug e gravar a demo.
4. Acrescentar a rota de produção, publicar `dump-this-mcp.gripp.link` com `SOURCE_COMMIT` no commit publicado
   e mergear a atualização das páginas de privacidade, segurança e servidor, que hoje dizem que não existe publicação de produção.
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
instalado a tinha. Por isso o bloco só é escrito com `--submission`, e do jeito que sai esse pacote não entrega o
servidor ao Codex. Isso bloqueia a submissão, não os testes em debug.

Num teste local com `codex mcp list`, um pacote no formato do Codex (`.codex-plugin/plugin.json` com
`mcpServers` apontando para `.mcp.json`, sem `plugin.json` na raiz) manteve o servidor com o mesmo bloco `auth`.
Isso mostra só que a configuração é lida; não se sabe se o portal aceita esse formato com os dados de revisão.
Decida o formato antes do gate 6; o gate 7 confirma.

## Testar no endereço de debug

Duas trilhas separadas. Registre em cada caso: a ferramenta escolhida, os argumentos, o resultado, `snapshotId`,
`deployment.commit` e que nenhum argumento leva texto da conversa. Os casos estão em `openai/review.json`.

**ChatGPT, só o servidor.** Em `https://chatgpt.com/plugins`, escolha o botão de mais, **Add custom MCP
server**, informe `https://dump-this-mcp-debug.gripp.link/mcp` sem autenticação, aceite o aviso de risco e crie
como plugin. Confirme quatro ferramentas. Isto testa o servidor sem a skill: rode os casos positivos 1 a 4 e os
três negativos. O positivo 5 precisa da skill. O comportamento esperado naquele arquivo supõe a skill, então aqui
o teste é só a escolha da ferramenta: a certa nos casos 1 a 4 e nenhuma chamada nos negativos. Servidores próprios dependem da política da conta e do workspace.

**Codex, edição instalada.** Gere contra o servidor de debug, sem `--local` nem `--submission`:

```bash
python3 -I scripts/build-openai-edition.py --mcp-url https://dump-this-mcp-debug.gripp.link/mcp
```

Descompacte o resultado em `plugins/dump-this/` de uma pasta vazia e acrescente ali `.agents/plugins/marketplace.json`:

```json
{"name": "local-debug", "plugins": [{"name": "dump-this", "source": {"source": "local", "path": "./plugins/dump-this"},
  "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"}, "category": "Productivity"}]}
```

A partir dessa pasta, num Codex home vazio para não mexer na sua configuração. Faça login nele, e note que
skills guardadas em outros lugares da sua pasta de usuário continuam visíveis:

```bash
export CODEX_HOME="$(mktemp -d)"
```

```bash
codex login
```

```bash
codex plugin marketplace add "$PWD"
```

```bash
codex plugin add dump-this@local-debug
```

```bash
codex mcp list
```

Rode os cinco casos positivos e os três negativos, depois um pedido de página após a validade ou a remoção para
ver o aviso de fallback. Desfaça com:

```bash
codex plugin remove dump-this@local-debug
```

```bash
codex plugin marketplace remove local-debug
```

A trilha do Codex passa quando os oito casos se comportam como escrito e o fallback não cita id de catálogo.
Depois rode `codex logout` e feche esse terminal.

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
- [ ] Os cinco casos positivos e os três negativos passam no ChatGPT e no Codex.
- [ ] O pacote gerado com `--submission`, instalado, lista as quatro ferramentas.
- [ ] A gravação da demo abre para um revisor sem conta nossa.
- [ ] Os links de privacidade, termos e suporte abrem e batem com o que o servidor faz.
- [ ] O texto da listagem não afirma comunidade, números ou popularidade que não existem.
- [ ] O desafio de domínio devolve o token como texto puro.
- [ ] Atestações do painel e países revisados por quem publica.
