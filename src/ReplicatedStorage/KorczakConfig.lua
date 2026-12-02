-- Configuração central do Korczak World.
return {
 RuntimeMode="Lobby",
 GameId="KorczakWorld",
 WorldDataStore="KorczakWorld_Profile_v1",
 ProfileSchemaVersion=2,
 SessionLockSeconds=180,
 SessionRenewInterval=60,
 AutosaveInterval=120,
 MaxLevel=1000,
 StatPointsPerLevel=3,
 MaxNotesLength=2000,
 MaxStatValue=10000,
 MaxGold=2000000000,
 MaxGems=2000000000,
 MaxInventorySlots=200,
 -- Preencher com os IDs reais dos cinco Produtos de Desenvolvedor no painel Creator.
 GemProducts={[50]=0,[100]=0,[250]=0,[500]=0,[1000]=0},
 StatDefinitions={
  {key="Strength",label="Força"},
  {key="Defense",label="Defesa"},
  {key="Vitality",label="Vitalidade"},
  {key="Agility",label="Agilidade"},
  {key="Energy",label="Energia"},
 },
}
