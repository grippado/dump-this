# Publicação enterprise e interna

Enterprise é uma camada de entrega e de audiência, não um tipo de página nem um nível de estilo. O
especialista e o estilo pedidos continuam definindo a página. Peça explicitamente, ou diga que o
material precisa ficar dentro da empresa:

```text
Crie um relatório enterprise de incidente para o time de segurança. Precisa ficar dentro da empresa.
```

## O que a skill faz nesse modo

- Usa só material da empresa que você pode usar e que a audiência pode ler, e mantém segredos, tokens
  e cookies de sessão fora da página, dos links e dos nomes de arquivo.
- Oferece só destinos que passam pela fronteira da organização: um publicador nativo na conta de
  trabalho ativa cuja audiência bate com os leitores, ou um publicador self-hosted cujo adapter confirma
  uma origem da organização protegida por SSO ou VPN.
- Nunca volta para um host pessoal, uma conta de consumidor, um Site público nem um artefato hospedado
  não aprovado. Sem destino aprovado, mantém o HTML no seu workspace e pergunta onde a organização
  permite a entrega.
- Nunca pede que você cole credenciais no chat e mantém requisições de terceiros e analytics fora das
  páginas internas, a menos que a organização aprove.
- Uma página oculta ou fora da listagem não é controle de acesso.

## Publicadores nativos

Artefatos do Claude for Work (Team e Enterprise) são compartilhados dentro da organização. Um Site novo
do ChatGPT é privado por padrão, e a publicação pública no Enterprise exige permissão do workspace. A
skill confirma a conta ativa e a audiência que a plataforma informa antes de dizer que uma página foi
publicada.

## Publicadores self-hosted

A skill traz um adapter para o [dumps](https://github.com/grippado/dumps). A instalação, a proteção
por SSO ou VPN, a autenticação do admin e a separação entre as origens de artefato e de admin estão na
documentação do dumps, e as regras que a skill segue estão em
[`publishers/dumps-enterprise.md`](../../skills/dump-this/publishers/dumps-enterprise.md). Mantenha
hostnames, chaves e políticas da organização em configuração local gerenciada, não num repositório
público.

As regras completas estão em [`recipes/enterprise.md`](../../skills/dump-this/recipes/enterprise.md).
