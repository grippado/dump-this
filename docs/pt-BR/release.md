# Release

O release é manual de propósito. Nenhum workflow deste repositório cria tag, publica release, pacote
ou entrada de marketplace; o `scripts/release-check.sh` falha se algum dia um fizer isso. Quem é dono
do repositório executa cada passo abaixo.

## Antes da tag

1. Parta de um checkout limpo da `main`.
2. Rode `scripts/release-check.sh`. Ele confere a versão em todo lugar, os guardrails, a paridade
   dos docs, o site gerado, a página de amostra e o site em 360px, se o build do dist é
   reproduzível, e uma instalação limpa mais um upgrade e rollback a partir da `v1.3.0` e da `v1.4.0` no
   Claude Code e no Codex, com `dump-this@dump-this` e com `dump-this@dumps`, em perfis descartáveis.
3. Renomeie `[Unreleased]` no `CHANGELOG.md` para a versão e a data, num commit só disso.

## Tag e release

1. Crie uma tag anotada `vX.Y.Z` nesse commit e envie.
2. Rode `scripts/build-dist.sh` e crie o release no GitHub com `dump-this.zip`,
   `dump-this-openai.zip`, `dump-this-chatgpt.txt` e `SHA256SUMS`.
3. Confira que os checksums dos arquivos enviados batem com o `SHA256SUMS`.

## Depois do release

- Rode o smoke real a partir das tags publicadas: `tests/remote-smoke.sh vANTERIOR vNOVA`. Ele para antes de
  qualquer instalação se uma tag não existir no remoto, depois instala do GitHub em perfis descartáveis para
  Claude Code e Codex, com `dump-this@dump-this` e `dump-this@dumps` (um marketplace local chamado `dumps`
  apontando para a tag remota, sem tocar o repositório `dumps`), atualiza para a tag nova e faz rollback.
  Também confere que os perfis reais não mudaram.

- No repositório `dumps`, uma pull request separada move o pin do `dump-this@dumps` da `v1.3.0`
  para a tag nova. Até lá esse marketplace continua servindo a árvore antiga, idêntica.
- As submissões aos catálogos (diretório do Claude, plugins da OpenAI) são passos separados, cada
  um aprovado por conta própria.
- A compatibilidade com `dump-this@dumps` e com as URLs legadas dura no mínimo 2 releases e 60 dias,
  o que for mais longo.

## Rollback

- Antes da tag: nada é público, descarte o branch.
- Depois da tag: marque o release do GitHub como pré-release ou apague, e publique uma versão de
  correção. Não mova nem reuse uma tag que alguém possa ter fixado.
- Pin do `dumps`: reverta a pull request do pin. Clientes fixados mantêm a árvore anterior.
