# Bundle Community

`community/dump-this/` é uma segunda forma, menor, da mesma skill, feita para o diretório de
plugins do Claude. O diretório escaneia as submissões e recusa scripts, HTML, hooks e qualquer
instrução para baixar ou rodar código, então o repositório completo não pode ser submetido como
está. Esta pasta pode.

Ela é gerada, nunca escrita à mão. O `scripts/build-community.py` lê a skill canônica e os 17
especialistas, copia por allowlist e aplica uma lista curta de trocas exatas de texto. Se um
arquivo canônico mudar por baixo de uma troca, o build falha em vez de adivinhar. O CI e o
`scripts/release-check.sh` rodam `scripts/build-community.py --check`, então a pasta não se
afasta da fonte e não existe uma segunda cópia para manter.

## O que tem nela

- `README.md`, `LICENSE` (MIT) e um manifest SemVer em `.claude-plugin/plugin.json` com a mesma
  versão da raiz. O manifest também lista as URLs de documentação, suporte, política de privacidade e
  termos de serviço que o diretório lê, vindas do `catalog.json`; cada uma aponta para uma página deste
  repositório.
- A skill, as receitas, o guia de estilo, o contrato do Style Pack v1 e o pack de exemplo.
- Os 17 especialistas, na forma portátil ao lado da skill e como subagentes nativos do Claude Code.
- A biblioteca e o schema do Mixxed Feel.
- O ícone.

Só Markdown, JSON e PNG entram. O `scripts/check-community.py` garante isso, junto com os limites
de tamanho (500 KiB de texto, 256 KiB por arquivo, 512 arquivos), a paridade de versão, os 17
especialistas nas duas formas, a ausência de comandos, blocos de código, credenciais e endereços
fora de uma lista curta, e que todo arquivo citado no texto existe dentro do bundle.

## O que muda em relação ao plugin completo

- O Mixxed Feel é descrito em prosa e as escolhas saem da leitura da biblioteca, na própria
  conversa. O sampler Python com seed e o validador de contrato existem só no plugin completo, então
  uma página do bundle Community não se reproduz a partir de uma seed. O bundle diz isso no próprio
  texto.
- Imagens que o usuário fornece não são embutidas, porque isso exige uma ferramenta que o bundle
  não carrega. A página marca onde cada imagem entraria.
- A publicação vai por Claude Artifact, ChatGPT Sites ou pelo arquivo HTML. O publicador `dumps` e a
  rota self-hosted pertencem ao plugin completo.

O plugin completo não muda. Seus arquivos, seus manifests e os assets da release são os mesmos.

## Compatibilidade

Instale um dos dois, não os dois. Eles trazem o mesmo nome de skill e os mesmos agentes, então os
dois juntos mostrariam cada um em dobro. Trocar de um para o outro significa remover o primeiro.

O plugin completo continua instalando de `grippado/dump-this` como `dump-this@dump-this` e
`dump-this@dumps`. Ter a pasta no repositório não acrescenta nada a essa instalação: o Claude Code
lê `skills/` e `agents/` na raiz, não a pasta aninhada.

## Por que uma pasta permanente

O diretório guarda o repositório e o caminho do plugin de uma submissão, e nenhum dos dois muda
depois. O caminho é `community/dump-this`. Ele fica fora de `skills/`, `agents/`, `commands/` e
`hooks/` de propósito, para que nenhuma ferramenta que varre essas pastas o encontre. Não leva
`marketplace.json`, então não cria um segundo marketplace.

## Antes de uma submissão

O bundle precisa estar numa tag. O formulário pede o repositório, o branch ou a tag e o caminho do
plugin; o auto-publish fica desligado. A pasta chega primeiro na `v1.6.0`; a `v1.5.1` e as anteriores não a
contêm. As URLs de listagem no manifest chegam primeiro na `v1.6.1`, então a submissão aponta para essa tag ou uma posterior. A release é um passo separado,
com aprovação própria, e nada neste repositório submete coisa alguma.
