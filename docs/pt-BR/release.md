# Release

O release é manual de propósito. Nenhum workflow deste repositório cria tag, publica release, pacote
ou entrada de marketplace; o `scripts/release-check.sh` falha se algum dia um fizer isso. Quem é dono
do repositório executa cada passo abaixo.

## Antes da tag

1. Parta de um checkout limpo da `main`.
2. Rode `scripts/release-check.sh`. Ele confere a versão em todo lugar (`plugin.json`, os dois manifests do Claude, a skill e o site, todos com o mesmo SemVer; isso permite ao Claude exibir a versão declarada, e a interface do claude.ai ainda não foi validada), os guardrails, a paridade
   dos docs, o site gerado, a página de amostra e o site em 360px, se o build do dist é
   reproduzível, e uma instalação limpa mais um upgrade e rollback a partir da `v1.3.0`, da `v1.4.0`, da `v1.4.1`, da `v1.5.0`, da `v1.5.1` e da `v1.6.0` no
   Claude Code e no Codex, com `dump-this@dump-this` e com `dump-this@dumps`, em perfis descartáveis.
   O bundle Community em `community/dump-this` é regenerado pelo `scripts/build-community.py` e
   checado quanto a drift pelo mesmo script, então leva a nova versão sozinho.
3. Renomeie `[Unreleased]` no `CHANGELOG.md` para a versão e a data, num commit só disso.

## Tag e release

1. Crie uma tag anotada `vX.Y.Z` nesse commit e envie.
2. Rode `scripts/build-dist.sh` e crie o release no GitHub com `dump-this.zip`,
   `dump-this-openai.zip`, `dump-this-chatgpt.txt` e `SHA256SUMS`.
3. Confira que os checksums dos arquivos enviados batem com o `SHA256SUMS`.

## Depois do release

- No repositório `dumps`, uma pull request separada move o pin do `dump-this@dumps` da `v1.3.0`
  para a tag nova. Até lá esse marketplace continua servindo a árvore antiga, idêntica.
- Depois que a release estiver publicada, ajuste `RELEASE_TAG` em `scripts/build-site.py` e rode o
  script, para a landing apontar os assets novos. Só faça isso depois que os assets existirem.
- As submissões aos catálogos (diretório do Claude, plugins da OpenAI) são passos separados, cada
  um aprovado por conta própria.
- A compatibilidade com `dump-this@dumps` e com as URLs legadas dura no mínimo 2 releases e 60 dias,
  o que for mais longo.

## Rollback

- Antes da tag: nada é público, descarte o branch.
- Depois da tag: marque o release do GitHub como pré-release ou apague, e publique uma versão de
  correção. Não mova nem reuse uma tag que alguém possa ter fixado.
- Pin do `dumps`: reverta a pull request do pin. Clientes fixados mantêm a árvore anterior.
