# dump-this

Uma skill que transforma um pedido, um arquivo ou a conversa atual numa página HTML única, polida e
autocontida, feita como um especialista faria. Ela escolhe o especialista que o trabalho pede
(relatório, história, slides, dashboard, documento, comparação, changelog, landing), define até onde
levar o design a partir das suas palavras e depois pergunta onde publicar.

Funciona no Claude Code, no Codex, no claude.ai e no ChatGPT. Não precisa de servidor, de conta além
do harness que você já usa nem de credenciais. Não tem analytics. A única coisa que ela escreve é HTML.

[English](README.md) | Português

## Instalação

**Claude Code**

```bash
claude plugin marketplace add grippado/dump-this
```

```bash
claude plugin install dump-this@dump-this
```

Invoque com `/dump-this:dump-this um relatório do que mudou neste PR`, ou peça a página em palavras
comuns. Atualize com `claude plugin update dump-this@dump-this`.

**Codex**

```bash
codex plugin marketplace add grippado/dump-this
```

```bash
codex plugin add dump-this@dump-this
```

Atualize com `codex plugin marketplace upgrade dump-this` e depois `codex plugin add dump-this@dump-this`.

**claude.ai e ChatGPT.** Os dois recebem o mesmo ZIP da skill, `dump-this.zip`, dos assets da release.
claude.ai: Settings, Capabilities, Skills. ChatGPT: Plugins, aba Skills, Adicionar, Enviar do computador.
Se o ChatGPT oferece envio de skill depende do seu plano e do seu workspace, e a OpenAI verifica cada
envio antes de liberar. Só se o seu ChatGPT não tiver envio de skill, use o texto compacto de
[`chatgpt/instructions.md`](chatgpt/instructions.md) como instruções de um GPT personalizado ou de um Projeto.
Os detalhes e a diferença para o `dump-this-openai.zip` estão em [`docs/pt-BR/agent.md`](docs/pt-BR/agent.md).

## Para onde vai a página

Antes de entregar, a skill pergunta onde publicar e oferece só o que o harness atual consegue fazer:
um Artifact do Claude no Claude, o ChatGPT Sites no ChatGPT ou no Codex, um servidor que você
registrou, ou só o arquivo HTML. Sem nenhum publicador, ela deixa o `index.html` no seu workspace e
diz que não foi publicado. Nada é publicado antes da sua resposta, a menos que o pedido já nomeie um
único destino permitido.

Material interno de empresa segue as regras enterprise de
[`skills/dump-this/recipes/enterprise.md`](skills/dump-this/recipes/enterprise.md): só destinos
aprovados, nunca um host pessoal como alternativa.

## Vindo de `dump-this@dumps`

A skill morava dentro do repositório do publicador `dumps`. As instalações existentes de
`dump-this@dumps` continuam funcionando e atualizam por aquele marketplace. Instalações novas devem
usar `dump-this@dump-this` deste repositório. Não mantenha os dois habilitados.

## Style packs

Um Style Pack v1 acrescenta tokens de design, voz e regras de apresentação reutilizáveis. Valide um com:

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

## Estilos e recipes

O dial de estilo tem quatro níveis hoje: classic, refined, bold e avant-garde. Uma sexta direção,
Bring Your Own Style / DS, está planejada e ainda não está disponível (veja [o roadmap](docs/pt-BR/roadmap.md)).
Hoje um pacote é um arquivo JSON local validado por `tools/validate-style-pack.py`. Um design system
privado nunca precisa ser publicado: mantenha o pacote na sua máquina. Os detalhes estão em
[`docs/pt-BR/styles-and-recipes.md`](docs/pt-BR/styles-and-recipes.md).

## Site no Pages

A landing page fica em https://grippado.github.io/dump-this/ (English) e
https://grippado.github.io/dump-this/pt-BR/ (Português), depois que o GitHub Pages for habilitado neste
repositório.

## Contribuir

Pacotes de estilo e recipes são bem-vindos por pull request. Comece por [CONTRIBUTING.pt-BR.md](CONTRIBUTING.pt-BR.md).

## Privacidade, termos e suporte

Privacidade: [docs/pt-BR/privacy.md](docs/pt-BR/privacy.md). Termos: [docs/pt-BR/terms.md](docs/pt-BR/terms.md). Suporte: [docs/pt-BR/support.md](docs/pt-BR/support.md).

## Licença

MIT. Veja [LICENSE](LICENSE).
