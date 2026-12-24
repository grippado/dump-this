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

## Mixxed Feel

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
- Um pedido que cita um estilo ou nível produz esse estilo, sem variação do Mixxed Feel por cima.
- As sensações, a intensidade e a seed escolhidas aparecem no colofão da página.

### Situação

Na skill, em `main`, ainda não lançado. `recipes/mixxed-feel.md` recebe uma ou duas sensações, o tipo de conteúdo, uma intensidade e a escolha automática ou expressa, e roda o sampler com seed ao lado da skill (`mixxed-feel/sample.py` com `mixxed-feel/library.json`). A mesma seed e as mesmas entradas dão as mesmas escolhas. Um estilo explícito nunca é variado, a menos que a pessoa peça um overlay, e o overlay só varia textura, efeitos, movimento e ritmo. Não está no texto de instruções do ChatGPT, que não tem espaço sob o limite de 8.000 caracteres. Os agentes Director, Composer e Critic, os 8 especialistas de receita e 6 de estilo e a galeria comparativa continuam protótipos fora da skill (`prototypes/mixxed-feel`). O contrato ArtDirection v1 (`spec/art-direction/v1`) e o sampler têm testes. Bring Your Own Style / DS não foi iniciado.

## Especialistas de direção criativa

### Objetivo

Transformar as oito personas de receita existentes em especialistas distribuídos e adicionar seis especialistas visuais: Classic, Refined, Bold, Avant-garde, Mixxed Feel e Bring Your Own Style / DS (sobre o Style Pack v1, mantendo o schema e as URLs). São dois eixos, não 48 agentes: um especialista de receita mais um visual por página, com Director, Composer e Critic só quando preciso. O Mixxed Feel funciona como escolha direta e como overlay em qualquer receita e estilo, então 8 receitas por 6 especialistas visuais dão 48 combinações, cada uma com várias interpretações coerentes.

A âncora aprovada da landing para este trabalho, exibida só como roadmap: "O estilo é só o começo. Dê sua cara a cada dump." (em inglês, sem tradução literal: "Remix the feel. Bring your own creative direction to every dump.")

### Escopo

- Um diretor criativo headless opcional, como subagente ou subcomando nativo do Codex e do Claude Code, com fallback inline em qualquer cliente.
- O diretor recebe um prompt em prosa com a intenção, a audiência, a emoção primária e secundária, a intensidade, receita mais estilo, e os tokens ou o design system que o usuário autorizou.
- Ele devolve um contrato `ArtDirection` versionado: invariantes (conteúdo, marca, legibilidade, acessibilidade), graus de liberdade, um conceito e elemento-assinatura derivados do próprio conteúdo, uma direção concreta por seção, papéis de cor, tipo, ritmo, grid, interação e movimento, restrições e uma seed.
- O Composer aplica o contrato. O Critic checa coerência, originalidade e acessibilidade e itera dentro de um orçamento.
- A seed reproduz os graus de liberdade do contrato. Não promete um modelo determinista.
- Limites: sem agentes recursivos, sem executar código de um pack, sem publicação por um especialista e sem vazar um brief privado.

### Critérios de aceite

- O schema `ArtDirection` v1 tem validador e três exemplos válidos.
- Uma demonstração usa o mesmo conteúdo com três interpretações e mostra o prompt de cada uma.
- Um teste mostra que o fallback inline produz um contrato válido quando não há subagente.
- Um teste mostra que o laço do Critic para no orçamento.
- Testes de guardrail mostram nenhuma chamada de rede, nenhuma chamada de publicação e nenhum brief privado na saída.
- Os arquivos Style Pack v1 e suas URLs continuam validando sem mudança.

### Status

Na skill, em `main`, ainda não lançado. Dezessete especialistas (8 de receita, 6 de estilo, e Director, Composer e Critic) saem de uma fonte, `tools/specialists.json`, em dois formatos: `skills/dump-this/specialists/` dentro da skill, então os dois ZIPs os levam, e `agents/` como subagentes do Claude Code só com leitura, chamados `dump-this:<id>`. `recipes/specialists.md` define três rotas: por padrão a skill lê os guias de receita e de estilo inline, sem subagente; a rota de especialistas os roda como subagentes quando a pessoa pede especialistas pelo nome; a rota criativa (Mixxed Feel, overlay, sensações nomeadas, direção criativa) acrescenta o sampler, o Director, o Composer e o Critic, com fallback inline onde o harness não tem subagentes. O validador e o schema do ArtDirection v1 vão na skill. Uma demo estática com o mesmo conteúdo fictício em três interpretações (Classic e duas direções Mixxed Feel, com os prompts) está em `prototypes/mixxed-feel/demo/`. Não feito: agentes personalizados nativos do Codex (o Codex recebe os arquivos portáteis e inicia um subagente a partir deles), e um teste do laço do Critic num cliente real.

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
