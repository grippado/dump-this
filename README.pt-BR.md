# dump-this

**Páginas que parecem feitas, não geradas.** Uma skill que transforma um pedido, um arquivo ou a conversa
inteira em uma página HTML autocontida, construída como um especialista construiria.

[![Skill listada no diretório da Anthropic](site/assets/anthropic-listed.svg)](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory)
[![ChatGPT e Codex, standalone pelo GitHub](site/assets/openai-standalone.svg)](https://github.com/grippado/dump-this/releases/tag/v1.6.1)
[![Release v1.6.1](https://img.shields.io/badge/release-v1.6.1-15120f)](https://github.com/grippado/dump-this/releases/tag/v1.6.1)
[![MIT](https://img.shields.io/badge/license-MIT-15120f)](LICENSE)

[Site](https://grippado.github.io/dump-this/pt-BR/) · [Galeria](https://grippado.github.io/dump-this/pt-BR/#gallery) · [Marketplace](https://grippado.github.io/dump-this/pt-BR/marketplace/) · [Contribuir](CONTRIBUTING.pt-BR.md) · [English](README.md) | Português

O link de listagem abre o plugin no diretório de plugins da Anthropic (Community). Estar listado não é
selo de revisão nem endosso da Anthropic.

O selo do ChatGPT e Codex é nosso, não da OpenAI: o dump-this não está no diretório da OpenAI, e você instala pela
release do GitHub. [Por que ainda não foi publicado](https://grippado.github.io/dump-this/pt-BR/openai/).

## Contra a cara padrão

Peça uma página a um modelo e a tendência é vir a mesma página: hero centralizado com gradiente, três
cards iguais, a mesma voz. O dump-this escolhe o especialista que o trabalho pede (relatório, história,
slides, dashboard, documento, comparação, changelog ou landing), lê nas suas palavras até onde levar o
design e segue regras escritas: só dados reais, nenhum número ou citação inventados, contraste legível,
uso por teclado e tela de 360px.

O mesmo changelog fictício, pedido de três formas: classic, Mixxed Feel calma e confiança, Mixxed Feel
drama e urgência. São saídas salvas da skill; [como foram feitas](https://grippado.github.io/dump-this/examples/interpretations/).

![Três interpretações de um changelog fictício: um registro impresso sóbrio, uma linha do tempo verde-azulada e um lançamento em luz de palco](docs/assets/interpretations.jpg)

<table>
<tr><td width="50%"><a href="site/examples/changelog/index.html"><img src="site/examples/thumbs/changelog.jpg" alt="Exemplo de página de changelog"></a></td><td width="50%"><a href="site/examples/comparison/index.html"><img src="site/examples/thumbs/comparison.jpg" alt="Exemplo de página de comparação"></a></td></tr>
<tr><td width="50%"><a href="site/examples/doc/index.html"><img src="site/examples/thumbs/doc.jpg" alt="Exemplo de página de documento"></a></td><td width="50%"><a href="site/examples/landing/index.html"><img src="site/examples/thumbs/landing.jpg" alt="Exemplo de landing page"></a></td></tr>
</table>

## Começo rápido

**Claude Code**

```bash
claude plugin marketplace add grippado/dump-this
```

```bash
claude plugin install dump-this@dump-this
```

Invoque com `/dump-this:dump-this um relatório do que mudou nesta PR`, ou peça a página em palavras.
Atualize com `claude plugin update dump-this@dump-this`.

**Codex**

```bash
codex plugin marketplace add grippado/dump-this
```

```bash
codex plugin add dump-this@dump-this
```

Atualize com `codex plugin marketplace upgrade dump-this` seguido de `codex plugin add dump-this@dump-this`.

**claude.ai.** Instale pelo [diretório de plugins da Anthropic](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory): abra a listagem e selecione Add.
É a [versão Community](#listagem-na-anthropic-community), e segundo a Anthropic skills exigem a execução de código ligada.
Alternativa manual, com a skill completa: envie o
[`dump-this.zip`](https://github.com/grippado/dump-this/releases/download/v1.6.1/dump-this.zip), seguindo a
[ajuda da Anthropic sobre skills](https://support.claude.com/en/articles/12512180-use-skills-in-claude).

**ChatGPT.** O dump-this não está no diretório da OpenAI. Suba o
[`dump-this.zip`](https://github.com/grippado/dump-this/releases/download/v1.6.1/dump-this.zip): Plugins, aba Skills, Add, Upload from your computer. A opção de
subir skills depende do seu plano e workspace, e a OpenAI verifica cada upload antes de liberar. Só se o
seu não tiver upload de skill, use [`chatgpt/instructions.md`](chatgpt/instructions.md) como instruções de
um GPT personalizado ou Projeto.

Cada release traz o [`SHA256SUMS`](https://github.com/grippado/dump-this/releases/download/v1.6.1/SHA256SUMS). Veja as [notas da v1.6.1](https://github.com/grippado/dump-this/releases/tag/v1.6.1) e o
[`docs/pt-BR/agent.md`](docs/pt-BR/agent.md).

### Listagem na Anthropic Community

O [plugin listado](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory) é a versão Community: 1 skill e 17 agentes, só Markdown, JSON e PNG. Ela difere
do plugin completo acima: não tem o sorteador com seed do Mixxed Feel nem o validador de contrato, não
embute imagens que você envia e só entrega em Claude Artifact, ChatGPT Sites ou no arquivo HTML. Instale
uma das duas, não as duas. Detalhes em [`docs/pt-BR/community.md`](docs/pt-BR/community.md).

## Especialistas e Mixxed Feel

Os 17 especialistas são 8 de tipo de página, 6 de direção visual (classic, refined, bold, avant-garde,
Mixxed Feel e byos) e um Diretor, um Compositor e um Crítico. Um pedido comum usa dois guias curtos, sem
subagente. As rotas de especialistas e criativa rodam quando você pede.

**Mixxed Feel** recebe um ou dois sentimentos (calm, joy, urgency, trust, curiosity, drama) e uma
intensidade de 1 a 5, ou infere e te avisa. No plugin completo, um sorteador com seed faz a mesma seed e
as mesmas entradas darem as mesmas escolhas; o texto da página ainda varia entre execuções.

## Receitas, estilos e traga o seu

O dial tem quatro níveis: classic, refined, bold e avant-garde. Um Style Pack v1 local acrescenta seus
tokens, voz e regras de apresentação, e o especialista byos o aplica. Um design system privado nunca
precisa ser publicado. A direção Bring Your Own Style / DS como opção completa, com importação e catálogo,
está no [roadmap](docs/pt-BR/roadmap.md) e não está disponível. Detalhes em
[`docs/pt-BR/styles-and-recipes.md`](docs/pt-BR/styles-and-recipes.md). Valide um pacote com:

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

## HTML primeiro, publicação opcional

O resultado é um `index.html` seu. Antes de entregar, a skill pergunta onde publicar e oferece só o que o
harness consegue fazer: Claude Artifact, ChatGPT Sites, um servidor que você registrou, ou só o arquivo.
Nada é publicado antes da sua resposta, a não ser que o pedido já nomeie um destino permitido. Ela não
precisa de servidor, credenciais nem conta além da do seu harness, e não tem analytics. Veja
[privacidade](docs/pt-BR/privacy.md). Material interno de empresa segue
[as regras enterprise](skills/dump-this/recipes/enterprise.md).

## Vindo do `dump-this@dumps`

A skill morava dentro do repositório do publicador `dumps`. As instalações existentes de
`dump-this@dumps` continuam funcionando e atualizam por aquele marketplace. Instalações novas devem
usar `dump-this@dump-this` deste repositório. Não mantenha os dois habilitados.

## Contribuir

Receitas, pacotes de estilo e correções são bem-vindos por pull request. Comece por
[CONTRIBUTING.pt-BR.md](CONTRIBUTING.pt-BR.md) e veja o que existe no [marketplace](https://grippado.github.io/dump-this/pt-BR/marketplace/).

## Suporte, termos e licença

[Suporte](docs/pt-BR/support.md) · [Termos](docs/pt-BR/terms.md) · [Privacidade](docs/pt-BR/privacy.md) · MIT, veja [LICENSE](LICENSE).

## Créditos

Construído com [flux](https://grippado.github.io/flux/), acompanhado no
[Violeet](https://grippado.github.io/violeet/) e publicado, quando você escolhe, com o
[Dumps](https://grippado.github.io/dumps/). Nenhum deles é necessário para usar o dump-this.
