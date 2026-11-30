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
- The punch motion is currently procedural; the FBX files in the repository are source assets and are not yet imported Roblox animation assets.

Combat combo timing updated: one activation plays punch 1 (0.30s), punch 2 (0.30s), then returns to guard (0.40s). [publish]

Combat controls: each click triggers one punch. First click = punch 1 (1.00s); second click = punch 2 (1.00s). While the Combat tool is equipped, combat poses replace locomotion poses. During a punch, the guard layer is suspended and the full-body punch pose takes control, then guard resumes at the end. [publish]
