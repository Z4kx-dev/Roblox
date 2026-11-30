# Roblox

Projeto Roblox gerenciado pelo GitHub e construído com [Rojo](https://rojo.space/).

## Estrutura

- `default.project.json`: configuração do projeto Rojo.
- `src/ServerScriptService/`: scripts executados no servidor.
- `.github/workflows/deploy.yml`: build automático e publicação opcional.

## Ilha do Horizonte

O mapa principal é gerado por `src/ServerScriptService/IslandWorld.server.lua` e inclui:

- Ilha circular com aproximadamente 990 studs de diâmetro e oceano ao redor.
- Vila costeira, praça, taverna, casas mobiliadas, oficina, armazém e posto de vigia.
- Porto com cais, barco de pesca, guindaste, bóias e iluminação.
- Farol, floresta, mirante elevado, ruínas ancestrais e gruta com cachoeira.
- Habitantes com interações, três missões, fragmentos colecionáveis e inimigos R15 com perseguição e ataque.
- Segredos exploráveis, incluindo um baú antigo, um patinho dourado e um portal adormecido para futuros mundos do crossover.
- HUD de missões e moedas em `IslandHUD.client.lua`.

O cenário é criado em runtime no servidor. Não exige Roblox Studio. As missões concedem moedas e XP integrados à progressão de combate.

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

## Controles mobile

- Raio: dash na direção do movimento do joystick; parado, executa dash para frente.
- Corredor: alterna corrida.
- Cadeado: alterna Shift Lock, alinha o personagem à câmera e mostra a mira central.
- Salto: botão personalizado. O botão padrão de pulo do Roblox é ocultado.
- Defesa: segure o botão de escudo para bloquear; solte para baixar a guarda.
- Os controles ficam agrupados no canto superior direito. O slot de combate e o botão de defesa ficam próximos à região inferior central.

## Combat

- Equip the `Combate` tool to enter the existing guard stance.
- Activate the equipped tool by clicking or tapping anywhere in the game to perform the two-hit sequence.
- The sequence alternates between the first right-hand punch and the second left-hand punch.
- The two original Prisma3D punch curves are reconstructed from the extracted keyframes and rendered locally for every visible R15 character, including the training opponent.
- Punch 1 uses its source duration of 0.90s; punch 2 uses its source duration of 0.60s. Each activation triggers one punch, alternating between the two.
- The FBX files remain source assets; they are not uploaded Roblox animation assets.
