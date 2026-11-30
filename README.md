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
- Lago em bacia escavada no nordeste, cachoeira conectada à lâmina d'água e rio sinuoso prolongado até o oceano.
- Bosques, floresta úmida, vegetação costeira e vegetação rural.
- Estrada principal, trilhas secundárias e rotas de acesso a regiões isoladas.
- Ilha secundária rochosa com altura de terreno própria e ruína posicionada sobre a superfície.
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

As construções são montadas por peças ancoradas no servidor e posicionadas a partir da altura calculada do terreno. A distribuição de vegetação usa zonas de proteção para reduzir sobreposição com bairros, edifícios e áreas de circulação. Os habitantes principais foram posicionados em seus bairros e edifícios correspondentes.

### Etapa 3: sociedade, autonomia e ecossistemas

- 20 habitantes nomeados, com profissões, personalidades, facções, residências, locais de trabalho e áreas sociais.
- Rotinas independentes por horário: trabalho, patrulha, convivência e descanso, com decisões periódicas, deslocamento por waypoints calculados pelo PathfindingService e marcha procedural de braços e pernas.
- Reação a ameaças: guardas se aproximam para responder a inimigos, enquanto moradores procuram abrigo.
- Ciclo de dia e noite de 48 minutos reais, integrado aos horários dos habitantes e à iluminação.
- Conversas contextuais, rumores regionais, conhecimento limitado ao ambiente de cada personagem e relações individuais por jogador.
- Facções com reputação individual: Conselho do Porto, Cartógrafos, Vigias, Ferreiros, Pescadores, Mercadores, Comunidade Rural, Construtores, Escola do Dojo, Erveiros e Moradores.
- Interações de NPCs entre si durante períodos sociais, com falas e estados observáveis.
- Fauna distribuída por habitat: galinhas e ovelhas na fazenda, cervos e coelhos na floresta, cães e gatos nos assentamentos, gaivotas no litoral e peixes no lago.
- Comportamentos distintos para pastar, vagar, fugir de jogadores, aproximar-se de pessoas e nadar ou voar; animais terrestres usam rotas navegáveis e movimentos procedurais de patas, enquanto aves e peixes movimentam asas e caudas.
- NPCs e animais são controlados pelo servidor; os habitantes não dependem de comandos do jogador para cumprir suas rotinas.

Os vínculos e reputações são registrados por jogador e persistidos pelo perfil unificado descrito na etapa 5. A rotina diária e o comportamento dos habitantes continuam sendo simulados no servidor, sem salvar a posição momentânea de cada NPC.
 
### Sistemas existentes preservados

O script também mantém os sistemas já presentes no projeto: diálogos e missões, coleta de fragmentos e cristais, inimigos R15, moedas, XP, mensagens, pontos de interesse, rotinas autônomas e fauna. 


### Etapa 4: exploração, missões e conteúdo

- Diário de campo com registro individual de oito locais: farol, gruta, mirante, moinho, ruínas, lago, povoado pesqueiro e ilhota.
- Recompensas de exploração em moedas e experiência, contabilizadas por jogador.
- Quatro esconderijos com recompensas únicas por jogador.
- Coleta ambiental de ervas medicinais, madeira à deriva e sucata, com contagem individual no perfil do jogador.
- Quadro de contratos com duas atividades independentes: eliminar três Corsários da Névoa e dois Guardiões das Ruínas.
- Progresso dos contratos integrado ao crédito de eliminações do servidor; pagamento é retirado no quadro após cumprir os objetivos.
- HUD com diário de campo, descobertas, materiais coletados e progresso dos contratos.
- Descobertas, recursos, caches, fragmentos, cristais e contratos são registrados nos atributos persistidos do perfil unificado da etapa 5.


### Etapa 5: polimento, integração e validação

- Perfil persistente unificado no DataStore já utilizado pela progressão, preservando compatibilidade com os dados antigos de XP.
- Salvamento e carregamento de moedas, XP, missões, progresso de objetivos, fragmentos, cristais, contratos, descobertas, regiões visitadas, recursos, tesouros únicos, reputação de facções e relações com habitantes.
- Carregamento do perfil protegido por bloqueio de sessão atômico no DataStore; um segundo servidor não assume um perfil ainda ativo.
- Renovação periódica do bloqueio, salvamentos periódicos e novas tentativas de gravação; o bloqueio só é liberado após salvamento confirmado.
- Se o perfil não puder ser carregado ou o bloqueio for perdido, a sessão é encerrada para evitar progresso não persistido ou sobrescrita de dados.
- Tesouros únicos da Gruta da Maré e do patinho dourado agora usam registros persistentes por jogador.
- Inimigos R15 aparecem na altura calculada do terreno e tentam recriar o modelo automaticamente se a geração falhar.
- HUD de exploração reorganizado dinamicamente em telas estreitas para evitar sobreposição entre diário e painel de missão.
- Validação estrutural automatizada antes do build Rojo, verificando arquivos essenciais e pontos de integração de perfil, missões e HUD.
- Build Rojo e publicação continuam automatizados pelo GitHub Actions.

**Limites de validação:** a automação verifica invariantes de integração e o build Rojo. Ela não substitui testes de jogabilidade em um cliente Roblox. Os habitantes e animais continuam sendo modelos compostos por peças, sem animações articuladas; a navegação por waypoints depende da malha navegável gerada pelo Roblox. Aparência, colisões, desempenho, missões completas e comportamento real do DataStore ainda precisam ser observados em uma partida publicada.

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
