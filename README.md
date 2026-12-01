# Korczak World

Projeto Roblox administrado pelo GitHub e construído com [Rojo](https://rojo.space/), sem depender do Roblox Studio.

## Escopo atual

Somente **Korczak World**, o universo crossover, está sendo desenvolvido. Outer Pirates, Soul Hunter, Grimoire Killer e Korczak Souls ficam fora da implementação atual. Nenhum perfil, nível, item, moeda ou progresso será compartilhado com esses futuros mundos.

A experiência atual inicia no lobby visual. O avatar original da conta Roblox é apresentado no centro, sem personagem substituto e sem movimentação controlável. A Etapa 1 fornece a fundação do jogador e o lobby; a Etapa 2 adiciona os sistemas fundamentais de RPG.

## Etapa 2 implementada

- Perfil atualizado para schema 2 com migração preservando os dados existentes: Ouro, Gemas, conquistas, habilidades desbloqueadas/equipadas e resgates únicos de missões.
- Progressão preserva XP por nível `5L² + 10L + 20`, limite 1.000 e três pontos por nível.
- Atributos têm efeitos derivados no servidor: Vida `100 + Vitalidade×12 + Defesa×2`; Energia `100 + Energia×15`; dano `1 + Força×0,015`; redução `min(Defesa×0,003, 65%)`; velocidade `clamp(16 + Agilidade×0,08, 16, 24)`; regeneração `2 + Energia×0,08`.
- Catálogo com cinco raridades, armas, armaduras, acessórios, consumíveis e materiais; bônus de equipamento e requisitos de nível.
- Economia de Ouro/Gemas, compras validadas no servidor, consumíveis, habilidades com custo/requisito e quatro espaços, missões com recompensas resgatáveis uma única vez, conquistas e tabelas de drop ponderadas.
- Remotes limitados por frequência e sem parâmetros de recompensa fornecidos pelo cliente. Ações são salvas antes da confirmação.
- Execução dos efeitos de habilidades em combate, NPCs que entregam missões e drops físicos ficam conectados à Etapa 3, quando o mundo jogável existir.

## Etapa 1 implementada

### Estrutura Rojo
- `default.project.json` mapeia Workspace, ReplicatedStorage, ServerScriptService e StarterPlayerScripts.
- O projeto Rojo inclui somente os dois scripts de servidor e o script de lobby necessários nesta etapa.
- Os scripts antigos da ilha e do combate permanecem no repositório, mas não são incluídos no DataModel publicado.
- `src/ReplicatedStorage/KorczakConfig.lua` centraliza o modo de execução, identidade do mundo, DataStore e atributos.
- `src/ServerScriptService/KorczakWorldProfileService.lua` administra o perfil persistente.
- `src/ServerScriptService/KorczakCore.server.lua` inicializa o palco, avatar, remotes e ciclo de sessão.
- `src/StarterPlayer/StarterPlayerScripts/KorczakLobby.client.lua` controla a interface e câmera de apresentação.

### Perfil e persistência
- DataStore exclusivo: `KorczakWorld_Profile_v1`.
- Chave individual por UserId e versão de esquema.
- Aquisição atômica de bloqueio de sessão por `UpdateAsync`.
- Renovação do bloqueio, autosave, três tentativas de gravação e liberação somente depois de salvar.
- Gravações serializadas por jogador para impedir snapshots concorrentes fora de ordem.
- Alterações feitas pelo lobby (anotações, atributos e roupas) só recebem confirmação depois de uma gravação persistente bem-sucedida; falhas no autosave encerram a sessão para evitar continuar acumulando progresso sem proteção.
- Falha ao carregar ou perda do bloqueio encerra a sessão para impedir sobrescrita de dados.
- Perfil inicial contém XP total, nível derivado, pontos de atributo, cinco atributos configuráveis, inventário, equipamentos, objetivos, missões, histórico de atividades, anotações privadas e IDs de roupa.
- O serviço expõe operações internas de servidor para adicionar/remover itens, equipar/desequipar, atualizar objetivos e missões e registrar atividade; nenhum cliente pode conceder itens ou progresso diretamente.
- XP, quantidades e IDs de roupas são validados como valores inteiros finitos dentro dos limites. Equipamentos órfãos são removidos durante a normalização do perfil.
- A interface apresenta o inventário, espaços de equipamento, objetivos, missões e histórico usando o snapshot validado enviado pelo servidor.
- O perfil não utiliza o DataStore legado `CombatProgression_v1`.

### Progressão básica
- Nível derivado do XP total, com limite configurável.
- Fórmula inicial: `5L² + 10L + 20` de XP por nível.
- Três pontos de atributo por nível conquistado.
- Distribuição validada no servidor entre Força, Defesa, Vitalidade, Agilidade e Energia.
- Os atributos são persistidos e seus valores derivados são calculados no servidor pela Etapa 2.

### Avatar e lobby
- Avatar real da conta, com rig R15.
- Personagem centralizado em um pedestal, imobilizado no servidor.
- Câmera Scriptable e controles de movimento desativados no cliente.
- Interface adaptável para computador e telas móveis.
- Sinalização explícita ao cliente quando o perfil termina de carregar, inclusive em conexões lentas.
- Cinco áreas do menu: Personagem, Inventário, Anotações, Objetivos e Missões.
- Personalização inicial de camisa e calça por IDs do catálogo Roblox; ID 0 preserva a peça original da conta.
- Anotações privadas salvas no perfil.
- Inventário e equipamentos leem os dados persistidos; objetivos, missões e histórico exibem registros reais quando os sistemas de conteúdo os atualizarem. Sem conteúdo cadastrado, exibem estados vazios.

## Isolamento

O código compartilhável no futuro não implica dados compartilhados. Cada mundo futuro deverá ter seu próprio identificador, DataStore, esquema e chaves. Nesta etapa, somente Korczak World possui perfil e persistência.

## Auditoria de integridade da Etapa 1

A revisão adicional corrigiu gravações concorrentes do perfil, validação de XP/quantidades/IDs de roupa, referências de equipamento órfãs e truncamento de texto UTF-8. O lobby só confirma alterações depois de salvar com sucesso; se o autosave falhar, a sessão é encerrada para não continuar acumulando progresso sem persistência.

A validação da progressão testa as transições e os limites matemáticos dos 1.000 níveis, além das verificações estruturais de isolamento, remotes, perfil e interface.

## Validação

O workflow executa:
1. `tools/validate_project.py`: regressões dos arquivos legados preservados.
2. `tools/validate_korczak_stage1.py`: verificações estruturais da Etapa 1.
3. `tools/validate_korczak_stage2.py`: validação dos sistemas e fórmulas da Etapa 2.
3. Inspeção e conversão dos arquivos Prisma3D.
4. Build Rojo.
5. Publicação automática quando a mensagem do commit contém `[publish]`.

Os arquivos legados ainda documentam que recursos, caches, fragmentos, cristais e contratos são registrados na antiga Ilha do Horizonte, mas esses sistemas não estão incluídos no projeto Rojo atual.

A validação automatizada não substitui testes de jogabilidade em um cliente Roblox publicado. O comportamento real do DataStore, aparência do avatar, câmera, roupa e desempenho ainda precisam ser observados em sessão publicada.

## Limites conhecidos desta etapa
- A personalização usa IDs numéricos de camisa e calça, não um navegador visual do catálogo.
- Efeitos dos atributos no combate, catálogo de itens, conteúdo de objetivos/missões e teleporte para um lugar jogável separado pertencem às etapas seguintes.
- O card do Korczak World permanece como indicação de desenvolvimento; o mundo jogável ainda será implementado.
- O avatar e a interface precisam de verificação prática em dispositivos diferentes.

## Automação

Cada push para `main` executa validação e build Rojo, gerando `game.rbxlx` como artefato do GitHub Actions.

Commits contendo `[publish]` também acionam a publicação automática do place, usando os secrets:
- `ROBLOX_API_KEY`
- `ROBLOX_UNIVERSE_ID`
- `ROBLOX_PLACE_ID`

Nunca coloque a chave de API diretamente nos arquivos do projeto.

## Próximas etapas
- Etapa 3: mundo jogável, combate, animações, execução de habilidades, NPCs, inimigos, chefes e multiplayer.
- Etapa 4: conteúdo, crafting, raids e progressão avançada.
- Etapa 5: acabamento, otimização, segurança e testes de lançamento.
## Ícones PNG do lobby

Os oito ícones em `assets/icons/` são enviados ao Roblox Open Cloud pelo workflow quando a variável `ROBLOX_ASSETS_ENABLED` está definida como `true`. Os IDs retornados são gravados em `src/ReplicatedStorage/KorczakIconAssets.lua` antes do build Rojo.
