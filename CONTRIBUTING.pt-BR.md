# Contribuindo

`dump-this` é uma skill: recipes em Markdown, alguns manifests JSON e um validador de pacotes de
estilo. Não há etapa de build.

## Estrutura

| Caminho | O que é |
|---|---|
| `skills/dump-this/` | A skill: `SKILL.md`, `recipes/`, `style-packs/` |
| `.claude-plugin/` | Manifest do plugin do Claude Code e o marketplace `dump-this` |
| `plugin.json`, `.agents/plugins/` | Manifest e marketplace do plugin do Codex |
| `commands/` | Comando legado `/dump-this` |
| `chatgpt/` | Instruções compactas para um GPT personalizado ou Projeto |
| `tools/validate-style-pack.py` | Validador do Style Pack v1 (apenas biblioteca padrão do Python) |
| `scripts/`, `tests/` | Gate de versão e testes de instalação isolados |
| `site/`, `docs/` | Landing pages e docs, em inglês e pt-BR |

## Alterando a skill

1. Edite os arquivos em `skills/dump-this/`.
2. Atualize a versão em todos os lugares onde ela aparece: `plugin.json`, o frontmatter do `SKILL.md` e
   os dois pontos em `site/skill/index.html`. O `scripts/check-version.sh` falha quando divergem.
3. Rode as verificações:

```bash
bash scripts/check-version.sh
```

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

```bash
bash tests/version-gate.sh
```

4. Para provar os caminhos de instalação e upgrade em perfis descartáveis, rode `tests/install-sandbox.sh`.
   Ele nunca toca no seu `~/.claude` ou `~/.codex` reais e precisa das CLIs `claude` e `codex`.

```bash
bash tests/install-sandbox.sh all --from v1.3.0 --to HEAD
```

## Contribuir com um pacote de estilo

Um pacote é um único arquivo JSON. É dado declarativo não confiável: só tokens, voz e regras. Sem
código, sem scripts remotos, sem URLs para buscar em tempo de execução. A licença é obrigatória, para o
pacote e para cada recurso incluído.

1. Copie `skills/dump-this/style-packs/field-notes.json` para um arquivo novo e altere `id`,
   `metadata` e `examples`.
2. Edite os tokens de design e as diretrizes da marca localmente.
3. Rode o validador:

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

4. Abra um pull request. Pacotes públicos ficam em `skills/dump-this/style-packs/`. Um design system
   privado fica na sua máquina e nunca é enviado.

O passo a passo completo está em [`docs/pt-BR/styles-and-recipes.md`](docs/pt-BR/styles-and-recipes.md).

## Contribuir com uma recipe

Uma recipe é um arquivo Markdown em `skills/dump-this/recipes/`. Ela ensina o agente a fazer um tipo de
página. Deve dizer quando se aplica, a estrutura da página, o que nunca fazer e o piso de acessibilidade
que compartilha com o `base.md` (contraste, teclado, 360px, movimento reduzido). Não pode conter
credenciais, hosts pessoais nem dependência de qualquer publicador.

## Catálogo curado

Hoje o catálogo é o conjunto de arquivos deste repositório, revisados por pull request. Um índice
estático de catálogo separado está no roadmap e ainda não existe. Veja [`docs/pt-BR/roadmap.md`](docs/pt-BR/roadmap.md).

## Pull requests

- Mantenha os docs em inglês e pt-BR em sincronia.
- Não adicione credenciais, analytics nem dependência obrigatória de algum publicador à skill.
- Conventional Commits com prefixo de emoji, em inglês.

### Checklist

Rode estes comandos antes de abrir o pull request:

```bash
bash scripts/check-version.sh
```

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

```bash
python3 -I scripts/check-guardrails.py
```

```bash
python3 -I scripts/check-docs-parity.py
```

```bash
bash tests/sample-page-gate.sh
```

```bash
shellcheck -S warning -x scripts/*.sh tests/*.sh
```
