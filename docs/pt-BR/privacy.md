# Privacidade

[English](../privacy.md) | Última atualização: 2026-12-24

Esta página descreve o que o dump-this faz com dados. Vale para a skill dump-this e suas duas versões, o plugin completo e a versão Community. Não vale para o assistente de IA nem para os serviços que você usa ao redor dele.

## Resumo

O dump-this não coleta dados. O autor não opera servidor, sistema de contas, analytics nem telemetria para ele, e não recebe seus pedidos, arquivos, páginas nem dados de uso por meio dele.

## O que é o dump-this

O dump-this é uma skill: instruções em Markdown e JSON que o seu assistente de IA lê. O plugin completo também traz dois pequenos helpers em Python (`mixxed-feel/sample.py` e `mixxed-feel/validate.py`) que rodam na sua própria máquina. Nenhum importa módulo de rede, e uma verificação neste repositório falha se algum importar.

## O que ele lê e escreve

- Ele lê o que você entrega ao assistente para a página: o seu pedido, a conversa e os arquivos ou imagens que você anexar. Isso pode conter dados pessoais, conforme o que você fornecer.
- Ele escreve um arquivo HTML. O próprio dump-this não guarda nada. O arquivo fica onde o seu assistente o salva, ou onde você o publica, e você pode abrir, editar ou apagar.

## Plugin completo e versão Community

- **Plugin completo:** também pode usar um publicador self-hosted que você opera (a linha de comando ou o conector do `dumps`), uma etapa local de preparo de imagens e os helpers do Mixxed Feel acima. Uma página gerada pode carregar uma biblioteca de um CDN público, fixada numa versão exata, só quando a página precisar de uma. Quando alguém abre essa página, o navegador dessa pessoa faz uma requisição ao CDN. A receita prefere nenhuma biblioteca.
- **Versão Community:** só Markdown e JSON, sem scripts. Ela instrui o assistente a não usar biblioteca externa e oferece o Claude Artifact, o ChatGPT Sites ou o arquivo HTML simples como destinos.

## Publicar é opcional

A skill pergunta onde publicar e não publica diante de um pedido ambíguo. O arquivo HTML é sempre uma opção. Se você escolher um destino, a página vai para esse serviço e é guardada e tratada pelos termos e pela política de privacidade dele. O autor não recebe cópia.

## Seu assistente e outros serviços

O assistente que roda o dump-this (por exemplo Claude, ChatGPT ou Codex) processa a sua conversa pelos próprios termos e pela própria política de privacidade. Esta página não descreve como esses serviços tratam dados, então leia as políticas deles.

## Issues e contato

Dúvidas vão para o [GitHub Issues](https://github.com/grippado/dump-this/issues). As issues são públicas e regidas pelos termos do GitHub, então não cole dados pessoais, segredos nem conteúdo privado ali. O autor não divulga um email pessoal para este projeto.

## Mudanças

Esta página é versionada junto com o repositório. O histórico mostra cada mudança.
