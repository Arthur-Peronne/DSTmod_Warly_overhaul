# Journal des sessions de travail

## Session 1 — 2026-06-21

### Ce qui a été fait

**Documentation :**
- Lu et analysé `Ressources/Initial project.odt` et `Ressources/Initial recipes table.ods`
- Créé `CONTENT.md` : spécifications complètes à jour (fusion des deux fichiers source + décisions confirmées)
- Créé `TODOLIST.md` : converti depuis `ai_agent/Todolist_DSTmodWarly.txt`, ajout Phase 8 (dialogues), ajout suppression fast fire-cooking et restriction "cuisinables par Warly uniquement"
- Reformaté `TECHNICAL.md` en markdown propre
- Allégé `CLAUDE.md` : suppression des redondances, pointeurs vers les 3 fichiers, auto-import TODOLIST.md

**Décisions de design confirmées :**
- Refus dur de manger à 0% (sans seuil d'urgence)
- Plats exclusifs cuisinables sur n'importe quel crock pot (pas uniquement le portable)
- Sweet smoothie : "x2 damage sur ressources" (pas "chopping efficiency")
- Volt goat : "-10% damage given + electric damage"
- Grim galette : catégorie "Status dishes (stats)", pas "Status éléments"
- Types Meat/Veggie/All intégrés dans CONTENT.md (manquaient dans CLAUDE.md original)

**Infrastructure :**
- Dépôt git créé, push sur GitHub (HTTPS + token stocké)
- `.gitignore` : `.~lock.*` + `/Ressources`
- Scripts vanilla DST déplacés dans `Ressources/dst_scripts/` (exclus du git)

**Phase 1.1 terminée :**
- `modinfo.lua` créé (api_version 10, dst_compatible, all_clients_require_mod true)
- `modmain.lua` minimal (print de debug)
- `scripts/components/` et `scripts/prefabs/` créés avec `.gitkeep`

### Points utiles pour la suite

- `all_clients_require_mod = true` est nécessaire car les clients doivent connaître les recettes et stats modifiées pour éviter les désynchronisations
- Les scripts vanilla DST sont consultables dans `Ressources/dst_scripts/` (non trackés git)
- Prochaine étape : **Phase 1.2** — patcher Hunger 200 et supprimer hunger drain via `AddPrefabPostInit("warly", ...)`

---

## Session 2 — 2026-06-23

### Ce qui a été fait

**Phase 1 complète et testée en jeu :**
- Stats Warly : hunger max 200, rate Wilson, inventaire de départ vide
- Tags supprimés : `expertchef` (fast fire-cooking), `professionalchef` (crafting épices)
- Recettes désactivées : `portablespicer_item`, `portableblender_item`, `spicepack` via `GLOBAL.AllRecipes`
- Setup workflow : copie directe (symlinks non supportés sur Linux), alias `sync-warly` avec rsync

**Infrastructure de test établie :**
- Console LOCAL : entité client, pas de composants gameplay, `print()` affiché à l'écran
- Console REMOTE : entité serveur, composants disponibles, utiliser `c_announce()` pour afficher à l'écran

### Leçons de debugging critiques (voir TECHNICAL.md pour le détail)

- `AddPrefabPostInit("warly", fn)` fire à la sélection du personnage (TheWorld nil) et **une seule fois** — ne pas retourner trop tôt
- Pattern correct : pas de guard pour `RemoveTag` et `starting_inventory`, guard `if inst.components.hunger then` pour les composants
- `AddComponentPostInit` fire avant la fin du prefab → le vanilla peut écraser les valeurs → préférer `AddPrefabPostInit` pour `SetMax`
- `GetValidRecipe()` n'existe pas → utiliser `GLOBAL.AllRecipes["nom"]`
- Noms exacts des recettes spices : `portableblender_item` (pas `portableblender`), `portablespicer_item`, `spicepack`

### Prochaine étape

**Phase 2** — Mémoire alimentaire FIFO :
1. `scripts/warly_config.lua` — constantes (seuils jours, valeurs N, malus, liste plats exclusifs)
2. `scripts/components/warly_foodmemory.lua` — queue FIFO, `RememberFood`, `GetOccurrences`, `GetMultiplier`, `OnSave`/`OnLoad`
3. Branchement sur Warly via `AddPrefabPostInit` + `eater.custom_stats_mod_fn`

---

## Session 3 — 2026-06-24

### Ce qui a été fait

**Phase 2 complète et testée en jeu :**

- `scripts/warly_config.lua` — constantes FIFO (seuils 35/70 jours, N 2/3/4, malus 0.25, liste 15 plats exclusifs avec noms vanilla pour les plats modifiés)
- `scripts/components/warly_foodmemory.lua` — queue FIFO avec `GetMemorySize` (dynamique via `TheWorld.state.cycles`), `RememberFood`, `GetOccurrences`, `GetMultiplier`, `OnSave`/`OnLoad`
- Branchement dans `modmain.lua` :
  - `foodmemory` vanilla patché en proxy (`GetFoodMultiplier → 1`, `GetMemoryCount → notre queue`, `RememberFood → no-op`) plutôt que supprimé — nécessaire pour que `wisecracker.lua` trouve le composant
  - `custom_stats_mod_fn` branché sur `warly_foodmemory:GetMultiplier`
  - `oneat` listener : enregistre le repas + override les speeches SAME_OLD

**Speeches liés aux occurrences :**
- Wisecracker réutilisé comme base (fire en premier), notre listener l'override
- Table de correspondance occ → SAME_OLD_1/2/4/5 (SAME_OLD_3 skippé volontairement)
- `GetOccurrences` lu **avant** `RememberFood` pour avoir le count pré-repas

### Leçons de debugging

- `GetString()` n'est pas disponible directement dans le sandbox mod → utiliser `GLOBAL.GetString()`
- Les `ListenForEvent` enregistrés dans `AddPrefabPostInit` firen **après** ceux enregistrés dans les composants vanilla (ordre d'enregistrement) → notre talker:Say() override naturellement wisecracker
- `wisecracker.lua` utilise `foodmemory:GetMemoryCount()` pour les speeches → si `foodmemory` est nil (supprimé), count=0 et Warly dit toujours TASTY

### Prochaine étape

**Phase 3** — Widget HUD sous la jauge de faim (affichage des N derniers repas + multiplicateur)

---

## Session 4 — 2026-06-27

### Ce qui a été fait

**Modifications des specs avant de continuer :**
- TODOLIST restructurée : refus de manger déplacé de Phase 4 → fin de Phase 2 (étape 7), HUD devient étape 8, phases renommées (5→4, 6→5, 7→6, 8→7)
- CONTENT.md : multiplicateurs passés de formule (-25% par occurrence) à **valeurs fixes configurables** ; option x1.5 durée des buffs ajoutée ; option "damage bonus additif/multiplicatif" supprimée
- `warly_config.lua` : `PENALTY_PER_OCCURRENCE = 0.25` → `MULTIPLIERS = { 0.75, 0.50, 0.25, 0.00 }` + `BUFF_DURATION_BONUS = 1.5`
- `warly_foodmemory.lua` : `GetMultiplier` mis à jour pour lire `WARLY_CONFIG.MULTIPLIERS[occ]` au lieu de calculer

**`ai_agent/DEBUG.md` créé** — procédure complète de debug : workflow sync-warly, commandes console, vérification de la food memory, protocole de test des multiplicateurs.

**Étape 7 — Refus de manger (Phase 2) :**
- Première tentative : override de `Eat()` → incorrect : l'animation d'eat et le son jouent déjà quand `Eat()` est appelé ; ACTIONFAIL déclenche "I cannot do that"
- Solution finale : override de `PrefersToEat()` — SGwilson vérifie cette méthode **avant** de lancer l'animation. Si false → `wonteatfood` pushé → `GoToState("refuseeat")` → animation et son corrects, pas d'ACTIONFAIL
- Speech de refus (SAME_OLD_5 = "Enough already!") géré via `ListenForEvent("wonteatfood")` avec guard `GetMultiplier == 0`

### Leçons de debugging

- `Eat()` est appelé pendant l'animation d'eat → trop tard pour changer l'animation ou empêcher le son
- `PrefersToEat()` est le bon point d'accroche pour le refus : intercepté par SGwilson AVANT toute animation
- `wonteatfood` event → `GoToState("refuseeat")` : mécanisme identique à Wigfrid refusant un plat non-diététique
- ACTIONFAIL ("I cannot do that") se déclenche quand `Eat()` retourne nil — évité en hookant `PrefersToEat` plutôt que `Eat`

### Prochaine étape

**Phase 3** — Widget HUD sous la jauge de faim (affichage des N derniers repas + multiplicateur)

---

## Session 5 — 2026-06-28

### Ce qui a été fait

**Phase 3 — Widget HUD (en cours, non terminée) :**

Deux bugs identifiés et corrigés dans le code initial :

1. **Crash serveur au manger** :
   - `oneat` fire dans la pile d'appel de `Eater:Eat()` côté serveur
   - Appeler `KillAllChildren()` + créer des widgets depuis cette pile plantait le serveur → déconnexion
   - Fix : envelopper `RefreshIcons()` dans `self.inst:DoStaticTaskInTime(0, fn)` dans le listener `oneat`

2. **Widget hors écran** :
   - `pos.x + 20` poussait le widget hors de l'écran (heart badge déjà proche du bord droit)
   - Fix : `pos.x` (même x que le badge santé)

**Découverte critique — séparation client/serveur DST :**
- `AddClassPostConstruct("widgets/statusdisplays", fn)` s'exécute dans le contexte **client**
- `self.owner` = entité **client** → `self.owner.components.warly_foodmemory` = **nil**
- `Ents` dans le contexte client = `ClientEnts` (entités client), PAS les entités serveur
- `GLOBAL.Ents` dans le widget = idem → `pairs(GLOBAL.Ents)` n'y trouve pas `warly_foodmemory`
- Il existe **deux** entités Warly : une de sélection (sans `eater`, sans composant) + une de monde (avec tout)
- `self.owner` pointe vers l'entité de sélection (sans composant)
- Les events SONT forwardés : `oneat` se déclenche sur l'entité client quand le serveur le fire

**Tentatives pour accéder aux données serveur :**
- `self.owner.components.warly_foodmemory` → nil
- `GLOBAL.Ents[self.owner.GUID]` → entité de sélection (sans composant)
- `pairs(GLOBAL.Ents)` → ne contient que les entités client
- `net_string` → tenté, résultat non confirmé

**État actuel :**
- Widget réinitialisé en version minimale (`Text("HUD OK")` rouge) pour valider la visibilité de base avant de reconstruire

### Leçons de debugging

- `Ents` depuis le contexte client = `ClientEnts`, pas les entités serveur — vérifiable avec `print(Ents[ThePlayer.GUID].components.warly_foodmemory)` en LOCAL console (→ nil)
- La seule façon d'accéder aux données serveur depuis un widget = `net_string` DST ou event custom
- Pour débugger un widget qui n'apparaît pas : commencer par un `Text` bright pour confirmer position/visibilité avant toute complexité

### Prochaine étape

**Phase 3 — Widget HUD (suite) :**
1. Tester `Text("HUD OK")` pour confirmer visibilité et position du widget
2. Si visible : reconstruire avec UIAnim + icônes
3. Implémenter synchronisation serveur→client (à déterminer : `net_string` ou event custom)

---

## Session 6 — 2026-06-28 (suite)

### Ce qui a été fait

**Phase 3 — Widget HUD complété :**

**8b — Synchronisation net_string :**
- `GLOBAL.net_string(...)` requis (comme `GLOBAL.GetString`) — non importé dans le sandbox mod
- Bug crash C++ : `net_string` créé DEUX FOIS sur la même entité côté client (`AddPrefabPostInit` s'exécute sur client ET serveur + `AddClassPostConstruct` crée le même net_string → `Assert failure: duplicate lua network variable`)
- Fix : placer la création du net_string **à l'intérieur** du guard `if inst.components.eater then` (composant serveur uniquement) — le client ne crée pas le net_string dans `AddPrefabPostInit`
- État initial envoyé via `DoStaticTaskInTime(0)` après `AddComponent` pour les saves chargées
- Validation : `[Warly HUD] queue mise à jour : meatballs,wetgoop,wetgoop,meatballs` visible en console

**8c — Affichage des slots :**
- `status_meter`/`bg` montrait un fond rouge (jauge "vide") → remplacé par `status_clear_bg`/`backing` (fond neutre)
- `status_meter`/`frame` donne le contour doré identique aux badges vanilla
- Ordre des layers : `bg → icône → frame` (frame ajouté en DERNIER pour passer au premier plan)
- Échelles finales : `SLOT_SCALE = 0.55`, `ICON_SCALE = 0.35`, `STEP = 26`

**Positionnement — compatibilité Combined Status :**
- `brain_pos.y` retourne une valeur différente avec Combined Status (badge reposé dans la ligne horizontale) → offset instable
- Fix : ancrer sur `heart_pos` au lieu de `brain_pos` : `SetPosition(heart_pos.x + 10, heart_pos.y - y_offset, 0)`
- Heart badge est repositionné de façon cohérente par Combined Status → l'offset absolu donne un résultat stable dans les deux configurations
- Résultat validé : vanilla / vanilla+wetness / Combined Status / Combined Status+wetness ✓

**Option mod — position verticale :**
- `GetModConfigData("hud_y_offset")` non accessible dans `DoStaticTaskInTime` (contexte différé)
- Fix : lire la valeur au niveau du callback `AddClassPostConstruct` et capturer dans une variable locale (closure)
- Ajouté `configuration_options` dans `modinfo.lua` : option dropdown 80/100/116/140/160/200, défaut 116

### Leçons de debugging

- `GLOBAL.net_string` requis dans le sandbox mod (comme toutes les fonctions engine non importées)
- `net_string` dupliqué → crash C++ `Assert failure 'BREAKPT:' at Entity.cpp` visible dans le **client log** (pas le server log)
- `GetModConfigData` doit être appelé au niveau du callback parent, pas dans un `DoStaticTaskInTime` différé
- `status_meter`/`bg` ≠ fond neutre — c'est la jauge vidée (rouge sombre). Utiliser `status_clear_bg`/`backing` pour un fond neutre
- Combined Status repositionne le badge brain → ne pas ancrer le HUD sur `brain_pos`

### Prochaine étape

**Phase 4** — Plats exclusifs (modification plats vanilla existants + création nouveaux plats)

---

## Session 7 — 2026-06-29

### Ce qui a été fait

**Restructuration du design (modifications utilisateur) :**
- "Trainee Warly" supprimé — remplacé par des options individuelles configurables
- CONTENT.md et TODOLIST mis à jour : option taille mémoire (default/fixe 2-3-4), option Chef Pouch au départ (OFF par défaut), plats combat sans restriction
- Option "toggle plats mangeables par tous" déplacée en Phase 4 (testée avec les plats)

**Étape 9 — Option mémoire alimentaire :**
- `modinfo.lua` : ajout option `memory_size` (Default 2→3→4 / Fixed 2 / Fixed 3 / Fixed 4)
- `modmain.lua` : `GLOBAL.WARLY_MEMORY_SIZE_OPTION = GetModConfigData("memory_size")` en top level — expose l'option au composant via l'env global du jeu
- `warly_foodmemory.lua` : `GetMemorySize()` lit `WARLY_MEMORY_SIZE_OPTION` en priorité, court-circuite le calcul dynamique si valeur fixe
- Widget `RefreshIcons()` : `mem_size_opt` capturé en closure au niveau `AddClassPostConstruct` (même pattern que `y_offset`)

**Correctif oublié Phase 1 — Sanité max 150 :**
- `AddPrefabPostInit("warly", ...)` : ajout `if inst.components.sanity then inst.components.sanity:SetMax(150) end`

### Leçons de debugging

- `TheWorld.state.cycles = X` est assignable directement pour tester `GetMemorySize()`, mais ne déclenche pas `cycleschanged` — le widget ne se rafraîchit pas
- Il n'existe pas de `c_skip` négatif dans DST

### Prochaine étape

**Phase 4** — Étape 10 : restriction "Warly uniquement" sur les plats exclusifs, puis modification des plats vanilla existants

---

## Session 8 — 2026-06-29 (suite)

### Ce qui a été fait

**Analyse du mécanisme vanilla de restriction des plats Warly :**
- Les plats Warly vanilla sont enregistrés uniquement sur `portablecookpot` (pas `cookpot`)
- Seul Warly peut déployer le portablecookpot (`restrictedtag = "masterchef"` dans `portablecookpot.lua`)
- `masterchef` est utilisé pour les speeches (wisecracker), pas pour un filtre de cuisson
- Notre mod veut les plats sur n'importe quel crock pot → restriction explicite nécessaire

**Étape 10 — Restriction Warly uniquement (mécanisme) :**
- `cooker` dans `test(cooker, names, tags)` est une **string** (nom du prefab), pas une entité → pas d'accès à la position
- Solution : hook sur `Stewer:StartCooking(doer)` via `AddComponentPostInit("stewer", ...)` pour capturer le joueur dans `GLOBAL.WARLY_CURRENT_CHEF` avant que `CalculateRecipe` soit appelé
- `strict.lua` interdit d'assigner à une variable globale non déclarée depuis une fonction Lua → pré-déclarer avec `GLOBAL.WARLY_CURRENT_CHEF = nil` au top-level de modmain.lua
- Wrapper `warly_only(test_fn)` : lit `GLOBAL.WARLY_CURRENT_CHEF`, vérifie le tag `masterchef`, puis délègue

**Étape 10 — Moqueca (premier plat) :**
- Recette définie avec `warly_only` + stats modifiées (hunger 112.5 → 90)
- `GLOBAL.FOODTYPE` requis (pas exposé directement dans le sandbox, contrairement à `TUNING`)
- `AddCookerRecipe` est une fonction mod API directe (sans `GLOBAL.`)
- Bug icone : `AddCookerRecipe` enregistre le plat dans `mod.cookerrecipes` → `IsModCookingProduct` retourne `true` → le jeu cherche un build `"moqueca"` inexistant → pas d'icone
- Fix icone : assignation directe dans `cooking.recipes["cookpot"]["moqueca"] = recipe` via `_require("cooking")` — bypass du tracking mod
- Bug stats : les stats du prefab viennent de la closure dans `preparedfoods.lua` (lit `preparedfoods_warly.lua` vanilla) → `AddCookerRecipe` ne change pas les stats du prefab
- Fix stats : `AddPrefabPostInit("moqueca", function(inst) inst.components.edible.hungervalue = 90 end)`

### Leçons de debugging

- `strict.lua` : `__newindex` autorise les assignations depuis un "main chunk" mais bloque depuis les fonctions Lua → pré-déclarer les globaux de runtime au top-level de modmain.lua
- `FOODTYPE` → `GLOBAL.FOODTYPE` ; `AddCookerRecipe` → direct (mod API) ; `TUNING` → direct
- `IsModCookingProduct` : tout plat passé par `AddCookerRecipe` depuis un mod est considéré "mod food" → build lookup cassé pour les plats vanilla → utiliser `cooking.recipes[cooker][name] = recipe` à la place
- Les stats d'un prefab de nourriture (`edible.hungervalue` etc.) viennent d'une closure dans `preparedfoods.lua`, pas de la table recipe → seul `AddPrefabPostInit` peut les modifier

### Prochaine étape

**Phase 4 — Étape 10 (suite)** : appliquer le même pattern aux 6 plats vanilla restants (monstertartare, glowberrymousse, bonesoup, nightmarepie, frogfishbowl, gazpacho)

---

## Session 9 — 2026-06-30

### Ce qui a été fait

**Étape 10 — Plats vanilla restants (6/7 terminés) :**

Code fourni et testé pour :
- `bonesoup` — warly_only, stats identiques vanilla (+32/+150/+5), recette inchangée
- `monstertartare` — warly_only, hunger 62.5 → 75 (via `AddPrefabPostInit`)
- `nightmarepie` (grim galette) — warly_only, recette changée (2 nightmare fuels + `tags.veggie >= 1` au lieu de potato+onion), HP 1 → 5 (via `AddPrefabPostInit`)
- `frogfishbowl` (fish cordon bleu) — warly_only, priorité augmentée à 35 (conflict surf'n turf priority 30), durée `buff_moistureimmunity` day_time → TOTAL_DAY_TIME
- `gazpacho` (asparagazpacho) — warly_only, `temperatureduration` → TOTAL_DAY_TIME (via `AddPrefabPostInit`)
- `voltgoatjelly` (volt goat chaud-froid) — déplacé de l'étape 11 vers l'étape 10 car c'est un plat vanilla modifié, warly_only, recette changée (lightninggoathorn + 1 sweetener + 1 frozen au lieu de horn + 2 sweeteners), sanité 10 → 5 (via `AddPrefabPostInit`), durée `buff_electricattack` → TOTAL_DAY_TIME, effet -10% damage given supprimé de la spec

Reste : `glowberrymousse` (délibérément mis de côté — cas le plus complexe, décroissance lumière custom)

**Bugs corrigés durant les tests :**

1. **Durée des buffs ne changeait pas** (frogfishbowl, voltgoatjelly) : l'`oneatenfn` dans la table `cooking.recipes` n'est jamais appelé. Fix : `AddPrefabPostInit` sur le prefab food, en wrappant `edible.oneaten` (pas `edible.oneatenfn` — piège critique, voir TECHNICAL.md).

2. **Priorité frogfishbowl** : conflict avec `surfnturf` (priority 30). Fix : priority 35 sur frogfishbowl.

3. **Gazpacho — effet température** : `temperature`/`temperatureduration` dans la table de recette n'affectent pas le prefab. Fix : `AddPrefabPostInit("gazpacho", ...)` pour écrire directement sur `edible.temperaturedelta` et `edible.temperatureduration`.

### Leçons de debugging critiques (voir TECHNICAL.md)

- `edible.oneaten` est le vrai champ (via `SetOnEatenFn`), pas `edible.oneatenfn` — écrire sur `oneatenfn` ne fait rien
- Durées buffs vanilla = `day_time` (~5 min, juste la phase de jour). "1 jour" dans la spec = `TUNING.TOTAL_DAY_TIME` (~8 min, cycle complet)
- `EntityScript:AddDebuff` retourne `true`/`false`, pas l'entité buff → utiliser `debuffable:GetDebuff(name)` pour récupérer l'entité et modifier son timer

### Prochaine étape

**Phase 4 — Étape 10 (fin)** : `glowberrymousse` (recette simplifiée + hunger 37.5→25 + décroissance lumière custom côté client)

---

## Session 10 — 2026-06-30 (suite)

### Ce qui a été fait

**Phase 4, Étape 10 — glowberrymousse : debug intensif, non terminée**

Session entièrement consacrée à débugger la durée "infinie" de la lumière de la glowberry mousse. Aucune des approches testées n'a résolu le problème. Session interrompue par l'utilisateur pour documenter l'état avant de continuer.

**Analyses effectuées :**

- Durée vanilla réelle calculée et vérifiée dans tuning.lua/wormlight.lua : `WORMLIGHT_DURATION * GREATER_DURATION_MULT = 960s = 2 jours en jeu` (pas infinie — le bug est donc plus profond que le simple "duration trop courte")
- Architecture duale wormlight lue en détail : entité sort (`wormlight_light_greater`, non-réseau, serveur) vs entité visuelle (`wormlight_light_fx_greater`, réseau). `_lightmaxframe` du FX entity indépendant de `spell.duration`.
- `MakePreparedFood` : guard `if not TheWorld.ismastersim then return inst end` → `edible` est serveur uniquement → `AddPrefabPostInit("glowberrymousse")` fire côté client avec `inst.components.edible = nil` (confirmé par print en jeu : `ismastersim = false, no edible component, bailing`)
- `eater.lua` : `PushEvent("oneat")` à la ligne 302 fire **avant** `edible:OnEaten()` à la ligne 307 → `eater.wormlight` n'est pas encore défini quand le listener "oneat" s'exécute

**Trois approches tentées, toutes sans effet :**

1. `AddPrefabPostInit("wormlight_light_greater", fn)` pour modifier `spell.duration` → ne fire jamais (zéro output console même côté serveur) — mystère inexpliqué, spécifique aux entités non-réseau créées en interne

2. `AddPrefabPostInit("glowberrymousse", fn)` wrappant `edible.oneaten` pour modifier `spell.duration = TUNING.TOTAL_DAY_TIME` après l'`orig` → aucun effet observable, malgré que le code soit syntaxiquement correct

3. `ListenForEvent("oneat")` dans `AddPrefabPostInit("warly", ...)` avec `DoTaskInTime(0, fn)` pour modifier `spell.duration` → aucun effet

**Conclusion sur `spell.duration`** : modifier ce champ après coup semble inefficace pour des raisons non résolues (peut-être que `Spell:OnUpdate` ne tick pas pour ces entités non-réseau). Toutes les tentatives de modifier la valeur ont échoué silencieusement.

**Erreur d'architecture identifiée par l'utilisateur** : la tentative 3 mettait le timer sur Warly spécifiquement → incorrect. Les effets d'un aliment appartiennent à l'**item** (via `AddPrefabPostInit` sur le food), pas au personnage. Un autre joueur en multi qui mange la mousse doit aussi bénéficier de la durée modifiée.

**Approche finale à tester (non implémentée à l'arrêt de la session) :**

Abandonner `spell.duration` complètement. Wrapper `edible.oneaten` dans `AddPrefabPostInit("glowberrymousse", ...)`, appeler `DoTaskInTime(TUNING.TOTAL_DAY_TIME, fn)` sur `eater` (pas `inst` Warly), forcer `spell:OnFinish()` directement après 480s. Check `eater.wormlight.prefab == "wormlight_light_greater"` dans le callback pour éviter de couper une lumière vanilla si le joueur a mangé un wormlight ordinaire entre-temps.

**État de modmain.lua à l'arrêt :**
- Recette glowberrymousse active (warly_only, hunger = CALORIES_MED)
- `AddPrefabPostInit("glowberrymousse")` règle le `hungervalue` correctement
- Bloc décroissance visuelle (`WormLightGreaterCustomUpdate` + `AddPrefabPostInit("wormlight_light_fx_greater")`) actif avec `_lightmaxframe` aligné sur `TOTAL_DAY_TIME`
- Durée du sort : **toujours infinie**, prochaine étape à implémenter

### Leçons de debugging

- Toujours vérifier les constantes TUNING avec grep avant d'affirmer — HEALING_SMALL = 3 (pas 8, c'est HEALING_MEDSMALL = 8)
- `AddPrefabPostInit` ne fire pas pour les entités non-réseau créées en interne (`wormlight_light_greater`) — ne pas en dépendre
- `eater.lua` : oneat (ligne 302) précède edible:OnEaten() (ligne 307) → `eater.wormlight` nil au moment du listener oneat
- Modifier `spell.duration` directement est non fiable — préférer `DoTaskInTime + OnFinish()` (pattern vanilla)
- Le comportement d'un aliment doit être modifié sur l'item, pas sur le personnage qui le consomme

### Prochaine étape

**Phase 4 — Étape 10 (fin)** : implémenter et tester le pattern `AddPrefabPostInit("glowberrymousse")` + `edible.oneaten` wrapper + `DoTaskInTime(TUNING.TOTAL_DAY_TIME)` sur `eater` + `spell:OnFinish()` avec check `.prefab == "wormlight_light_greater"`.

---

## Session 11 — 2026-07-05

### Ce qui a été fait

**Glowberrymousse — durée du sort enfin résolue** (approche méthodique, un test à la fois plutôt que le pattern complexe envisagé en session 10) :

- Validé à la main en console que modifier `spell.duration` sur un sort actif fonctionne très bien (`lifetime` en secondes réelles) — **le diagnostic "durée infinie" de la session 10 était faux**. Cause racine trouvée : `c_skip` s'appuie sur `LongUpdate`, qui n'avance que les composants enregistrés via `RegisterStaticComponentLongUpdate` — `spell.lua` ne s'y enregistre jamais, donc `c_skip` laissait le sort figé pendant tout le skip, donnant l'illusion que la modification de `duration` n'avait aucun effet.
- Pattern final retenu (beaucoup plus simple que le `DoTaskInTime` + `OnFinish()` forcé envisagé en session 10, qui n'est **pas** nécessaire) : modifier `eater.wormlight.components.spell.duration` directement dans le wrapper `edible.oneaten` du plat, après l'appel à `orig_oneaten` (synchrone, pas besoin de déférer).
- Décroissance visuelle du rayon repensée : fenêtre de fondu **fixe** (60s réelles, configurable via `WORMLIGHT_DECAY_SECONDS`) plutôt qu'un pourcentage de la durée totale — sinon le bonus ×1.5 Warly (tâche 12) allongerait aussi le fondu. Point de départ du fondu calculé côté serveur et synchronisé au client via un nouveau `net_ushortint` dédié sur l'entité FX (`wormlight_light_fx_greater`).
- Détail complet (code final, calculs, piège de la branche `_lightdead`) dans `TECHNICAL.md`, section "Session 11".

**Revue de code générale de `modmain.lua`/`modinfo.lua`/`scripts/`** (demandée par l'utilisateur, "vérifier doublons, erreurs, complexité inutile") — bugs trouvés et corrigés :

1. `portableblender`/`portableblender_item`/`portablespicer_item` : les 3 blocs `AddPrefabPostInit` utilisaient `TheWorld` sans préfixe `GLOBAL.` → crash au premier `c_give` réel (jamais déclenché avant car le craft était déjà bloqué par ailleurs). Corrigé avec `GLOBAL.TheWorld` + nil-guard. **Bug latent présent depuis la Phase 1**, révélé seulement en testant les items directement.
2. `portableblender_item` ne recevait jamais sa restriction `deployable` (le code ciblait `"portableblender"`, la structure posée, qui n'a pas ce composant — seul `_item` l'a). Corrigé en séparant en deux blocs distincts.
3. `frogfishbowl` et `voltgoatjelly` avaient un champ `oneatenfn` mort dans leur table recette (dupliquant sans effet la logique déjà correcte du wrapper `AddPrefabPostInit`) — commenté.
4. `scripts/warly_config.lua` : `EXCLUSIVE_DISHES` contenait `"voltgoatchaudfroid"` (nom de spec) au lieu du vrai id `"voltgoatjelly"` — aurait cassé le bonus +15 faim de la tâche 12 silencieusement.
5. `glowberrymousse` : champ `health` manquant dans la table recette (probable affichage Cookbook à 0 HP) — ajouté.
6. Widget HUD dupliquait les seuils de mémoire (35/70, tailles 2/3/4) en dur au lieu de lire `WARLY_CONFIG` — remplacé par une lecture directe de la config, avec `GLOBAL.require("warly_config")` ajouté en haut de `modmain.lua` pour que le client y ait aussi accès.
7. Fausse alerte sur `bonesoup` : le test `tags.inedible and tags.inedible < 3` est en fait correct — `boneshard` porte lui-même `inedible=1` (vérifié dans `cooking.lua`), donc 2 boneshards seuls donnent déjà `tags.inedible=2`, et la limite à 3 bloque bien tout filler additionnel. Pas de correctif nécessaire.

### Leçons de debugging (détail complet dans TECHNICAL.md)

- `c_skip`/`LongUpdate` n'avancent que les composants qui s'y enregistrent explicitement — vérifier avant de s'en servir pour tester une mécanique en temps réel (`Spell` n'est pas concerné).
- `TheWorld` nécessite `GLOBAL.TheWorld` dans le sandbox mod, comme `GetString`/`net_string` — plusieurs blocs plus anciens du fichier ne le faisaient pas correctement, mais n'avaient simplement jamais été exercés.
- Un `require(...)` fait depuis un composant serveur-only ne peuple le global que côté serveur — `modmain.lua` doit faire son propre `GLOBAL.require(...)` pour que le client y ait accès aussi.
- En Lua, `==` est sûr avec `nil` mais `<`/`>`/`<=`/`>=` ne le sont pas (erreur directe) — toujours garder `tags.x and tags.x < N`, jamais juste `tags.x < N`.
- Un champ `oneatenfn` dans une table passée à `cooking.recipes[...]` ne sert absolument à rien (confirmé une seconde fois par grep exhaustif) — seul `AddPrefabPostInit` + wrapper `edible.oneaten` fonctionne.

### Prochaine étape

**Phase 4 — Étape 10** : il ne reste que l'ajustement des ingrédients de `glowberrymousse` (1 glowberry value + 1 fruit value, au lieu de la recette vanilla wormlight/wormlight_lesser + 2 fruits) pour clore complètement cette tâche.

Ensuite : **Étape 11** (créer les 7 nouveaux plats), **Étape 12** (bonus +15 faim / ×1.5 durée — le mécanisme de synchronisation de durée posé cette session pour la mousse sera directement réutile ici), **Étape 13** (toggle plats mangeables par tous).

---

## Session 12 — 2026-12-06

### Ce qui a été fait

**Étape 11 — premier plat entièrement nouveau : Spicy Burger (prototype fonctionnel)**

- Prefab créé from scratch dans `scripts/prefabs/warly_dishes.lua` (nouveau fichier, déclaré via `PrefabFiles = {"warly_dishes"}` en haut de `modmain.lua`) plutôt que de modifier un plat vanilla existant — premier cas de ce type dans le mod.
- Recette : `warly_only`, enregistrée dans `cooking.recipes["cookpot"]["spicyburger"]` + `["portablecookpot"]`, test = 2 pepper + viande, stats `CALORIES_LARGE`/`SANITY_SMALL`, buff chaud (`temperaturedelta = HOT_FOOD_BONUS_TEMP` sur `TOTAL_DAY_TIME`).
- Apparence empruntée en placeholder : build `cook_pot_food` (celui de DST) + `OverrideSymbol("swap_food", "cook_pot_food", "monstertartare")` + `overridesymbolname = "monstertartare"` dans la recette (détail dans TECHNICAL.md).
- Icône d'inventaire finale (pas un placeholder) : `Asset("INV_IMAGE", "spicyburger")` + fichiers `images/inventoryimages/spicyburger.tex`/`.xml`, déjà en place et vérifiés présents à la reprise de session — provenant d'un PNG 64×64 du wiki (Hamlet "Steamed Ham Sandwich"), converti par l'utilisateur.

**Bugs rencontrés et corrigés durant les tests :**

1. Aucune icône à la sortie de la marmite → champ `overridesymbolname` manquant dans la table recette (`SetProductSymbol` lit `recipe.overridesymbolname or product`, et `"spicyburger"` n'existe pas comme symbole dans le build `cook_pot_food`).
2. Rien dans l'inventaire après récolte ("Can't find prefab spicyburger" en log serveur) → `scripts/prefabs/warly_dishes.lua` était un fichier de **0 octets** malgré sa déclaration correcte dans `PrefabFiles` — le contenu n'avait en fait jamais été réellement collé dans le fichier.
3. Icône absente dans l'historique des plats mangés (widget HUD) pour ce plat → le widget supposait `nom du prefab == nom du fichier icône`, ignorant l'icône empruntée → corrigé via une nouvelle table `ICON_OVERRIDES` dans `warly_config.lua`, lue par `RefreshIcons()` (désormais inutile pour spicyburger depuis l'ajout de la vraie icône, mais gardée pour les futurs plats qui emprunteraient une icône en attendant la leur).
4. (Non-bug, clarifié avec l'utilisateur) Le buff +40°C ne produit **aucune icône de buff dédiée** par design vanilla — c'est un modificateur de taux passif (`temperature.lua`, `bellytemperaturedelta`), pas un `AddDebuff`. Confirmé par un commentaire vanilla explicite ("Recently eaten temperatured food is inherently equipped heat/cold").

**Recherche sur l'apparence "tenue en main" (non résolue, reportée) :**

- Lu le tutoriel du forum Klei sur la création de plats custom (lien dans `CLAUDE.md`) pour comprendre pourquoi un build animé séparé est en général nécessaire.
- Confirmé : impossible de réutiliser tel quel le `cook_pot_food.zip` de Hamlet (DLC0003) — son `build.bin` contient le **même nom de build interne** `"cook_pot_food"` que celui de DST (vérifié par simple `strings` sur le binaire).
- Modifier directement le zip DST partagé a aussi été écarté : `mods.lua` (`LoadMods`) préfixe `package.assetpath` par mod dans l'ordre de chargement → si un autre mod touche le même chemin relatif (`anim/cook_pot_food.zip`), le dernier mod chargé gagne silencieusement pour **tous** les mods → risque réel de compatibilité.
- **Décision retenue** : construire un build séparé avec un nom interne unique (ex. `"warly_dishes_food"`) via `ktools` (`krane` + `ktech`, https://github.com/nsimplex/ktools) — reporté à une prochaine session. Détail complet dans `TECHNICAL.md`.

### État à la pause

- Spicy Burger est **fonctionnellement complet** (recette, cuisson, récolte, inventaire avec sa vraie icône, consommation, stats, buff, HUD) — seule l'apparence "tenue en main" reste un placeholder emprunté.
- Rien n'a été commit depuis la session 11 (`modmain.lua`, `scripts/warly_config.lua` modifiés ; `scripts/prefabs/warly_dishes.lua` et `images/` nouveaux) — commit laissé à l'utilisateur.
- L'utilisateur reprend le mod après une pause de plusieurs mois et veut d'abord faire une session de **tests de régression sur l'ensemble du mod** (beaucoup de choses pourraient être cassées) avant de continuer la création de plats — prévu dans une autre conversation.

### Prochaine étape

1. Tests de régression généraux (mémoire alimentaire, HUD, les 7 plats modifiés, spicy burger) pour vérifier ce qui fonctionne encore après la pause.
2. Si besoin : build animé custom via `ktools` pour la vraie apparence du spicy burger (voir TECHNICAL.md).
3. Puis les 6 plats restants de l'Étape 11.

---

## Session 13 — 2026-12-21 → 2026-12-25

### Ce qui a été fait

**Campagne de tests de régression complète** (`ai_agent/TEST.md`) après la pause de plusieurs mois et la migration Linux → macOS. Tout est validé sauf : les éléments du spicy burger encore en cours (icônes inventaire/HUD, apparence en main), le bonus +15 faim (étape 12, pas encore codé) et la glowberry mousse mangée par un second joueur (pas de second joueur disponible).

**Bugs trouvés et corrigés :**

1. **Asparagazpacho** : durée du froid restée à 300 s (vanilla `BUFF_FOOD_TEMP_DURATION = day_time`). L'`AddPrefabPostInit("gazpacho")` noté comme fait dans la TODOLIST **n'existait pas**. Le prefab lit ses valeurs `edible` dans la table vanilla `preparedfoods_warly` (`prefabs/preparedfoods.lua`), jamais dans `cooking.recipes` — notre champ `temperatureduration` de la table recette ne servait qu'au Cookbook. Post-init ajouté → 480 s validé.
2. **Monster tartare** : réalisable avec 4 durians (le test vanilla compte `tags.monster`, et `durian` porte `monster=1`). Nouveau test : ≥ 1 vraie viande de monstre (`monstermeat`, `monstermeat_cooked` — alias de `cookedmonstermeat` dans `cooking.lua` —, `monstermeat_dried`) **et** `tags.monster >= 2`, pas d'inedible. Validé : les marmites sans viande de monstre donnent une monster lasagna.

**Validés sans changement :** buff électrique du volt goat chaud-froid (480 s, étincelles, annonce de fin), glowberry mousse (480 s, fondu de 60 s fluide côté client), spicy burger (+40, 480 s).

**Décisions de design :**

- **Portable crockpot** : en vanilla, seul un `masterchef` peut l'ouvrir/y cuisiner (tag `mastercookware`, `actions.lua` `CanOpenCharacterSpecificContainer`, `componentactions.lua` stewer). Décidé : ouvert à tous pour les recettes normales, craft/pose/démontage réservés à Warly → ajouté à la TODOLIST étape 15 avec la piste technique (retirer `mastercookware` + `inst.candismantle`, à définir avant le guard `ismastersim` car lu côté client).
- **Priorité du monster tartare laissée à 30** : envisagé 40/45 pour battre les fillers toxiques, mais rejeté — le 50/50 suffit à décourager, et la technique connue surfnturf + viandes de monstre doit rester possible. (À 40, collision 50/50 avec `koalefig_trunk` ; à 45, `shroombait` devenait impossible pour Warly avec 2 viandes de monstre.)

### Leçons de debugging

- **God mode fige la température** : `Temperature:OnUpdate` sort immédiatement si `health:IsInvincible()`, et `c_supergodmode()` remet la température à 25. Le désactiver avant tout test de température.
- **`c_skip` n'avance pas** les `DoTaskInTime` (dont l'effet de température des plats, `temperature.bellytask`) ni les sorts (`spell.lua`). Il avance en revanche le composant `timer` (buffs `AddDebuff` : électrique, moistureimmunity…) qui a un `LongUpdate`. Détail et commandes dans DEBUG.md.
- **Effet de température des plats** = décalage de la température cible (±40), pas une variation instantanée ; s'applique seulement sous 62 °C (chaud) / au-dessus de 12 °C (froid).
- **Console DST** : chaque ligne validée est un chunk séparé → une variable `local` est perdue à la ligne suivante (erreur silencieuse, rien à l'écran). Utiliser des commandes en une ligne (`;` pour enchaîner).
- **`expertchef`** ne change pas le temps de cuisson mais l'animation de l'action COOK (`domediumaction` vs `dolongaction`, `SGwilson.lua`) et l'accès au briquet de Willow (`dangerouscooker`) → test via le tag.
- **Santé max après une mort** : malus `health.penalty` → `SetPenalty(0)` puis `SetPercent(1)`.

### Manques identifiés pour la suite (ajoutés à la TODOLIST étape 11)

- Aucun `STRINGS` (nom, description, réplique) pour `spicyburger` ni pour les futurs plats.
- Build animé custom : seule la décision existe (session 12), pas de marche à suivre ; `ktools` non installé sur macOS ; alternative Don't Starve Mod Tools jamais évaluée.
- Incohérence `spikysalad` (config) vs "Spiky purée" (spec).

### Prochaine étape

**Étape 11** : STRINGS du spicy burger (pattern réutilisable), puis les 6 plats restants (en commençant par les crêpes et le parmentier, qui ont une icône vanilla), build animé commun en fin d'étape.

---

## Session 14 — 2026-12-26 → 2026-12-27

### Ce qui a été fait

Étapes 11, 12, 13 et 13bis terminées : **la phase 4 (plats exclusifs) est finie**. Tout a été testé en jeu par l'utilisateur.

- **Étape 11** : les 7 nouveaux plats (prefab, recette, textes, visuels). Fabrique commune `MakeDish(data)` dans `warly_dishes.lua`, buff de vitesse maison dans `warly_buffs.lua`, scripts d'images dans `tools/`.
- **Étape 12** : +15 faim et effets ×1.5 pour Warly sur ses plats, avec l'option `buff_duration`. Vérifié avec Wilson : aucun bonus.
- **Étape 13** : option `universal_dishes`, testée avec Wigfrid et Wurt.
- **Étape 13bis** : spiky fruit rolls = 2 pomegranate + 1 cactus, sans non-comestible.

Détails techniques : sections « Session 14 » de TECHNICAL.md.

### Décisions de design

- Soupe : **+12,5 %** de vitesse (moitié de la canne de marche).
- Le +15 faim **diminue avec la fraîcheur**, comme les plats préférés vanilla (demande de l'utilisateur).
- Les −20 % de dégâts des légumes rôtis s'appliquent aussi aux pertes de vie dues à la nourriture : comportement vanilla conservé.
- `universal_dishes` est OFF par défaut, pour garder l'identité de Wigfrid et Wurt.
- **Mémoire à 5 ou 6 plats abandonnée** : à reconsidérer seulement si des joueurs la demandent. Rien n'a été codé.

### Leçons de debugging

- **Perte ou gain de vie inattendu** : vérifier d'abord un buff de réduction actif, le plafond de vie du personnage et la mémoire alimentaire.
- **`spell.duration`** est la durée totale. Temps restant = `duration - lifetime`.
- **Temps restant d'un buff** : `ThePlayer.components.debuffable:GetDebuff("<buff>").components.timer:GetTimeLeft("buffover")`. Température : `ThePlayer.components.temperature.bellytime - GetTime()`.
- **Fraîcheur** : `c_give("<plat>").components.perishable:SetPercent(0.3)` donne un plat jaune, `0.1` un plat rouge.
- **Changer de personnage** : `c_despawn()`.

### Façon de travailler (utile au prochain agent)

- L'utilisateur colle le code lui-même, puis demande souvent « tout est au bon endroit ? » : relire les fichiers avec `git diff`. Pas d'interpréteur Lua sur la machine, donc pas de vérification de syntaxe automatique.
- Rythme : une étape à la fois, avec le code, le pourquoi, puis une liste de tests avec les commandes et les **valeurs attendues**.
- Déploiement : alias `sync-warly` de l'utilisateur (DEBUG.md), puis recharger le monde.
- Sources vanilla à jour : `scripts.zip` dans `dontstarve_steam.app/Contents/data/databundles/`. `Ressources/dst_scripts/` n'en contient qu'une partie.

### Restes mineurs

- Défaut rare non corrigé : si la taille de la mémoire est baissée en cours de partie, les anciens plats comptent encore jusqu'au repas suivant, alors que le HUD ne les montre plus (`GetOccurrences` parcourt toute la queue).
- Avant publication : Cookbook, et droits de Klei sur les dessins des DLC (voir TECHNICAL.md).

### Prochaine étape

**Étape 14 — Chef Pouch.** Commencer par « Chef Pouch — repères vanilla » en fin de TECHNICAL.md : le prefab vanilla `spicepack` couvre déjà l'essentiel.

---

## Session 15 — 2026-12-27

### Ce qui a été fait

Étapes 14, 15 et 16 terminées : **la phase 5 (items spéciaux et départ) est finie**. Tout a été testé en jeu par l'utilisateur, avec Warly et un autre personnage.

- **Étape 14, Chef Pouch** : prefab vanilla `spicepack` modifié (8 cases, pourrissement ×0.5, nouveau coût, équipable par Warly seulement).
- **Étape 15, Portable Crock Pot** : nouveau coût, cuisson à 70 % d'une marmite normale, utilisable par tous. Fabrication, pose et démontage réservés à Warly.
- **Étape 15, ajout** : les 15 plats exclusifs se cuisinent aussi dans la marmite des archives (`archive_cookpot`).
- **Étape 16, objets de départ** : marmite portable, citrouille, œuf, tomate, oignon. Option `start_with_pouch`.

Aucun nouveau prefab : tout est dans `modmain.lua` et `modinfo.lua`. Détails techniques : trois dernières sections de TECHNICAL.md.

### Décisions de design

- Marmite portable : **2 marbres** au lieu des 3 prévus.
- **Marteau** : tout joueur peut replier la marmite portable en objet, comme en vanilla. Conservé, car rien n'est détruit et seul Warly peut la reposer.
- **Trois plats vanilla retirés** : `freshfruitcrepes`, `potatosouffle`, `dragonchilisalad`. Sans cela, l'ouverture de la marmite portable à tous les aurait rendus cuisinables par n'importe qui.
- **Chef Pouch posé au sol** : un autre joueur peut le fouiller (d'après le code), comme en vanilla.

### Leçons de debugging

- **Pourrissement à 0.375 au lieu de 0.5 dans le sac** : c'était l'hiver (×0.75 sous 0 °C), pas l'ancien bonus du sac, qui a la même valeur. Vérifier la saison et la température avant tout test de pourrissement.
- **Avant de retirer une protection vanilla** (tag, restriction), chercher tout ce qu'elle protégeait : `mastercookware` couvrait trois actions, et indirectement les recettes sans `warly_only`.

### Prochaine étape

**Étape 17 — duplication de plats.** Repères vus dans `stewer.lua`, rien n'est codé :

- `Stewer:Harvest` donne déjà plusieurs exemplaires via `recipe.stacksize`, mais ce nombre est fixe pour chaque recette. Il faudra le tirer au hasard à chaque cuisson.
- `Stewer:StartCooking` mémorise le cuisinier (`chef_id`, sauvegardé). Le mod enveloppe déjà cette fonction pour `WARLY_CURRENT_CHEF`.
- À décider : qui compte quand Warly cuisine et qu'un autre joueur récolte, et si l'expérience est liée au personnage ou au monde.

---

## Session 16 — 2026-12-27 (suite)

### Ce qui a été fait

Étapes 17, 17bis et 18 terminées : **la phase 6 (duplication de plats) est finie**. Tout a été testé en jeu par l'utilisateur.

- **Étape 17, indicateur visuel** : nombre d'objets affiché en haut à droite du plat prêt, avec une position réglée pour chaque type de marmite.
- **Étape 17bis, duplication** : nouveau composant `warly_cookingexperience`, qui compte les cuissons par plat et tire de 1 à 5 portions.
- **Étape 18, option** : `duplication_max_cooks` (10, 20, 50 par défaut, 100 ou OFF).

Détails techniques : section « Duplication de plats » de TECHNICAL.md.

### Décisions de design

- Le nombre de portions est **tiré au lancement** de la cuisson et révélé à la fin.
- **Tout joueur qui récolte** reçoit toutes les portions.
- L'expérience est **propre au personnage** et perdue s'il change de personnage.
- **Une cuisson = 1 point**, quel que soit le nombre d'objets, notamment pour que 15 dragées ne donnent pas trop d'expérience d'un coup.
- **Tirage bas = meilleur résultat**, comme dans les jeux de rôle.
- Les **dragées** sont multipliées aussi : 3 × portions.
- En mode **OFF**, l'expérience continue d'être comptée.

### Prochaine étape

**Phase 7, étape 19 — tests divers**, dans une nouvelle conversation :

- Phrases de Warly sur la Portable Crock Pot et le Chef Pouch : vérifier d'abord ce que vanilla fournit.
- Autres tests généraux. Suggestion : un serveur dédié avec un deuxième joueur, pour vérifier côté client le chiffre sur la marmite, le HUD et les restrictions de Warly.

---

## Session 17 — 2026-12-28

### Ce qui a été fait

Finitions de la phase 6, testées en jeu par l'utilisateur, sauf l'option client.

- **Halo doré** derrière la marmite à partir de 2 portions, plus grand et plus intense jusqu'à 5. Nouveaux fichiers : `anim/warly_pot_halo.zip` et `tools/make_halo.py`.
- **Chiffre** en gris chaud au lieu de blanc.
- **Option OFF** : retour complet à l'affichage vanilla, y compris pour les dragées.
- **HUD de la mémoire alimentaire** : `show_hud` et `hud_y_offset` deviennent des options client. **À tester avec d'autres joueurs.**

Détails techniques : sections « Duplication de plats » et « Options serveur et options client » de TECHNICAL.md.

### Décisions de design

- **Halo doré plutôt que blanc**, étoiles ou pile de plats : il évoque la réussite et devait mieux ressortir sur la neige. Le chiffre est conservé pour l'information exacte.
- **Taille du halo propre à chaque marmite** : normale +10 %, archives inchangée, portable −10 %.
- **Le chiffre ne suit pas la lumière ambiante** : trop complexe pour l'intérêt.

### Prochaine étape

**Phase 7, étape 19 — tests divers**, dans une nouvelle conversation :

- Phrases de Warly sur la Portable Crock Pot et le Chef Pouch : vérifier d'abord ce que vanilla fournit.
- Tests à plusieurs, si possible sur un serveur dédié : options client du HUD, chiffre et halo sur la marmite, restrictions de Warly.

---

## Session 18 — 2026-12-28 → 2026-12-29

### Ce qui a été fait

Étape 19 terminée : **la phase 7 (tests finaux) est finie**. Tout a été testé en jeu par l'utilisateur, en solo.

- **Phrases de Warly** : vanilla en a déjà pour la marmite portable, le Chef Pouch et la marmite des archives. Rien à écrire.
- **Mémoire de 2, 3 ou 4 repas** : dépend maintenant de l'âge du joueur, plus du monde.
- **HUD de la mémoire** : ne passe plus derrière les cases du sac. Trois positions selon les réglages, et le slot du haut évite la lune la nuit. `hud_y_offset` est remplacée par `hud_offset_x` et `hud_offset_y`.
- **Glowberry mousse** : sa durée passait de 720 à 960 s après un rechargement. Corrigé.
- **Sweet smoothie** : durée de pourrissement ajoutée à la recette, pour la marmite.
- **Écran de sélection** : bonnes valeurs de faim et de santé mentale, nouvelle description.
- **Inspection d'un plat** : Warly signale s'il est dans sa mémoire.

Vérifiés sans autre changement : buffs et expérience après rechargement et dans les grottes, inventaire plein, +15 faim et péremption, `universal_dishes`, même plat à effet mangé deux fois.

Détails techniques dans TECHNICAL.md : « Taille de la mémoire », « Position du HUD de la mémoire », « Rechargement de la partie ».

### Décisions de design

- **4 slots conservés** en fin de progression.
- **Mourir fait perdre les effets des plats** : accepté, c'est une juste punition.
- **Plat multiple pourri dans la marmite = 1 seul pourri** : accepté.
- **Cookbook** : on ne fait rien, sujet clos.

### Leçons de debugging

- `c_findnext` ne donne pas l'objet le plus proche : utiliser `FindClosestEntity`.
- Vérifier que la console est en REMOTE avant de conclure qu'une commande ne marche pas.
- Tester l'interface de jour **et** de nuit, avec et sans Combined Status.

### Façon de travailler (utile au prochain agent)

Pour un choix de design, donner d'abord des observations et des idées. Ne fournir le code qu'une fois le concept validé par l'utilisateur.

### Prochaine étape

**Phase 8, étape 20 — images du mod**, puis étape 21, documentation.

- Expliquer dans la description du mod où trouver les options du HUD : menu principal → Mods, pas dans Host Game.
- Les tests à plusieurs restent à faire (étape 23) : options client du HUD, chiffre et halo sur la marmite, restrictions de Warly.
- Ménage possible : anciens blocs commentés dans `modmain.lua` et `warly_foodmemory.lua`.

---

## Session 19 — 2026-12-29

### Ce qui a été fait

Suite et fin de l'étape 19 : relecture complète du code, comparé au code vanilla. **La phase 7 est terminée.**

**Trois bugs corrigés**, chacun vérifié en jeu avant et après :

- **HUD figé dans un monde sans grottes** : la variable réseau de la mémoire était déclarée deux fois. Elle l'est maintenant une seule fois, sur le serveur et tous les clients.
- **Lumière de la glowberry mousse** : le rayon baissait trop tôt côté serveur. Le même fondu tourne maintenant des deux côtés.
- **Option de mémoire réduite en cours de partie** : des repas absents du HUD comptaient encore.

**Nettoyage** de `modmain.lua`, `warly_foodmemory.lua` et `warly_dishes.lua` : code commenté et code inutile supprimés (post-init `portableblender`, `oneatenfn` et `prefabs` des recettes), deux hooks `stewer` fusionnés, commentaires traduits en anglais.

Testés après le nettoyage : plats exclusifs dans les marmites normale et portable, autre personnage, grim galette, fish cordon bleu, volt goat, HUD, portions multiples, marmites détruites au marteau et à la torche, mort et résurrection (la mémoire est conservée).

**Non testé** : la manette, et tout ce qui se joue à plusieurs.

Détails techniques dans TECHNICAL.md : « `net_string` », « Taille de la mémoire », « Le fondu doit tourner sur le serveur aussi ».

### Décisions de design

- **Portail céleste** : l'âge du joueur est conservé, mais l'expérience de cuisine et les derniers plats s'effacent. On n'y touche pas.

### Leçons de debugging

- **Tester aussi un monde sans grottes** : serveur et client y sont le même programme, ce qui révèle d'autres bugs.
- Lancer `sync-warly` avant de tester une correction, et reproduire le bug avec l'ancien code d'abord.
- `c_despawn()` n'est pas un vrai changement de personnage : il remet l'âge à 0.
- Chercher `duplicate lua` et `LUA ERROR` dans les logs, même quand tout semble marcher.

### Prochaine étape

**Phase 8, étape 20 — images du mod.** Idée proposée, pas encore validée : la tête de Warly devant le halo doré, avec la marmite au premier plan. Une seule illustration carrée, réduite en 128×128 pour le jeu.

À ajouter aux tests à plusieurs (étape 23) :

- un autre joueur voit Warly manger, sans erreur dans son log ;
- il reste éclairé près de Warly après une glowberry mousse.
