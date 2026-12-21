# WEAPON REFERENCE (silhouette inspiration only)
All names, stats and behaviour are fictional. Real firearms are used purely as a silhouette cue for the procedural models in `ServerStorage/ModelFactory/Weapons.luau`; no construction or operating details are reproduced.

| Config id | Silhouette family | Notes |
|---|---|---|
| VG7 | AR carbine, long handguard | flat top rail, tube stock, curved magazine |
| T9, ARX | AR carbine, short handguard | |
| KR47 | AK-style | wood furniture, banana magazine, gas tube |
| LW2, NIGHTGLASS | scoped bolt rifle | scope with lens, bolt handle, bipod |
| H14 | DMR | AR receiver + optic |
| B12 | pump shotgun | wood pump, tube magazine |
| STORMLINE, HAILSTORM | box-magazine shotgun | |
| HAMMERFALL, BULWARK | box-fed LMG | heat shield, carry handle, bipod |
| HORNET, SIDEWINDER | SMG | suppressor, stick magazine, wire stock |
| P9, MK4, WHISPER | pistol | slide + frame |
| THUNDERCLAP, BEACON, FIREBREAK, ARCCOIL | generic special | PLACEHOLDER shapes |

Part budget: 6-23 parts per gun (viewmodel budget 150). Real meshes: set `meshId` in Config/Weapons (artSwap handles loading).

## E15 additions (27 weapons; ids stable, names fictional)
Each reuses the art mesh of its family (Art library) and may carry a colour finish (Config/Weapons `finish`: tan, olive, grey, arctic). Display names are in Localization (`weapon.<ID>`).

| Config id | Silhouette family | Class |
|---|---|---|
| FALCON | pistol (slide + frame) | pistol |
| VIPER | pistol (slide + frame) | pistol |
| STINGER | pistol (slide + frame) | pistol |
| TRIAD | pistol (slide + frame) | pistol |
| RANGER45 | pistol (slide + frame) | pistol |
| BULLDOG | pistol (slide + frame) | pistol |
| WARDEN | pistol (slide + frame) | pistol |
| HAWKEYE | scoped bolt rifle | sniper |
| TALON | DMR | sniper |
| LONGBOW | DMR | sniper |
| SPECTRE | scoped bolt rifle | sniper |
| REAPER | scoped bolt rifle | sniper |
| FROSTLINE | scoped bolt rifle | sniper |
| KODIAK | heavy scoped bolt rifle, bipod (x1.4) | sniper |
| COYOTE | pump shotgun | shotgun |
| WARDOG | pump shotgun | shotgun |
| SAWBACK | pump shotgun | shotgun |
| RIOT8 | pump shotgun | shotgun |
| BRUISER | pump shotgun | shotgun |
| HELLHOUND | box-magazine auto shotgun | shotgun |
| TEMPEST | box-magazine auto shotgun | shotgun |
| SABER | AR carbine | assault |
| VANTAGE | AR carbine | assault |
| IRONCLAD | AR carbine | assault |
| TYPHOON | AK-style | assault |
| GRIZZLY | AK-style | assault |
| PALADIN | AR carbine | assault |

