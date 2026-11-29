# Roblox

Projeto Roblox gerenciado pelo GitHub e construído com [Rojo](https://rojo.space/).

## Estrutura

- `default.project.json`: configuração do projeto Rojo.
- `src/ServerScriptService/`: scripts executados no servidor.
- `.github/workflows/deploy.yml`: build automático e publicação opcional.

## Automação

Cada push para `main` executa o Rojo e gera `game.rbxlx`, disponível como artefato da execução do GitHub Actions.

A publicação no Roblox fica protegida por padrão para evitar substituir o place antes de o projeto estar pronto. Para publicar manualmente, abra **Actions > Build and publish Roblox place > Run workflow** e marque `Publish this build to Roblox`.

Para habilitar publicação automática em todo push, crie a variável de repositório `ROBLOX_AUTO_PUBLISH` com o valor `true` em **Settings > Secrets and variables > Actions > Variables**.

Secrets necessários:
- `ROBLOX_API_KEY`
- `ROBLOX_UNIVERSE_ID`
- `ROBLOX_PLACE_ID`

Nunca coloque a chave de API diretamente nos arquivos do projeto.
