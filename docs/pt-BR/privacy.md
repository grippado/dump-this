# Privacidade

[English](../privacy.md) | Última atualização: 2026-12-27

Esta página descreve o que o dump-this faz com dados. Vale para a skill dump-this, suas duas versões (o plugin completo e a versão Community) e o servidor de catálogo opcional da edição OpenAI. Não vale para o assistente de IA nem para os serviços que você usa ao redor dele.

## Resumo

A skill do dump-this não coleta dados. As únicas chamadas que ele pode fazer em seu nome, na edição OpenAI, estão descritas em
[Servidor de catálogo opcional](#servidor-de-catálogo-opcional-edição-openai). O mantenedor opera esse servidor na
Cloudflare, então dados de rede dessas chamadas chegam à Cloudflare e podem ser vistos pelo mantenedor, como descrito lá. Por padrão, a skill não envia ao autor cópia dos seus pedidos, arquivos ou páginas, e não tem sistema de contas, analytics nem telemetria. Uma página só sai do seu assistente quando você escolhe um destino de forma explícita. Aí o operador desse destino a recebe e a processa, e esse operador pode ser você, um terceiro ou o mantenedor deste projeto.

## O que é o dump-this

O dump-this é uma skill: instruções em Markdown e JSON que o seu assistente de IA lê. O plugin completo também traz dois pequenos helpers em Python (`mixxed-feel/sample.py` e `mixxed-feel/validate.py`) que rodam na sua própria máquina. Nenhum importa módulo de rede, e uma verificação neste repositório falha se algum importar.

## O que ele lê e escreve

- Ele lê o que você entrega ao assistente para a página: o seu pedido, a conversa e os arquivos ou imagens que você anexar. Isso pode conter dados pessoais, conforme o que você fornecer.
- Ele escreve um arquivo HTML. O próprio dump-this não guarda nada. O arquivo fica onde o seu assistente o salva, ou onde você o publica, e você pode abrir, editar ou apagar.

## Plugin completo e versão Community

- **Plugin completo:** também pode entregar a um publicador que você escolher, como um servidor Dumps pela linha de comando ou pelo conector do `dumps` (o servidor pode ser seu, de um terceiro ou um que o mantenedor opera), e tem uma etapa local de preparo de imagens e os helpers do Mixxed Feel acima. Uma página gerada pode carregar uma biblioteca de um CDN público, fixada numa versão exata, só quando a página precisar de uma. Quando alguém abre essa página, o navegador dessa pessoa faz uma requisição ao CDN. A receita prefere nenhuma biblioteca.
- **Versão Community:** só Markdown e JSON, sem scripts. Ela instrui o assistente a não usar biblioteca externa. A própria skill Community não envia nada a nenhum serviço externo. Ela oferece apenas o arquivo HTML simples, o Claude Artifact quando o host é o Claude e o ChatGPT Sites quando o host é o ChatGPT ou o Codex. O Artifact e o Site são nativos desses hosts: o próprio host os cria na sua conta, pelos termos dele, e só se você escolher esse destino.

## Publicar é opcional

A skill pergunta onde publicar e não publica diante de um pedido ambíguo, inclusive um que só diga para compartilhar. O arquivo HTML é sempre uma opção. Quando você escolhe um destino de forma explícita, a página vai para esse destino, e quem o opera recebe e processa o HTML pelos termos, pela política de privacidade e pelos controles de acesso daquele serviço. Se você escolher uma instância que o mantenedor opera, o mantenedor recebe a página como operador desse destino, não por meio do dump-this. O dump-this não acrescenta cópia extra, rastreador nem segundo destino.

## Servidor de catálogo opcional (edição OpenAI)

A edição OpenAI do plugin pode acrescentar um servidor de catálogo de receitas e estilos, somente leitura. O mantenedor o mantém em `https://dump-this-mcp.gripp.link/mcp` desde 2026-12-26, na Cloudflare. Nenhuma release publicada do dump-this inclui ainda a edição que o chama, mas o endereço é público e qualquer pessoa pode chamá-lo. Esta seção descreve o servidor em [`mcp/`](catalog-server.md) como publicado.

- **O que é enviado:** o assistente chama o servidor quando você pede para navegar ou buscar no catálogo, escolhe um item dele, pergunta qual combinação
  serve, nomeia sensações para uma página ou pede Mixxed Feel ou uma direção criativa. Um pedido só com um estilo
  nomeado não chama. A chamada leva ids de itens, versões, a versão da skill, o tipo de item, a posição e o tamanho da página, etiquetas, objetivos e sensações fixos e palavras-chave curtas de design. A skill instrui a nunca enviar a sua conversa, arquivos, conteúdo ou qualquer coisa sobre você. O servidor recusa outros campos, mas não controla o que o assistente decide colocar numa palavra-chave.
- **Finalidade:** devolver os itens públicos que você pediu e limitar abuso.
- **O que o servidor guarda:** o código não grava log de pedidos, não tem banco, não tem contas nem cookies e não chama outro serviço. Workers Logs, Logpush e tail consumers estão desligados neste Worker.
- **Quem mais processa dados:** o servidor roda na Cloudflare, que processa metadados de rede como o endereço do cliente, mantém registros de segurança e de uso agregado pelos termos dela e conta pedidos por endereço durante um minuto para limitá-los. Para recusar rajadas, o servidor também conta pedidos por endereço em janelas de 10 segundos; o endereço pode ficar na memória de uma instância em execução até outros endereços o empurrarem para fora ou a instância terminar, no máximo 1.000 por vez. Quando a chamada vem de um assistente hospedado, o endereço costuma ser o daquele serviço, não o seu.
- **O que o mantenedor consegue ver:** pelo painel e pela API da Cloudflare, totais e dados amostrados dos pedidos a este endereço, como caminho, método, status e tempo de CPU; as telas de segurança da Cloudflare também podem mostrar endereços de clientes. Ao testar ou investigar um problema, o mantenedor também pode acompanhar um fluxo ao vivo dos pedidos (`wrangler tail`), que mostra cabeçalhos, inclusive o endereço do cliente, e dados de localização. Isso foi feito em conferências em 2026-12-26 e 2026-12-27, e só foram guardados resultado, status, método e tempos.
- **Retenção:** este projeto não define retenção para os registros da Cloudflare, que seguem a política dela. Em 2026-12-26 a API de analytics da Cloudflare declarava 90 dias para os totais de invocação de Workers. A retenção dos demais dados da Cloudflare não foi verificada. Isto não é uma promessa de que não há logs.
- **Seu controle:** o catálogo é opcional. Desligue a conexão ou use o ZIP comum e a skill funciona com os arquivos que carrega.

## Seu assistente e outros serviços

O assistente que roda o dump-this (por exemplo Claude, ChatGPT ou Codex) processa a sua conversa pelos próprios termos e pela própria política de privacidade. Esta página não descreve como esses serviços tratam dados, então leia as políticas deles.

## Issues e contato

Dúvidas vão para o [GitHub Issues](https://github.com/grippado/dump-this/issues). As issues são públicas e regidas pelos termos do GitHub, então não cole dados pessoais, segredos nem conteúdo privado ali. O autor não divulga um email pessoal para este projeto.

## Mudanças

Esta página é versionada junto com o repositório. O histórico mostra cada mudança.
