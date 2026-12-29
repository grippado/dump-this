# dump-this: um dump feito por um especialista, no harness que você preferir

`dump-this` é uma skill que transforma um pedido, um arquivo ou a conversa atual numa página HTML
única, polida e autocontida. Antes de escrever, ela escolhe o especialista que o trabalho pede e segue
a receita dele:

| Tipo | Especialista | O que você recebe |
|---|---|---|
| report | analista sênior | TL;DR primeiro, achados com evidência e confiança, recomendações |
| story | editor de revista | hero com números-chave, elenco, linha do tempo real, viradas |
| slides | coach de apresentação | uma ideia por slide, teclado e swipe, notas, imprime em PDF |
| dashboard | especialista em visualização de dados | KPIs, o gráfico certo por pergunta em SVG inline, dados brutos |
| doc | redator técnico | sumário, passos com botão de copiar, tabelas de referência |
| comparison | consultor de decisão | veredito primeiro, critérios ponderados, cartões por opção |
| changelog | gerente de release | mudanças agrupadas, breaking changes com migração |
| landing | marketing de produto | título de benefício, prova, recursos, chamada para ação |

Toda página também segue uma base comum: temas claro e escuro, leitura no celular, acessibilidade,
resposta primeiro e só dados reais (nunca inventa números, datas ou citações).

A skill não precisa de servidor, de conta além do seu harness nem de credenciais. Não tem analytics e não
faz requisição de rede por conta própria.

## Instalação

### Claude Code

```bash
claude plugin marketplace add grippado/dump-this
```

```bash
claude plugin install dump-this@dump-this
```

Numa sessão nova, invoque `/dump-this:dump-this um relatório do que mudou neste PR` ou peça a página em
palavras comuns. Atualize com `claude plugin update dump-this@dump-this`. O Claude Code acompanha a
origem Git e identifica a versão pelo commit.

### Codex

```bash
codex plugin marketplace add grippado/dump-this
```

```bash
codex plugin add dump-this@dump-this
```

O Codex guarda o cache pela versão do plugin. Para atualizar, rode `codex plugin marketplace upgrade dump-this`
e depois `codex plugin add dump-this@dump-this` de novo.

### claude.ai e ChatGPT (ZIP da skill)

Os dois recebem o mesmo arquivo: o `dump-this.zip` anexado ao release que você quer. Ele traz uma pasta
`dump-this/` com `SKILL.md` e suas receitas, publicadores e style packs.

- **claude.ai:** o caminho principal é a [listagem no diretório de plugins da Anthropic](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory): abra e selecione Add.
  Alternativa manual: envie o ZIP seguindo a [ajuda da Anthropic sobre skills](https://support.claude.com/en/articles/12512180-use-skills-in-claude); o claude.ai não
  atualiza sozinho um ZIP enviado. Mantenha só um dos dois.
- **ChatGPT:** Plugins na barra lateral, aba Skills, Adicionar, Enviar do computador. Segundo o
  [artigo de ajuda da OpenAI](https://help.openai.com/pt-br/articles/20001066-skills-in-chatgpt), as
  skills estão disponíveis para usuários qualificados dos planos Business, Enterprise, Healthcare e Edu,
  conforme as configurações do workspace e a disponibilidade do produto, e cada envio é verificado antes
  de ser liberado. O artigo não descreve o formato do arquivo nem fala de atualização. Para atualizar,
  envie o ZIP novo e remova a versão antiga se as duas aparecerem. O mantenedor usou esse caminho com o
  `dump-this.zip`; um teste controlado de um ZIP novo numa conta isolada continua pendente.

### Texto do ChatGPT como alternativa

Só quando o seu ChatGPT não tem envio de skill. Cole [`chatgpt/instructions.md`](../../chatgpt/instructions.md)
(ou o asset `dump-this-chatgpt.txt` do release) como instruções de um GPT personalizado ou de um Projeto.

### O ZIP de plugin da OpenAI não é o ZIP da skill

O `dump-this-openai.zip` é um pacote de plugin (um `plugin.json`, assets e `skills/`) feito para envio a um
catálogo de terceiros. Não é o arquivo para enviar como skill, e o catálogo oficial não está disponível
para o dump-this hoje.

### Vindo de `dump-this@dumps`

A skill morava no repositório do publicador `dumps`, e `dump-this@dumps` continua instalando e
atualizando a partir deste repositório. Instalações novas devem usar `dump-this@dump-this`. Não habilite os dois.

## Para onde vai a página

**A skill pergunta onde publicar.** Antes de entregar, ela oferece só o que o seu harness consegue fazer:
um Artifact do Claude quando roda no Claude, o ChatGPT Sites quando roda no ChatGPT ou no Codex, um
publicador self-hosted que você instalou (por exemplo o servidor [dumps](https://github.com/grippado/dumps))
e o arquivo HTML sozinho. Ela não pergunta quando o pedido já nomeia um único destino permitido, quando
você já escolheu um para a mesma página, quando o perfil é `file` ou quando a execução não é interativa.

Defina `DUMP_THIS_PUBLISHER` no perfil para orientar a recomendação e as execuções não interativas:

| Valor | Entrega |
|---|---|
| `native` | O publicador exposto pelo harness autenticado. Nunca um publicador self-hosted. |
| `file` | Mantém o HTML no workspace local aprovado. |
| `auto` ou ausente | Um publicador nativo, depois um self-hosted verificado, depois o arquivo HTML. |
| nome de um adapter (por exemplo `dumps`) | Esse publicador self-hosted, depois de verificar o destino. |

A skill nunca troca de conta, nunca pede credenciais no chat e nunca passa em silêncio de uma rota nativa
para um host pessoal. Se o harness ativo não consegue publicar, ela deixa o HTML pronto e diz que não foi
publicado. Cada publicador é um adapter pequeno em
[`skills/dump-this/publishers/`](../../skills/dump-this/publishers/); as regras de roteamento estão em
[`recipes/publishing.md`](../../skills/dump-this/recipes/publishing.md).

## O dial de estilo: do conservador à inovação máxima

| Nível | Diga assim | O que muda |
|---|---|---|
| 1 classic | "sóbrio", "para o board" | grade rígida, quase preto no branco, um acento contido, sem movimento |
| 2 refined | "clean", "minimalista" | grotesca moderna, fios em vez de sombras, um detalhe perfeito |
| 3 bold (padrão) | nada, ou "ousado" | tipografia de exibição, títulos enormes, layout editorial assimétrico, um elemento-assinatura feito do conteúdo |
| 4 avant-garde | "vá longe", "experimental", "inovação máxima" | um conceito forte primeiro (capa de jornal, painel de instrumentos, pôster suíço), SVG gerado a partir dos dados |

Você também pode nomear uma direção de arte em prosa ("como um pôster suíço", "estética de terminal").
Conteúdo e acessibilidade não mudam com o dial. Toda página termina com um colofão de uma linha com o
nível e o conceito.

## Style packs

Um Style Pack v1 acrescenta tokens de design, voz e regras de apresentação reutilizáveis ao dial
embutido. Veja o [formato do pacote e o validador](style-packs.md).

## Enterprise e publicação interna

Para material da empresa, veja [enterprise.md](enterprise.md).

## Dicas para dumps melhores

- Nomeie o tipo quando souber: "dump this as a comparison".
- Dê os dados: anexe o CSV, cole as notas, aponte o arquivo.
- Itere: "faça a linha de KPIs comparar com o mês passado" e publique de novo.
