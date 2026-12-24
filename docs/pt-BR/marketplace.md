# Catálogo do Creative Marketplace

[English](../marketplace.md)

O catálogo é a lista legível por máquina do que o mantenedor revisou e publicou: receitas de página, direções
de estilo e style packs. Ele fica em `marketplace/` neste repositório. Não faz parte da skill, de nenhum ZIP
nem do bundle Community, e a skill funciona sem ele.

## O que há nele

- `marketplace/items.json`: uma entrada por item com id, tipo, versão, autoria, licença, compatibilidade,
  etiquetas e os arquivos que o compõem. `marketplace/schema.json` é o contrato.
- `marketplace/packs/`: arquivos Style Pack v1 que só existem no catálogo.
- `marketplace/snapshot/v1.json`: gerado. Traz o texto de cada arquivo com o SHA-256, um `itemSha256` por
  versão de item e um `snapshotId` do conjunto.

Todo item é escrito pelo mantenedor. Não há números de download, avaliação ou popularidade.

## Versões e checksums

Uma versão publicada nunca muda. Conteúdo novo pede um SemVer novo em `items.json`, e as versões antigas
continuam no snapshot. O CI compara o snapshot com o da branch base e recusa alteração ou remoção.

O checksum de um arquivo é o SHA-256 dos bytes UTF-8, igual ao arquivo do repositório. `itemSha256` é o
SHA-256 do JSON canônico (chaves ordenadas, sem espaços) de id, tipo, versão, autoria, licença,
compatibilidade e o caminho, tipo de mídia e checksum de cada arquivo.

## O que é recusado

O build recusa HTML ativo, manipuladores de evento, URLs de script, blocos de código, comandos de shell,
endereços fora de uma lista curta, caminhos de máquina, e-mails, caracteres de controle e bidirecionais,
symlinks, arquivos grandes, licenças fora da allowlist, ids repetidos e itens que não combinam com a versão
atual da skill.

Esses filtros não provam que um texto é seguro. A defesa é a revisão humana de cada pull request e a regra de
que o cliente trata o texto do catálogo como dado que só molda a apresentação.

## Publicar uma mudança

Edite o arquivo de origem ou crie um, ajuste a versão em `marketplace/items.json` e rode:

```bash
python3 -I scripts/build-marketplace.py
```

```bash
bash tests/marketplace-gate.sh
```

Uma receita ou guia de estilo do bundle Community é fonte do catálogo, então mudá-la também pede uma versão
nova do item.
