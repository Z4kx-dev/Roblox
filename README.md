# Roblox

Projeto Roblox gerenciado pelo GitHub e construído com [Rojo](https://rojo.space/).

## Estrutura

- `default.project.json`: configuração do projeto Rojo.
- `src/ServerScriptService/`: scripts executados no servidor.
- `.github/workflows/deploy.yml`: build automático e publicação.

## Ilha do Horizonte

O mapa é gerado proceduralmente no servidor por `src/ServerScriptService/IslandWorld.server.lua`, sem depender do Roblox Studio.

### Etapa 1: geografia e terreno

- Ilha principal irregular com aproximadamente 1.500 studs de diâmetro.
- Costa com enseadas, praias, trechos rochosos e penínsulas.
- Relevo contínuo com colinas, vales, encostas e cadeia de montanhas baixas a leste.
- Lago elevado no nordeste, cachoeira principal, rio sinuoso e pequenas quedas d'água.
- Bosques, floresta úmida, vegetação costeira e vegetação rural.
- Estrada principal, trilhas secundárias e rotas de acesso a regiões isoladas.
- Ilha secundária rochosa com ruína antiga.
- Distribuição regional preparada para porto ao sul, vila central, povoado pesqueiro a sudoeste, fazendas ao norte, floresta e lago a nordeste, montanhas a leste e ruínas em áreas isoladas.

A topografia é criada com células de terreno do Roblox Terrain e variação matemática de elevação, em vez de uma plataforma circular plana.

### Etapa 2: arquitetura e construções

- Núcleo central com taverna, ferraria, cartografia, casa do conselho, mercado, dojo e residências.
- Porto comercial com capitania, mercado de peixe, armazéns, estaleiro, cais ampliado, guindaste, amarrações e barco atracado.
- Povoado pesqueiro do sudoeste com casas próprias e galpão de redes.
- Núcleo rural ao norte com casa de fazenda, celeiro e moinho.
- Farol de alvenaria com galeria, lanterna, escadaria externa e casa do faroleiro.
- Ruínas do Eclipse ampliadas, com colunata, arco, runas e portal.
- Gruta da Maré com entrada rochosa, túnel, cristais e baú.
- Mirante elevado, passarela, praça pavimentada, fonte, bancos e placas regionais.
- Construções com variação de dimensões, telhados, materiais, fachadas, varandas, portas, janelas, vigas e mobiliário interno específico por função.

As construções são montadas por peças ancoradas no servidor e posicionadas a partir da altura calculada do terreno. Os habitantes principais foram reposicionados para seus bairros e edifícios correspondentes.

### Sistemas existentes preservados

O script também mantém os sistemas já presentes no projeto: NPCs e diálogos, missões, coleta de fragmentos e cristais, inimigos R15, moedas, XP, mensagens e pontos de interesse. 

## Automação

Cada push para `main` executa o Rojo e gera `game.rbxlx`, disponível como artefato do GitHub Actions.

Commits contendo `[publish]` no início ou no corpo da mensagem também acionam a publicação automática do place, usando os secrets do repositório.

Secrets necessários:
- `ROBLOX_API_KEY`
- `ROBLOX_UNIVERSE_ID`
- `ROBLOX_PLACE_ID`

Nunca coloque a chave de API diretamente nos arquivos do projeto.

## Controles

- Toque duas vezes em W, A, S ou D para executar dash na direção correspondente.
- Espaço ou seta para cima: pular.
- Ctrl: alternar entre andar e correr.
- O sistema inclui animações procedurais de movimento, compatíveis com os rigs suportados pelo projeto.

## Combate

- Equipe a ferramenta `Combate` para entrar na postura de guarda.
- Clique ou toque na tela para executar a sequência de golpes.
- As curvas originais de animação Prisma3D são reconstruídas a partir dos keyframes e reproduzidas localmente nos personagens R15.
