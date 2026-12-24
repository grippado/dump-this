# Roadmap (ainda não disponível)

Tudo nesta página é trabalho planejado. Nada disso existe na v1.4.0 e nada disso bloqueia essa release. Cada item sai separadamente, depois da primeira release, como um pull request próprio com entrada no changelog.

## O que existe agora

- O dial de estilo de quatro níveis: classic, refined, bold e avant-garde.
- Style Pack v1: um JSON Schema, um pacote de exemplo (`field-notes`) e o validador `tools/validate-style-pack.py`.
- Recipes como arquivos Markdown em `skills/dump-this/recipes/`.

## Preservação de imagens (LAB-523)

### Objetivo

Manter as imagens do material de origem quando a página é gerada, em vez de descartá-las.

### Escopo

Portar o trabalho do pull request #43 do repositório legado `grippado/dumps` para este repositório, como um novo pull request com entrada no changelog. O id existente LAB-523 é preservado. O pull request legado permanece intocado como referência e não é mesclado.

### Critérios de aceite

- O pull request neste repositório cita LAB-523 no título e na entrada do changelog.
- Uma página gerada mantém todas as imagens presentes na origem e registra um texto alternativo para cada uma.
- A página continua autocontida e funciona offline, sem buscar imagem remota na hora de ver.
- Nenhuma credencial, caminho pessoal ou imagem privada aparece no diff.
- As verificações do checklist do [`CONTRIBUTING.pt-BR.md`](../../CONTRIBUTING.pt-BR.md) passam.

### Situação

Não iniciado.

## Mixed Feel

### Objetivo

Deixar o usuário pedir uma sensação em vez de um nível de estilo, e deixar o agente transformá-la num design coerente.

### Escopo

- Entrada: sensações desejadas, o tipo de conteúdo, uma intensidade e a escolha entre seleção automática e expressa.
- Aleatoriedade reproduzível a partir de uma seed, para que a mesma seed dê o mesmo resultado.
- Variação em combinações de fontes, papéis de cor, composição, geometria, texturas, efeitos e movimento.
- Limites de contraste, uso por teclado, viewport de 360px e movimento reduzido.
- Um estilo explícito citado pelo usuário é sempre respeitado e nunca substituído.

### Critérios de aceite

- A mesma seed e a mesma entrada produzem as mesmas escolhas de design.
- Toda página gerada mantém ao menos 4,5:1 de contraste no texto normal, funciona com teclado, não tem rolagem horizontal a 360px e desliga o movimento sob `prefers-reduced-motion`.
- Um pedido que cita um estilo ou nível produz esse estilo, sem variação do Mixed Feel por cima.
- As sensações, a intensidade e a seed escolhidas aparecem no colofão da página.

### Situação

Não iniciado.

## Bring Your Own Style / DS

### Objetivo

Fazer do Bring Your Own Style / DS a sexta direção de estilo, para que um time aplique seu próprio design system sem publicá-lo.

### Escopo

- Um manifesto de pacote versionado: id com namespace, versão, autoria, licença, compatibilidade, tokens, sensações, regras e prévia.
- Recipes estruturais feitas de partes combináveis.
- Um validador de esquema para o manifesto, mais exemplos.
- Um catálogo OSS estático curado, alimentado por pull request.
- Um smoke test de instalação, fixação de versão e rollback.
- Sem scripts remotos ou desconhecidos, e sem exposição de um design system privado.

### Critérios de aceite

- Um manifesto sem qualquer campo obrigatório falha na validação com uma mensagem clara.
- Dois pacotes com o mesmo id em namespaces diferentes podem coexistir.
- O smoke test instala um pacote, fixa a versão, atualiza e reverte, num perfil descartável, e a versão fixada permanece igual após um upgrade que falha.
- Pacotes e recipes não contêm código executável, e o validador rejeita qualquer referência a script remoto.
- Um pacote privado é usado a partir de um caminho local e nada no fluxo o envia nem o grava no catálogo.
- O índice do catálogo é estático, gerado a partir de arquivos revisados em pull requests.

### Situação

Não iniciado.
