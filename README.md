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

## Controles de movimento

- Toque duas vezes em W, A, S ou D para executar dash na direção correspondente.
- Espaço ou seta para cima: pular.
- Ctrl: alternar entre andar e correr.
- O sistema inclui animações procedurais para dash, pulo e corrida, compatíveis com R6 e R15.

## Mobile controls

- Lightning icon: directional dash with increased forward travel.
- Runner icon: toggle sprint.
- Lock icon: toggle Shift Lock, align the character with the camera, and show a centered aiming reticle.
- Mobile controls are smaller and positioned in the upper-right corner. The mobile jump button is removed; the standard Roblox jump control remains available.

## Combat

- Equip the `Combate` tool to enter the existing guard stance.
- Activate the equipped tool by clicking or tapping anywhere in the game to perform the two-hit sequence.
- The sequence alternates between the first right-hand punch and the second left-hand punch.
- The two original Prisma3D punch curves are reconstructed from the extracted keyframes and rendered locally for every visible R15 character, including the training opponent.
- Punch 1 uses its source duration of 0.90s; punch 2 uses its source duration of 0.60s. Each activation triggers one punch, alternating between the two.
- The FBX files remain source assets; they are not uploaded Roblox animation assets.
