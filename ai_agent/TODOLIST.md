# TODO LIST — DST Mod Warly

## Phase 1 — Fondations

- [x] **1. Créer la structure du mod**
  - [x] `modinfo.lua`, `modmain.lua` minimal (print de debug), arborescence `scripts/components/` et `scripts/prefabs/`

- [x] **2. Patcher les stats de base de Warly**
  - [x] Hunger 200, supprimer hunger drain +20% — via `AddPrefabPostInit("warly", ...)` + `if inst.components.hunger then`
  - [x] Vider les items de départ vanilla (potatoes/garlic) — on remettra le crockpot à l'étape 13

- [x] **3. Supprimer les mécaniques vanilla**
  - [x] Retirer les recettes de spiced foods et les items (grindingmill, seasoningstation) de la liste Warly — via `GLOBAL.AllRecipes` (recettes : `portablespicer_item`, `portableblender_item`, `spicepack`)
  - [x] Supprimer le fast fire-cooking de Warly — via `RemoveTag("expertchef")` dans `AddPrefabPostInit`

---

## Phase 2 — Mémoire alimentaire FIFO

- [x] **4. `scripts/warly_config.lua`**
  - [x] Constantes : seuils jours (35, 70), valeurs N (2/3/4), malus (0.25 par occurrence)
  - [x] Liste des plats exclusifs (pour le bonus +15 faim plus tard)

- [x] **5. `scripts/components/warly_foodmemory.lua`**
  - [x] Queue FIFO de taille N, `RememberFood`, `GetOccurrences`, `GetMultiplier`
  - [x] N dynamique selon `TheWorld.state.cycles`
  - [x] `OnSave` / `OnLoad`

- [x] **6. Branchement sur Warly**
  - [x] `AddPrefabPostInit("warly", ...)` : patcher `foodmemory` vanilla en proxy (GetFoodMultiplier → 1, GetMemoryCount → notre queue, RememberFood → no-op)
  - [x] Brancher le multiplier via `eater.custom_stats_mod_fn`
  - [x] Speeches liés aux occurrences : override des SAME_OLD via `oneat` listener (SAME_OLD_1/2/4/5 → mult 0.75/0.5/0.25/0.0) — `GLOBAL.GetString` requis dans le sandbox mod

- [x] **7. Hook sur `Eater:Eat` au niveau instance**
  - [x] Si `GetMultiplier == 0` : retourner false sans consommer + message de refus
  - [x] Override `PrefersToEat` (pas `Eat`) + listener `wonteatfood` pour le speech SAME_OLD_5

- [x] **7bis. Option: modification des multiplicateurs par l'utilisateur du mod**
  - [x] Creer les options dans modinfo.lua
  - [x] Brancher les options dans le code


---

## Phase 3 — Affichage HUD mémoire

- [x] **8. Widget HUD sous la jauge de faim**

  **8a. Valider la visibilité de base**
  - [x] Widget minimaliste : `Text("HUD OK")` rouge dans `AddClassPostConstruct` pour confirmer position + exécution du callback
  - [x] Vérifier que le widget apparaît bien sous le badge santé

  **8b. Sync serveur → client (données de la queue)**
  - [x] `net_string` côté serveur **à l'intérieur** du guard `if inst.components.eater` (GLOBAL.net_string requis)
  - [x] Mise à jour après chaque `RememberFood` dans `oneat`
  - [x] Envoi état initial via `DoStaticTaskInTime(0)` après `AddComponent`
  - [x] Receiver côté client dans le widget (`GLOBAL.net_string`)
  - [x] Validé : queue reçue correctement après chaque repas

  **8c. Affichage des slots**
  - [x] N slots avec fond `status_clear_bg`/`backing` + contour `status_meter`/`frame` + icône `Image`
  - [x] Rafraîchir sur `warlymemqueueupdate` (déféré `DoStaticTaskInTime`)
  - [x] Rafraîchir sur `cycleschanged`
  - [x] Cacher en mode fantôme (`SetGhostMode`)
  - [x] Compatibilité Combined Status : ancrage sur `heart_pos` avec offset fixe

  **8d. Option mod**
  - [x] Option position verticale HUD (`hud_y_offset`) dans `modinfo.lua` — dropdown 80→200, défaut 116
  - [x] Option ON/OFF dans `modinfo.lua` pour afficher/cacher le widget entièrement

- [x] **9. Option mémoire alimentaire**
  - [x] N= default (2,3 ou 4 selon avancement du jeu), ou 2,3 ou 4 fixe
---

## Phase 4 — Plats exclusifs

- [x] **10. Modifier les plats vanilla existants** (via override dans modmain)
  - [x] Implémenter la restriction "cuisinables par Warly uniquement" sur tous les plats exclusifs (tâches 9 et 10)
  - [x] `moqueca` — ajuster recette et stats
  - [x] `monstertartare` — hunger 62.5 → 75 (via `AddPrefabPostInit`)
    - [x] Recette (session 13) : ≥ 1 vraie viande de monstre (`monstermeat`/`_cooked`/`_dried`) + `tags.monster >= 2` + pas d'inedible — avant, 4 durians suffisaient (comportement vanilla). Priorité laissée à 30 volontairement (50/50 avec surfnturf & co si fillers toxiques)
  - [x] `glowberrymousse` — recette vanilla **conservée telle quelle** (1 wormlight ou 2 wormlight_lesser + 2 fruit value) — décision prise en session 11, la mention "1 glowberry value" de CONTENT.md venait d'une confusion : "glow berry" n'est que le nom d'affichage du plat, pas un ingrédient existant en jeu (corrigé dans CONTENT.md)
    - [x] Durée du sort (`wormlight_light_greater`) corrigée à `TUNING.TOTAL_DAY_TIME` (1 jour, au lieu de 2 jours vanilla) — voir TECHNICAL.md "wormlight, saison 2"
    - [x] Décroissance lumière custom : fenêtre fixe de 60s avant extinction (indépendante de la durée totale, synchronisée serveur→client via `net_ushortint`) — voir TECHNICAL.md pour le détail et pourquoi une fenêtre fixe plutôt qu'un pourcentage
  - [x] `bonesoup` → bone bouillon — stats identiques vanilla, warly_only + cookpot
  - [x] `nightmarepie` → grim galette — recette : 2 nightmare fuels + `tags.veggie >= 1` (plus de potato/onion requis), HP 1 → 5 (via `AddPrefabPostInit`)
  - [x] `frogfishbowl` → fish cordon bleu — priority 35 (> surfnturf 30), durée `buff_moistureimmunity` day_time → TOTAL_DAY_TIME (via `AddPrefabPostInit` + `edible.oneaten` wrapper + `debuffable:GetDebuff` + `timer:SetTimeLeft`)
  - [x] `gazpacho` → asparagazpacho — `edible.temperatureduration` → TOTAL_DAY_TIME (via `AddPrefabPostInit`) — ⚠️ le post-init manquait en réalité jusqu'à la session 13 (durée restée à 300 s vanilla), ajouté et validé (480 s)
  - [x] `voltgoatjelly` → volt goat chaud-froid — recette : horn + 1 sweetener + 1 frozen, sanité 10 → 5, durée `buff_electricattack` → TOTAL_DAY_TIME (même pattern que frogfishbowl)

- [x] **11. Créer les plats vraiment nouveaux** (patterns vanilla réutilisés)
  - [x] Preliminary: icons and images
   - [x] Get the 5 non-DST icons and convert to .tex
   - [x] Get the 5 non-DST icons and put put them in a zip `warly_dishes_food.zip`
  - [x] `spicy burger` — `temperature = HOT_FOOD_BONUS_TEMP` (pattern `dragonchilisalad`), icône "Steamed ham sandwich" (TO BE GIVEN)
    - [x] Prefab (`scripts/prefabs/warly_dishes.lua`), recette, stats, buff +40°C 480 s
    - [x] STRINGS : `STRINGS.NAMES.SPICYBURGER`, description d'inspection, réplique de Warly (aucun texte défini actuellement → nom manquant probable en jeu)
  - [x] `sweet smoothie` — `AddDebuff("buff_workeffectiveness")` (pattern spice sucre/honey crystals), icône "Iced Tea". Create prefab, and strings
  - [x] `salted cod soup` — `AddDebuff` speed (à vérifier le prefab vanilla disponible), icône "Tropical bouillabaisse". Create prefab, and strings
  - [x] `spiky fruit rolls` — `AddDebuff("buff_attack")` (pattern spice chili), icône "Nettle rolls", code `spikyrolls`. Create prefab, and strings 
  - [x] `roasted vegetables` — `AddDebuff("buff_playerabsorption")` (pattern spice garlic), icône "Feijoada". Create prefab, and strings 
  - [x] `salted caramel crepes` — feeding, base `freshfruitcrepes` modifiée, icône `freshfruitcrepes`. Create prefab, and strings 
  - [x] `scary parmentier` — feeding, base `potatosouffle` modifiée, icône `potatosouffle`. Create prefab, and strings

- [x] **12. Bonus Warly sur ses plats exclusifs**
  - [x] +15 faim : via `custom_stats_mod_fn` si le plat est dans la liste config
  - [x] x1.5 durée des effets : via `AddPrefabPostInit` sur chaque plat — wrapper `edible.oneaten` (pas `oneatenfn` !) → `debuffable:GetDebuff(name)` → `timer:SetTimeLeft("buffover", duration * 1.5)` (pattern établi en étape 10 pour frogfishbowl et voltgoatjelly)
  - [x] Tests autre perso : pas bonus faim sur plats spéciaux Warly, pas bonus durée sur plats spéciaux Warly
  - [x] durée des effets en option du mod : 1.0, 1.5 (default) ou 2.0

- [x] **13. Toggle plats mangeables par tous**
  - [x] Retirer la restriction Wigfrid/Wurt sur les plats Veggie/Meat

---

- [x] **13bis. divers en retard**
  - [x] Modifier recette spiky fruit rolls : 2 pomegranate, 1 cactus, no non-edible

## Phase 5 — Items spéciaux et départ

- [x] **14. Chef Pouch**
  - [x] Container 8 slots, spoilage x0.5, équipable uniquement par Warly
  - [x] Autre perso : incapable de craft et équiper chef pouch

- [x] **15. Portable Crock Pot**
  - [x] Vérifier ce que vanilla fournit déjà (`portablecookpot_item`)
  - [x] Ajuster coût (2 marbles / 6 coals / 6 twigs) et cook duration (70%)
  - [x] Portable cookpot : ouvrir + cuisiner les recettes normales ouverts à tous (recettes exclusives Warly toujours bloquées via `warly_only`)
    - Craft, pose (deploy) et démontage (dismantle) restent réservés à Warly (`masterchef`)
    - Piste : retirer le tag `mastercookware` du prefab `portablecookpot` (débloque RUMMAGE/STORE dans `actions.lua` et COOK dans `componentactions.lua` stewer), puis re-bloquer le démontage via `inst.candismantle = function(inst, doer) return doer:HasTag("masterchef") end` (vérifié par `componentactions.lua` portablestructure). Craft (`builder_tag`) et pose (`deployable.restrictedtag`) ne dépendent pas de ce tag → inchangés
  - [x] Recettes Warly dans n'importe quel crockpot, y compris archive crockpot 

- [x] **16. Objects de départ**
  - [x] Mettre citrouille, oeuf, tomate, oignon (1 exemplaire de chaque)
  - [x] Remettre dans les items de départ (remplace la liste vide de l'étape 2)
  - [x] Option Chef Pouch en objet de départ

--- 

## Phase 6 — Duplication de plats

- [x] **17. Indicateur visuel**
  - [x] Tests avec 5 exemplaires de plat pour Warly (tous plats, toute expérience)
  - [x] Sur le crockpot: au-dessus à droite. Après cuisson. Aussi pour Jellybeans
  - [x] Réglage fin position différents types de crockpot

- [x] **17bis. Créer le système de duplication**
  - [x] Création de la table de mémoire des plats cuisinés depuis le début sur ce monde
  - [x] Implémentation formule hasard 1/2/3/4/5 plats à expérience sur ce plat max
  - [x] Implémentation croissance linéaire des chances de duplication en suivant l'expérience sur ce plat
  - [x] Autre perso : pas de possibilité de dupliquer plats crockpot

- [x] **18. Option mod pour la duplication**
  - [x] Implémenter option avec 10/20/default/100
  - [x] Implémenter option "OFF" pour ne pas avoir cette mécanique

---

## Phase 7 — Tests finaux

- [x] **19. Tests divers**
  - [x] ~~Phrases sur les plats vanilla~~ (SAME_OLD liés aux occurrences — fait en Phase 2)
  - [x] Phrases sur les nouveaux plats (fait en étape 11) 
  - [x] Refaire tests nourriture préférée Warly et peremption (orange/rouge)
  - [x] Plats 2/3/4 dépend de l'âge de Warly, pas du monde
  - [x] Interférences HUD avec sacs et lune...
  - [x] Vérifier bugs !
  - [x] Supprimer code non nécessaire (commenté, et éventuellement non commenté -> fonctions et variables obsolètes etc.)
  - [x] Autres tests nécessaires pour le mod en général ?

- [x] **19bis. Various late modifications**
  - [x] Modmain divisé en plusieurs + tests
  - [x] Modifier description Steam: sujet Klei forum,  1ère phrase (par exemple "A simpler, more balanced Warly: no more spice grinding, a visible food memory, and 15 reworked dishes")



--- 

# Phase 8 - présentation du mod, visuels

- [x] **20. Images pour le mod**
  - [x] Icone du mod sur Steam 
  - [x] Icône du mod dans la modlist DST. 

- [x] **21. Documentation**
  - [x] Document word sur toutes les modifs du mod (repas simplifié) -> cf content. Ajouté/retiré au fur et à mesure. Introduction, mémoire, epices -> plats et descriptions, plats multiples, QoL/divers. 
  - [x] Document word/excel sur les modifs de repas détaillées (voir descriptions plats code pour péremption etc.)
  - [x] Texte rapide pour description du mod dans la modlist DST
  - [x] Texte complet pour description du mod dans le workshop DST: ne pas oublier credits (design, images, code)
  - [x] README.md Github (for professional portfolio)
  - [x] Publication mod du Steam en non répertorié

# Phase 9 - Avant publication du mod

- [ ] **22. Test final solo**
  - [ ] Jouer 1 à 2 années complètes avec Warly

- [ ] **23. Test final multi** Avec idéalement un autre joueur de Warly, et un joueur avec un autre perso
  - [ ] Vérifier options mod client (affichage HUD et hauteur)

- [ ] **24. Visuels d'information**
  - [ ] Visuel repas FIFO : plus de pénalité 2 jours, derniers 2/3/4 repas. Modificateurs modifiés: -25% de gain faim/santé/santé mentale par occurrence dans la liste (Attention 4 fois dans la liste, -100% -> refus de manger !)
  - [ ] Visuel suppression épices, et deux objects associés (3 transformées en plats, total de 15 plats)
  - [ ] Visuel pouvoirs Warly : plat spécial cuisinable dans crockpot normal, chaque plat spécial plat préféré, durée effets +50%, chances de produit crockpot multiple (-> 1.5 espérance)
  - [ ] Visuel objets Warly : crockpot matières premières changées, utilisable par tous, temps de cuisson -30%. Chef pouch 
  - [ ] Visuel changements divers : faim max 250->200, plus de hunger drain +20%, plus de fire cooking
  - [ ] Visuel options du mod
  - [ ] Visuels pour chaque recette (x15 !)



