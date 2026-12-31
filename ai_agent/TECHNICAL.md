# Warly Mod — Référence technique

## Architecture prévue

```
modmain.lua                          ← point d'entrée
scripts/
  warly_config.lua                   ← constantes (N par seuil, malus, listes de plats)
  components/
    warly_foodmemory.lua             ← nouveau composant (remplace foodmemory pour Warly)
    warly_cookingexperience.lua      ← nouveau composant (cuissons par plat, tirage des portions)
  prefabs/
    warly_dishes.lua                 ← 15 plats exclusifs
```

**Principe :** ne pas modifier les composants vanilla (`foodmemory.lua`, `eater.lua`) — créer des composants propres pour Warly et hooker les comportements existants.

---

## Leçons apprises en Phase 1 (debugging)

### Timing de `AddPrefabPostInit`

`AddPrefabPostInit("warly", fn)` est appelé dès la **sélection du personnage**, avant que `TheWorld` existe. Ce n'est pas un bug — c'est le comportement normal de DST.

**Conséquence critique :** le callback ne se déclenche qu'une seule fois à la création de l'entité. Si on retourne trop tôt (guard `if not TheWorld then return end`), le code ne s'exécutera jamais, même en jeu.

**Pattern correct :**
```lua
AddPrefabPostInit("warly", function(inst)
    -- Sans guard : fonctionne même sans TheWorld
    inst:RemoveTag("expertchef")
    inst:RemoveTag("professionalchef")

    -- Avec guard component (composants server-side seulement)
    if inst.components.hunger then
        inst.components.hunger:SetMax(200)
        inst.components.hunger:SetRate(TUNING.WILSON_HUNGER_RATE)
    end
end)
```

### `AddComponentPostInit` vs `AddPrefabPostInit` pour les stats

`AddComponentPostInit("hunger", fn)` se déclenche quand le composant est **créé** (pendant l'exécution de `warly.lua`). Le reste de `warly.lua` continue ensuite et peut **écraser** les valeurs définies dans le ComponentPostInit.

→ Pour modifier `hunger:SetMax()` : utiliser **`AddPrefabPostInit`**, qui s'exécute après toute l'initialisation vanilla.  
→ `AddComponentPostInit` est utile uniquement si la valeur n'est pas réécrite par le prefab ensuite.

### `RemoveTag` sans `TheWorld`

`RemoveTag` ne nécessite pas `TheWorld` : il peut être appelé sans guard. Les objets de départ ne se règlent plus ici, mais dans `TUNING` : voir « Objets de départ (étape 16) » en fin de fichier.

### Accès aux recettes depuis `modmain.lua`

- `GetValidRecipe()` **n'existe pas** dans l'environnement mod → crash
- Accès correct : `GLOBAL.AllRecipes["nom_de_la_recette"]`
- Les recettes sont chargées avant les mods → `AllRecipes` est bien peuplé

**Recettes spices à désactiver (masterchef) :**
```lua
-- portablecookpot_item = à garder !
"portablespicer_item"   -- spice grinder
"portableblender_item"  -- blender (attention : _item, pas portableblender)
"spicepack"             -- sac à dos pour épices
```

### Refus de manger : `PrefersToEat` vs `Eat`

**Ne pas** hooker `Eat()` pour refuser un aliment. `Eat()` est appelé **pendant** l'animation d'eat (depuis `ACTIONS.EAT.fn`) — à ce stade l'animation a déjà démarré et le son joue. Retourner nil depuis `Eat()` arrête la consommation mais laisse l'animation se terminer, puis déclenche ACTIONFAIL ("I cannot do that").

**Pattern correct** : hooker `PrefersToEat()`. SGwilson l'appelle dans son ActionHandler **avant** de décider quelle animation lancer :

```lua
-- SGwilson.lua ligne 1168
if not inst.components.eater:PrefersToEat(obj) then
    inst:PushEvent("wonteatfood", { food = obj })
    return  -- jamais d'animation d'eat
end
```

→ `PrefersToEat` retourne false → `wonteatfood` pushé → `GoToState("refuseeat")` → animation de refus correcte, pas de son, pas d'ACTIONFAIL.

Pour le speech de refus : écouter l'event `"wonteatfood"` avec un guard sur `GetMultiplier == 0` (pour ne parler que lors d'un refus mémoire, pas d'un refus diète).

### `GetString` et le sandbox mod

`GetString(inst, key1, key2)` est une fonction du moteur DST qui cherche les strings de personnage dans `STRINGS.CHARACTERS`. Elle n'est **pas importée automatiquement** dans le sandbox de `modmain.lua`.

→ Dans les closures de `modmain.lua` (callbacks `AddPrefabPostInit`, listeners `ListenForEvent`...), utiliser **`GLOBAL.GetString(...)`** et non `GetString(...)`.

`TUNING` est accessible directement, mais pas les autres globales : `GLOBAL.STRINGS`, `GLOBAL.FOODTYPE`, `GLOBAL.GetString`... (liste complète de l'environnement : `CreateEnvironment` dans `mods.lua`). Dans les fichiers de prefabs (`scripts/prefabs/`), tout est accessible sans préfixe.

### `require("warly_config")` dans les composants custom

Quand DST charge un composant via `inst:AddComponent("warly_foodmemory")`, il exécute `scripts/components/warly_foodmemory.lua` dans l'**environnement global du jeu** (pas le sandbox mod). Un `require("warly_config")` dans ce fichier cherche `scripts/warly_config.lua` dans le dossier mod et l'exécute dans l'env global du jeu. `WARLY_CONFIG = { ... }` défini sans `local` devient alors un global jeu accessible depuis partout.

### Debug console en jeu

| Mode | `ThePlayer` | Composants | Output `print()` |
|------|------------|-----------|-----------------|
| LOCAL | Entité client | Pas de composants gameplay (hunger = nil) | Affiché à l'écran |
| REMOTE | Entité serveur | Composants disponibles | Va dans le server log |

→ En REMOTE, utiliser **`c_announce(tostring(val))`** pour voir le résultat à l'écran.  
→ Tags visibles en LOCAL ≠ tags serveur — toujours vérifier en REMOTE pour le gameplay.

### Symlinks DST sur Linux

DST sur Linux **ne suit pas les symlinks** pour les mods. Solution : copie directe avec `rsync`.

```bash
# Alias dans ~/.bashrc
alias sync-warly='rsync -av --exclude=".*" --exclude=".git" --exclude=".gitignore" \
  --exclude="Ressources" --exclude="ai_agent" --exclude="CLAUDE.md" \
  /home/arthur/Code/DSTmod_Warly/ \
  "/home/arthur/.steam/steam/steamapps/common/Don'\''t Starve Together/mods/WARLY_Overhaul/"'
```

Workflow : modifier le code → `sync-warly` → recharger le monde (`Ctrl+L` ou relance).

---

## Analyse du code source DST

### 1. `scripts/components/foodmemory.lua`
- Système basé sur des timers (dict par prefab, expire après `WARLY_SAME_OLD_COOLDOWN` = 2 jours)
- Multiplicateurs vanilla : `{0.9, 0.8, 0.65, 0.5, 0.3}` — jamais 0, pas de refus réel
- → À remplacer entièrement par la queue FIFO

### 2. `scripts/components/eater.lua`
- Le multiplicateur foodmemory est appliqué aux 3 stats dans `Eater:Eat()`
- Hook utile : `eater.custom_stats_mod_fn(inst, hp, hunger, sanity, food, feeder)`
- Pas de logique de refus en vanilla → à implémenter via patch de `Eat()` sur l'instance

### 3. `scripts/prefabs/warly.lua`
- Seulement 45 lignes. Utilise `SetPrefersEatingTag("preparedfood")` pour la restriction crock pot
- Hunger vanilla = 250 (pas 200), hunger rate +20% (`WARLY_HUNGER_RATE_MODIFIER = 1.2`)

### 4. `scripts/preparedfoods_warly.lua`
- Plusieurs de nos 15 plats existent déjà : `moqueca`, `monstertartare`, `glowberrymousse`, `bonesoup` (→ bone bouillon), `nightmarepie` (→ grim galette), `frogfishbowl` (→ fish cordon bleu), `gazpacho` (→ asparagazpacho) → à modifier, pas à recréer
- Patterns de buffs déjà en place : `AddDebuff("buff_electricattack")`, `AddDebuff("buff_moistureimmunity")`, `SpawnPrefab("wormlight_light_greater")`, swap HP↔Sanité via `DoDelta`, champs `temperature` / `temperatureduration`

### 5. `scripts/prefabs/spicepack.lua`
- Sac à dos craftable de Warly pour transporter ses épices (slot BODY, container 2×3)
- Tag `foodpreserver` — ralentit la dégradation alimentaire
- Build `swap_chefpack` — c'est le visuel du Chef Pouch
- → Base du Chef Pouch du mod : voir « Chef Pouch (étape 14) » en fin de fichier

### 6. `scripts/components/wisecracker.lua`
- Composant qui gère **tous les dialogues automatiques** de Warly (et des autres personnages)
- Branche un listener `oneat` qui choisit le speech selon l'état du plat :
  - `foodmemory:GetMemoryCount(prefab) > 0` → `SAME_OLD_N` (N = count, min(5, count))
  - sinon + `masterchef` tag → `TASTY` (masterfood), `PREPARED`, `RAW`, `DRIED`, ou `COOKED`
- Si `foodmemory` est nil (composant supprimé), count vaut toujours 0 → Warly dit toujours TASTY/PREPARED, jamais SAME_OLD
- **Pattern proxy** : plutôt que supprimer `foodmemory`, patcher ses méthodes directement sur l'instance pour rediriger vers notre composant :
  ```lua
  inst.components.foodmemory.GetMemoryCount = function(self, prefab)
      return inst.components.warly_foodmemory:GetOccurrences(prefab)
  end
  inst.components.foodmemory.GetFoodMultiplier = function(self, prefab) return 1 end
  inst.components.foodmemory.RememberFood = function(self, prefab) end
  ```
- **Ordre des listeners `oneat`** : wisecracker s'enregistre pendant `master_postinit`, notre listener dans `AddPrefabPostInit` → notre listener fire **après** wisecracker → `talker:Say()` dans notre listener écrase naturellement le speech de wisecracker

### 7. `scripts/spicedfoods.lua`
- Contient les buffs du système d'assaisonnement réutilisables :
  - `buff_workeffectiveness` (sucre/honey crystals → Sweet smoothie)
  - `buff_attack` (chili → Spiky salad)
  - `buff_playerabsorption` (garlic → Roasted vegetables)
- Ces prefabs de buff sont autonomes, utilisables même après suppression du système de spices

---

## Séparation client/serveur DST — critique pour les widgets HUD

### Contexte général

En jeu DST (solo ou listen server), il y a **deux contextes Lua distincts** : serveur et client. Les mods s'exécutent dans les deux, mais les données ne sont pas automatiquement partagées.

### `AddClassPostConstruct` et les widgets

- `AddClassPostConstruct("widgets/statusdisplays", fn)` s'exécute dans le contexte **client**
- `self.owner` dans le widget = entité **client** de Warly
- L'entité client a les **replica components** (`health`, `hunger`, `sanity` via `.replica`) mais **PAS** les composants serveur (`eater`, `warly_foodmemory`...)
- `self.owner.components.warly_foodmemory` = **nil** depuis un widget

### `Ents` depuis le contexte client

- `Ents` en console LOCAL (client) = `ClientEnts` (entités client, PAS serveur)
- `GLOBAL.Ents` dans `AddClassPostConstruct` = idem
- `pairs(GLOBAL.Ents)` n'itère que les entités client → ne trouvera jamais `warly_foodmemory`

### Les deux entités Warly

Il existe **deux** entités Warly dans le jeu :

1. **Entité de sélection** : créée à l'écran de sélection, avant `TheWorld`. `inst.components.eater` est nil → guard `if inst.components.eater then` empêche d'ajouter `warly_foodmemory`. C'est cette entité que `self.owner.GUID` pointe côté client.
2. **Entité de monde** : créée à l'entrée dans le monde, avec `eater` et `warly_foodmemory`. C'est celle que `ThePlayer` en console REMOTE retourne.

**Diagnostic** :
```lua
-- LOCAL console (entité sélection, sans composant) :
print(Ents[ThePlayer.GUID].components.warly_foodmemory)  -- nil

-- REMOTE console (entité monde, avec composant) :
c_announce(tostring(ThePlayer.components.warly_foodmemory))  -- table: 0x...
```

### Events forwardés client ↔ serveur

Les events DST sont forwardés du serveur vers le client. Quand `Eater:Eat()` fire `oneat` sur l'entité serveur, l'entité client reçoit aussi l'event → `ListenForEvent("oneat", fn, self.owner)` se déclenche dans le widget.

**Danger** : ne jamais exécuter d'opérations widget (`KillAllChildren`, création de widgets...) directement dans un listener `oneat`. Cela s'exécute dans la pile de `Eater:Eat()` côté serveur → crash → déconnexion.

**Pattern correct** : toujours déférer avec `DoStaticTaskInTime` :
```lua
self.inst:ListenForEvent("oneat", function()
    self.inst:DoStaticTaskInTime(0, function()
        RefreshIcons()
    end)
end, self.owner)
```

### Synchroniser données serveur → widget client

Solution DST-standard : **`net_string`**.

```lua
-- Serveur ET client (AddPrefabPostInit, hors de tout guard) :
inst._warly_mem_str = GLOBAL.net_string(inst.GUID, "warly_mem_queue", "warlymemqueueupdate")

-- Serveur seulement :
inst._warly_mem_str:set(...)  -- "N,plat1,plat2", voir SyncMemory plus bas

-- Client (AddClassPostConstruct) : relire la variable existante, ne pas en créer une autre
local mem_net = self.owner._warly_mem_str
local encoded = mem_net:value()  -- lire la valeur synchro
self.inst:ListenForEvent("warlymemqueueupdate", fn, self.owner)  -- écouter les updates
```

### `net_string` — variable réseau serveur → client

`net_string(guid, name, dirty_event)` crée une variable réseau synchronisée automatiquement du serveur vers le client. Elle doit être créée dans les deux contextes (serveur ET client) avec le même GUID et le même nom.

**Règles critiques :**

1. **`GLOBAL.net_string(...)` requis** dans le sandbox mod (comme `GLOBAL.GetString`) — `net_string` n'est pas importé automatiquement.

2. **Déclarer la variable une seule fois par entité, hors de tout guard** (corrigé en session 19). `AddPrefabPostInit` s'exécute sur le serveur et sur chaque client : une déclaration avant `if inst.components.eater then` suffit pour tous. Le HUD lit ensuite `self.owner._warly_mem_str`.

   **Ancienne méthode, à ne pas reprendre** : déclarer dans le guard `eater` côté serveur, puis une seconde fois dans le HUD côté client.
   - **Monde sans grottes** : serveur et client sont le même programme, donc la variable est créée deux fois. Le serveur écrit dans la première, le HUD lit la seconde : **le HUD ne se met jamais à jour**. Le `client_log.txt` contient :
     ```
     [Net] duplicate lua network variable "warly_mem_queue" in entity warly[GUID] ... ; the later declaration replaces the earlier one
     ```
     Sur la version 768999 du jeu, c'est un simple avertissement. Nos premières notes parlaient d'un crash (`Assert failure 'BREAKPT:' at Entity.cpp`).
   - **À plusieurs** : le client d'un autre joueur voit Warly sans avoir déclaré la variable. Conséquence non observée, à vérifier à l'étape 23.

3. **Envoyer l'état initial** via `DoStaticTaskInTime(0)` après `AddComponent` pour les saves chargées (`OnLoad` a déjà peuplé la queue).

4. **Pattern complet** : le serveur envoie `"N,plat1,plat2,..."`, où N est le nombre de slots. Le client ne peut pas calculer N lui-même : le composant `age` n'existe que côté serveur.
   ```lua
   -- Serveur et client (avant le guard eater) :
   inst._warly_mem_str = GLOBAL.net_string(inst.GUID, "warly_mem_queue", "warlymemqueueupdate")

   -- Serveur (dans le guard eater) :
   local function SyncMemory()
       local memory = inst.components.warly_foodmemory
       if memory == nil then return end
       local parts = { memory:GetMemorySize() }
       for _, dish in ipairs(memory.queue) do table.insert(parts, dish) end
       inst._warly_mem_str:set(table.concat(parts, ","))
   end
   inst:DoStaticTaskInTime(0, SyncMemory) -- état initial, sauvegarde chargée
   inst:DoPeriodicTask(10, SyncMemory)    -- N augmente avec l'âge
   -- Dans oneat, après RememberFood : SyncMemory()

   -- Client (dans AddClassPostConstruct) :
   local mem_net = self.owner._warly_mem_str
   -- Écouter : ListenForEvent("warlymemqueueupdate", fn, self.owner)
   -- Après découpage de mem_net:value() dans queue :
   local N = GLOBAL.tonumber(table.remove(queue, 1) or "") or GLOBAL.WARLY_CONFIG.MEMORY_SIZES[1]
   ```
   Le `or ""` est nécessaire : sur une table vide, `table.remove` ne renvoie aucune valeur, et `tonumber()` sans argument plante.

### Taille de la mémoire : l'âge du joueur

`GetMemorySize` utilise `components.age:GetAgeInDays()`, et non plus `TheWorld.state.cycles`. Un joueur qui rejoint un vieux monde commence donc à 2 slots. Seuils inchangés : 35 et 70 jours.

- L'âge commence à 0, il est sauvegardé, et n'avance ni hors connexion ni en fantôme.
- Il est conservé lors d'un changement de personnage au portail (`SaveForReroll`) : c'est l'âge du **joueur** dans ce monde, pas celui de Warly.
- `c_despawn()` ne passe pas par `SaveForReroll` : l'âge retombe à 0. Pour tester un vrai changement de personnage, utiliser le portail céleste (`multiplayer_portal_moonrock` et `moonrockidol`, en surface).
- Le portail efface en revanche les derniers plats et l'expérience de cuisine : choix assumé (session 19).
- Si l'option `memory_size` est réduite en cours de partie, la file sauvegardée reste plus longue que N jusqu'au repas suivant. `GetOccurrences` ne compte donc que les N derniers plats.

Tester 4 slots (REMOTE), puis attendre jusqu'à 10 s :

```lua
ThePlayer.components.age.saved_age = 70 * TUNING.TOTAL_DAY_TIME
```

### `GetModConfigData` dans les callbacks différés

`GetModConfigData("option_name")` n'est **pas accessible** à l'intérieur d'un `DoStaticTaskInTime` ou d'un `ListenForEvent` — retourne `nil` dans ces contextes.

**Pattern correct** : lire la valeur au niveau du callback parent et capturer dans une variable locale :
```lua
AddClassPostConstruct("widgets/statusdisplays", function(self)
    local y_offset = GetModConfigData("hud_offset_y", true) or 0  -- ← ici (true = réglage du joueur)

    self.inst:DoStaticTaskInTime(0, function()
        -- y_offset est accessible ici via closure
        self.warly_memory:SetPosition(x, y + y_offset, 0)
    end)
end)
```

### Options serveur et options client

Par défaut, une option est choisie par l'hôte et vaut pour tous les joueurs. `show_hud`, `hud_offset_x` et `hud_offset_y` ne changent que l'affichage : chaque joueur les règle pour lui-même.

- **`modinfo.lua`** : `client = true` dans l'option la retire de l'écran de configuration du serveur. Le joueur la règle depuis le menu principal : **Mods** → Server Mods → Warly Overhaul → Configure Mod (pas dans Host Game). Cet écran montre aussi les options serveur, mais elles n'y ont pas d'effet sur le serveur rejoint.
- **`modmain.lua`** : `GetModConfigData("nom", true)` lit le réglage du joueur. Sans `true`, on lit celui du serveur.
- `memory_size` reste une option serveur : c'est une règle du jeu. Le HUD reçoit le nombre de slots du serveur.

Reste à tester avec plusieurs joueurs. Le mod doit être installé chez tous les joueurs, même sans Warly (`all_clients_require_mod = true`).

### Assets UIAnim pour les badges de style DST

Le widget `Badge` vanilla (`scripts/widgets/badge.lua`) utilise :

| Couche        | Bank           | Build          | Animation |
|---------------|----------------|----------------|-----------|
| Fond neutre   | `status_clear_bg` | `status_clear_bg` | `backing` |
| Fond jauge    | `status_meter` | `status_meter` | `bg`      |
| Contour doré  | `status_meter` | `status_meter` | `frame`   |
| Jauge fill    | `status_meter` | `status_meter` | `anim`    |

**Attention** : `status_meter`/`bg` n'est PAS un fond neutre — c'est l'animation de jauge vide, qui affiche un rouge sombre par défaut. Pour un fond neutre, utiliser `status_clear_bg`/`backing`.

**Ordre des layers** (important) : le dernier enfant ajouté est rendu au premier plan. Pour que le contour soit visible par-dessus l'icône :
```lua
slot:AddChild(bg)    -- fond derrière
slot:AddChild(icon)  -- icône au milieu
slot:AddChild(frame) -- contour doré devant
```

### Position du HUD de la mémoire

`PlaceMemory(N)` dans `modmain.lua` choisit entre trois positions. Le but est de ne jamais passer derrière les cases du sac détaché, à droite de l'écran.

| Cas | Position de la colonne |
|---|---|
| Sac intégré à l'inventaire, ou manette | sous la jauge de santé : `heart.x + 10`, `heart.y - 116` |
| Sac détaché, jauges vanilla | à gauche de la faim, au-dessus de la jauge de bateau ; elle grandit vers le haut |
| Sac détaché, Combined Status | à gauche de la faim, alignée en haut (`hunger.y + 7`) ; elle grandit vers le bas |

- **Le réglage compte, pas le port du sac** : `TheInput:ControllerAttached() or Profile:GetIntegratedBackpack()`. La colonne ne bouge donc pas quand on équipe un sac.
- **Reconnaître Combined Status** : il aligne la jauge de bateau sous la faim. En vanilla, elle est plus à gauche (`boat.x < hunger.x`).
- **La lune** : la nuit, l'horloge vanilla l'affiche à l'endroit du 4e slot. Avec 4 slots et les jauges vanilla, celui du haut se décale de 36 unités à gauche. Pas dans les grottes : `isnight` y est toujours vrai, mais il n'y a pas de lune.
- **Mises à jour** : `continuefrompause` (réglage du sac modifié dans le menu pause), `WatchWorldState("isnight")` et chaque message du serveur.
- **Décalage du joueur** : `hud_offset_x` et `hud_offset_y`, de -50 à +50 (positif = droite / haut), ajoutés à la position calculée.

### Méthode de debug : widget invisible

Toujours commencer par un élément évident avant d'ajouter de la complexité :

```lua
local Text = _require("widgets/text")
local label = container:AddChild(Text(GLOBAL.DEFAULTFONT, 20, "HUD OK"))
label:SetColour(1, 0, 0, 1)  -- rouge vif
```

Si le texte n'apparaît pas → problème de positionnement ou d'exécution du callback.
Si le texte apparaît → la base fonctionne, on peut ajouter UIAnim, Image, data.

### Positions de référence dans `statusdisplays`

| Badge | Vanilla (x, y) | Combined Status (x, y) |
|-------|---------------|------------------------|
| `self.stomach` (faim) | (-40, 20) | (-62, 35) |
| `self.brain` (sanité) | (0, -40) | (0, 35) |
| `self.heart` (santé) | (40, 20) | (62, 35) |
| `self.moisturemeter` | (0, -115) | (0, -52) |
| `self.boatmeter` | (-80, -40) | (-62, -52) |

---

## Leçons apprises en Phase 4 (plats exclusifs)

### Restriction "Warly uniquement" via le stewer

Le paramètre `cooker` dans `test(cooker, names, tags)` est une **string** (nom du prefab du crock pot, ex : `"cookpot"`), pas l'entité. Il est impossible d'appeler des méthodes dessus.

Source : `stewer.lua` ligne 147 :
```lua
self.product, cooktime = cooking.CalculateRecipe(self.inst.prefab, self.ingredient_prefabs)
```

**Pattern correct** : hook sur `Stewer:StartCooking(doer)` pour capturer le joueur dans un global avant que `CalculateRecipe` soit appelé :

```lua
-- Pré-déclarer au top-level (strict.lua interdit l'assignation depuis une fn Lua)
GLOBAL.WARLY_CURRENT_CHEF = nil

AddComponentPostInit("stewer", function(self)
    local orig = self.StartCooking
    self.StartCooking = function(stewer, doer, ...)
        GLOBAL.WARLY_CURRENT_CHEF = doer
        orig(stewer, doer, ...)
        GLOBAL.WARLY_CURRENT_CHEF = nil
    end
end)

local function warly_only(test_fn)
    return function(cooker, names, tags)
        local chef = GLOBAL.WARLY_CURRENT_CHEF
        if chef == nil or not chef:HasTag("masterchef") then return false end
        return test_fn(cooker, names, tags)
    end
end
```

Depuis la session 19, ce hook est fusionné avec celui de la duplication : un seul `AddComponentPostInit("stewer")` définit le chef, appelle vanilla, efface le chef, puis tire le nombre de portions.

### `strict.lua` — assignation de globaux depuis les fonctions Lua

`strict.lua` autorise l'assignation à des globaux non déclarés uniquement depuis un **main chunk** (`debug.getinfo(2,"S").what == "main"`). Depuis une fonction Lua (`"Lua"`), l'assignation à un global non déclaré lève une erreur.

**Règle** : tout global écrit à runtime depuis une fonction doit être pré-déclaré au top-level de modmain.lua :
```lua
GLOBAL.WARLY_CURRENT_CHEF = nil   -- top-level = OK
-- plus tard dans une fonction :
GLOBAL.WARLY_CURRENT_CHEF = doer  -- OK car déclaré
```

### Globals exposés dans le sandbox mod (Phase 4)

| Accès | Exemples |
|-------|---------|
| Direct (mod API) | `AddCookerRecipe`, `AddPrefabPostInit`, `AddComponentPostInit` |
| Via `GLOBAL.` | `FOODTYPE`, `STRINGS`, `AllRecipes`, `net_string`, `GetString` |
| Direct (tables) | `TUNING` |

### Durées des buffs vanilla vs mod

Les buffs alimentaires vanilla utilisent `day_time` (phase de jour uniquement = `seg_time × 10`), pas un jour complet :

| Constante | Valeur | Durée réelle |
|-----------|--------|-------------|
| `BUFF_MOISTUREIMMUNITY_DURATION` | `day_time` | ~5 min (10 segments) |
| `BUFF_ELECTRICATTACK_DURATION` | `day_time` | ~5 min (10 segments) |
| `BUFF_FOOD_TEMP_DURATION` | `day_time` | ~5 min (10 segments) |
| `TUNING.TOTAL_DAY_TIME` | `seg_time × 16` | ~8 min (16 segments) |

**"1 jour"** dans les specs du mod = `TUNING.TOTAL_DAY_TIME` (cycle complet jour + crépuscule + nuit).

### `edible.oneaten` vs `edible.oneatenfn` — champ critique

Dans le composant edible, la fonction de consommation est stockée dans **`self.oneaten`** (via `SetOnEatenFn()`), pas dans `self.oneatenfn`.

```lua
-- edible.lua
function Edible:SetOnEatenFn(fn)
    self.oneaten = fn      -- ← champ réel
end
function Edible:OnEaten(eater)
    if self.oneaten ~= nil then
        self.oneaten(self.inst, eater)  -- ← appelé avec (food, eater)
    end
    ...
end
```

`MakePreparedFood` (dans `prefabs/preparedfoods.lua`) appelle `inst.components.edible:SetOnEatenFn(data.oneatenfn)`. Donc le champ `data.oneatenfn` du fichier vanilla est bien stocké, mais sous le nom `oneaten`.

**Piège** : écrire `inst.components.edible.oneatenfn = fn` n'a aucun effet — ce champ n'est jamais lu par le moteur.

### `oneatenfn` dans la table de recette `cooking.recipes` — jamais appelé

La table passée à `cooking.recipes["cookpot"]["nom"] = recipe` détermine **uniquement quel prefab est produit** (via `CalculateRecipe`). Les champs `oneatenfn`, `temperature`, `temperatureduration` dans cette table **ne sont pas appliqués au prefab** — ils sont ignorés côté comportement.

Les comportements à la consommation viennent exclusivement de `edible.oneaten`, `edible.temperaturedelta`, `edible.temperatureduration` définis par `MakePreparedFood` depuis les fichiers vanilla `preparedfoods_warly.lua` / `preparedfoods.lua`.

→ Pour modifier ces comportements : utiliser **`AddPrefabPostInit`** sur le prefab de nourriture.

### Pattern : override durée d'un buff alimentaire

> Depuis l'étape 12, la durée ne s'écrit plus `TUNING.TOTAL_DAY_TIME` mais `GLOBAL.WARLY_CONFIG.GetEffectDuration(eater)` (voir « Session 14 — bonus de Warly »). Le reste du pattern est inchangé.

```lua
AddPrefabPostInit("nom_du_plat", function(inst)
    if inst.components.edible then
        local orig = inst.components.edible.oneaten   -- ← "oneaten", pas "oneatenfn"
        inst.components.edible.oneaten = function(item, eater)
            if orig then orig(item, eater) end         -- appliquer le buff vanilla (AddDebuff)
            -- Puis corriger la durée
            local buff = eater.components.debuffable
                and eater.components.debuffable:GetDebuff("nom_du_buff")
            if buff ~= nil and buff.components.timer ~= nil then
                buff.components.timer:SetTimeLeft("buffover", TUNING.TOTAL_DAY_TIME)
            end
        end
    end
end)
```

**Pourquoi `GetDebuff` après `AddDebuff`** : `EntityScript:AddDebuff` retourne `true`/`false`, pas l'entité buff. Il faut passer par `eater.components.debuffable:GetDebuff(name)` pour récupérer l'entité.

**Pourquoi ça marche aussi à l'extension** : quand le joueur mange le même plat une 2e fois, `Debuffable:AddDebuff` appelle `OnExtended` qui remet le timer à la durée vanilla, puis notre `SetTimeLeft` l'écrase juste après. L'ordre est garanti.

### `edible.temperaturedelta` et `edible.temperatureduration` — champs corrects

Pour le gazpacho (asparagazpacho), les champs du prefab sont :

```lua
-- Définis par MakePreparedFood depuis preparedfoods_warly.lua
inst.components.edible.temperaturedelta   = data.temperature       -- ex : TUNING.COLD_FOOD_BONUS_TEMP
inst.components.edible.temperatureduration = data.temperatureduration  -- ex : TUNING.BUFF_FOOD_TEMP_DURATION
```

Pour modifier via `AddPrefabPostInit` :
```lua
AddPrefabPostInit("gazpacho", function(inst)
    if inst.components.edible then
        inst.components.edible.temperaturedelta   = TUNING.COLD_FOOD_BONUS_TEMP
        inst.components.edible.temperatureduration = TUNING.TOTAL_DAY_TIME
    end
end)
```

### Enregistrement de recettes sur le crock pot — bypass du tracking mod

`AddCookerRecipe(cooker, recipe)` enregistre le plat dans `mod.cookerrecipes`. Ensuite, `IsModCookingProduct` retourne `true`, et `SetProductSymbol` (dans `portablecookpot.lua`) cherche un build animé nommé d'après le plat plutôt que `"cook_pot_food"` → icone manquante pour les plats vanilla.

**Pattern correct** pour modifier ou ajouter une recette vanilla sans casser l'icone :
```lua
local cooking = _require("cooking")
cooking.recipes["cookpot"] = cooking.recipes["cookpot"] or {}
cooking.recipes["cookpot"]["moqueca"] = recipe       -- nouveau
cooking.recipes["portablecookpot"]["moqueca"] = recipe  -- remplacement vanilla
```

`_require("cooking")` retourne le module en cache. L'assignation directe bypass le tracking mod → `IsModCookingProduct` retourne `false` → build `"cook_pot_food"` → icone correcte.

### Stats des prefabs de nourriture — `AddPrefabPostInit` obligatoire

Les stats (`health`, `hunger`, `sanity`) des plats crock pot sont définies dans une **closure** générée par `MakePreparedFood(data)` dans `prefabs/preparedfoods.lua` :

```lua
-- preparedfoods.lua
for k, v in pairs(require("preparedfoods_warly")) do
    table.insert(prefs, MakePreparedFood(v))  -- closure capture v.hunger, v.health...
end
```

`require("preparedfoods_warly")` lit le fichier **vanilla** directement. Modifier la table recipe via `cooking.recipes` ne change pas les stats du prefab.

**Pattern correct** pour modifier les stats d'un plat vanilla :
```lua
AddPrefabPostInit("moqueca", function(inst)
    if inst.components.edible then
        inst.components.edible.hungervalue = 90
        -- inst.components.edible.healthvalue = X
        -- inst.components.edible.sanityvalue = X
    end
end)
```

---

## Leçons apprises — système wormlight (glowberrymousse)

### Architecture duale : spell entity vs FX entity

La glowberry mousse crée **deux entités distinctes** à la consommation :

| Entité | Prefab | Réseau | Côté | Rôle |
|--------|--------|--------|------|------|
| Sort | `wormlight_light_greater` | Non | Serveur | Durée, logique `Spell:OnUpdate`, Charlie prevention |
| Visuel | `wormlight_light_fx_greater` | Oui | Serveur+Client | Composant `Light`, rayon affiché |

La FX entity est créée **à l'intérieur** de `light_commonfn` : `inst.fx = SpawnPrefab(fxprefab)`. L'entité FX réseau est répliquée sur le client. Quand le sort se termine, `light_onremove` supprime `inst.fx` → la lumière disparaît côté client.

### Durées vanilla réelles (vérifiées dans tuning.lua et wormlight.lua)

```
seg_time = 30
TOTAL_DAY_TIME = seg_time * 16 = 480s  (= 1 jour complet)
WORMLIGHT_DURATION = seg_time * 8 = 240s
GREATER_DURATION_MULT = 4              (dans wormlight.lua)
→ spell.duration vanilla glowberrymousse = 240 * 4 = 960s = 2 jours en jeu
```

`_lightmaxframe` (budget de frames pour la décroissance visuelle du rayon côté FX entity) est calculé depuis cette même constante à la création de l'entité FX, **indépendamment** du `spell.duration`. Modifier `spell.duration` après coup ne change pas `_lightmaxframe`.

→ Pour aligner la décroissance visuelle sur 1 jour, écraser aussi `_lightmaxframe` dans `AddPrefabPostInit("wormlight_light_fx_greater", ...)` :
```lua
inst._lightmaxframe = math.floor(TUNING.TOTAL_DAY_TIME / GLOBAL.FRAMES + .5)
```

### `MakePreparedFood` — guard ismastersim, impact sur `AddPrefabPostInit`

`preparedfoods.lua` contient `if not TheWorld.ismastersim then return inst end` avant `inst:AddComponent("edible")`. Tous les composants sont donc **serveur uniquement**.

`AddPrefabPostInit` sur un plat cuit fire **des deux côtés** (serveur ET client). Côté client : `inst.components.edible = nil`. Guard obligatoire :

```lua
AddPrefabPostInit("glowberrymousse", function(inst)
    if not inst.components.edible then return end  -- client side → bail
    ...
end)
```

### Ordre des events dans `eater.lua` — piège critique

```lua
-- eater.lua Eater:Eat()  (lignes 302 et 307)
self.inst:PushEvent("oneat", { food = food })    -- ligne 302 ← AVANT
food.components.edible:OnEaten(self.inst)         -- ligne 307 ← APRÈS
```

`"oneat"` fire **avant** `edible:OnEaten()`, donc avant que `oneaten` (qui spawne le wormlight et peuple `eater.wormlight`) s'exécute. Dans un listener `"oneat"`, `eater.wormlight` est encore `nil`.

→ Si on a besoin d'accéder à `eater.wormlight` depuis un listener `"oneat"` : déférer avec `DoTaskInTime(0, fn)`.  
→ Alternatif plus propre : wraper `edible.oneaten` directement (l'`orig` s'exécute en premier synchrone, puis notre code peut accéder à `eater.wormlight`).

### `AddPrefabPostInit` ne fire pas pour certaines entités non-réseau

`AddPrefabPostInit("wormlight_light_greater", fn)` ne se déclenche jamais (confirmé par prints : zéro output côté serveur), même lors d'un spawn serveur provoqué par la consommation. Les entités de type sort non-réseau créées en interne via `SpawnPrefab` à l'intérieur d'un autre prefab fn semblent emprunter un chemin de spawn différent. `wormlight_light_fx_greater` (réseau) n'a pas ce problème.

→ Ne pas dépendre d'`AddPrefabPostInit` pour ce type d'entité non-réseau créée en interne.

### Pattern : forcer la fin d'un sort wormlight après une durée custom

**⚠️ Conclusion corrigée en session 11 — voir plus bas.** Ce qui suit décrit l'approche envisagée en session 10 quand on pensait `spell.duration` non fiable. En réalité `spell.duration` fonctionne très bien ; le vrai problème était que les tests utilisaient `c_skip`, qui ne fait pas avancer ce composant (cf. section "c_skip et LongUpdate" en fin de fichier). Cette section est gardée pour l'historique du diagnostic, mais **ne pas utiliser ce pattern** — la solution simple (modifier `spell.duration` directement dans le wrapper `oneaten`) suffit.

Modifier `spell.duration` directement (qui dépend de `Spell:OnUpdate` tickant correctement) semblait non fiable pour ces entités. Pattern envisagé (non retenu au final) : `DoTaskInTime` sur l'entité **eater** appelant `spell:OnFinish()` directement — pattern vanilla lui-même (utilisé dans `light_ontarget` pour le cas mort du joueur) :

```lua
AddPrefabPostInit("glowberrymousse", function(inst)
    if not inst.components.edible then return end

    local orig_oneaten = inst.components.edible.oneaten
    inst.components.edible.oneaten = function(item, eater)
        if orig_oneaten then orig_oneaten(item, eater) end
        -- cancel previous timer on re-eat
        if eater._glowmousse_timer ~= nil then
            eater._glowmousse_timer:Cancel()
            eater._glowmousse_timer = nil
        end
        -- force spell to expire after 1 full day, for ANY eater
        eater._glowmousse_timer = eater:DoTaskInTime(TUNING.TOTAL_DAY_TIME, function()
            eater._glowmousse_timer = nil
            if eater.wormlight ~= nil
                and eater.wormlight.prefab == "wormlight_light_greater"
                and eater.wormlight.components.spell ~= nil then
                eater.wormlight.components.spell:OnFinish()
            end
        end)
    end
end)
```

**Pourquoi `prefab == "wormlight_light_greater"` dans le callback** : entre le repas et le timer, le joueur pourrait avoir mangé un wormlight ordinaire → `eater.wormlight` pointe vers une autre entité. Le check protège les lumières vanilla.

**Principe architectural** : les effets d'un aliment appartiennent à l'**item** (`AddPrefabPostInit` sur le food prefab), pas au personnage (`AddPrefabPostInit("warly", ...)`). Un non-Warly qui mange la mousse en multi doit aussi bénéficier du comportement modifié.

---

## Session 11 — résolution de la durée wormlight + revue de code générale

### `c_skip` et `LongUpdate` — pourquoi la durée semblait infinie en session 10

`c_skip(num)` appelle `LongUpdate(TUNING.TOTAL_DAY_TIME * num)` (`consolecommands.lua`). Or `LongUpdate` (`update.lua`) n'avance **que** les composants enregistrés via `RegisterStaticComponentLongUpdate(classname, fn)` (hunger, growable, weather, etc.) — vérifié par grep : **`spell.lua` ne s'enregistre jamais dans cette liste**. `Spell:OnUpdate(dt)` est un `OnUpdate` classique (tick image par image), pas un `LongUpdate`.

**Conséquence** : `c_skip` ne fait PAS avancer `spell.lifetime`. Un sort actif reste figé pendant tout le skip, comme mis en pause. C'est très probablement ce qui a produit le diagnostic "durée infinie" en session 10 : tester avec `c_skip(1)` après avoir mangé la mousse ne fait rien avancer côté sort, donnant l'impression que modifier `spell.duration` n'a aucun effet.

**Leçon générale** : avant de tester une mécanique via `c_skip`, vérifier si le composant concerné s'enregistre en `LongUpdate` (`grep -rln "LongUpdate" Ressources/dst_scripts/components/`). Si non, `c_skip` ne le fera pas avancer — il faut soit attendre en temps réel, soit réduire temporairement la valeur testée pour un test rapide.

### `spell.duration` fonctionne très bien — pattern final retenu

Modifier `spell.duration` sur un sort déjà actif marche correctement (validé en jeu : valeur à 10 → extinction à 10s après le repas). Le pattern `DoTaskInTime` + `OnFinish()` forcé (section précédente) n'est **pas nécessaire**. Pattern final, sur l'item (pas sur Warly) :

```lua
AddPrefabPostInit("glowberrymousse", function(inst)
    if not inst.components.edible then return end
    inst.components.edible.hungervalue = TUNING.CALORIES_MED

    local orig_oneaten = inst.components.edible.oneaten
    inst.components.edible.oneaten = function(item, eater)
        if orig_oneaten then orig_oneaten(item, eater) end
        if eater.wormlight ~= nil and eater.wormlight.components.spell ~= nil then
            eater.wormlight.components.spell.duration = TUNING.TOTAL_DAY_TIME
        end
    end
end)
```

`eater.wormlight` est garanti non-nil dès que `orig_oneaten(item, eater)` a retourné : `create_light`/`StartSpell()` (dans `wormlight.lua`/`preparedfoods_warly.lua`) s'exécute de façon synchrone à l'intérieur de `orig_oneaten` — pas besoin de `DoTaskInTime` pour laisser le temps au spawn.

### Décroissance visuelle du rayon — fenêtre fixe synchronisée, pas un pourcentage

Le radius decay custom (`WormLightGreaterCustomUpdate`) calculait à l'origine `_lightmaxframe` depuis `TUNING.TOTAL_DAY_TIME` **en dur**, avec un seuil à 90% de cette valeur. Problème : dès que la durée réelle diverge de 480s (typiquement le bonus ×1.5 Warly de la tâche 12, → 720s), le rayon touche 0% à 480s alors que le sort continue jusqu'à 720s → la lumière disparaît visuellement ~240s avant la fin réelle de l'effet.

**Solution retenue** : fenêtre de décroissance **fixe** (`WORMLIGHT_DECAY_SECONDS = 60`, en secondes réelles — indépendante de la durée totale), dont le point de départ (`decay_start`) est calculé côté serveur (`duration - 60`) et envoyé au client via une variable réseau dédiée sur l'entité FX :

```lua
-- Déclaré des DEUX côtés (avant tout `if ismastersim`), comme _lightframe/_lightdead vanilla :
inst._warly_decayframe = GLOBAL.net_ushortint(inst.GUID, "warly_light_decayframe", "warlylightdecaydirty")
```

Le serveur l'alimente dans le wrapper `oneaten` (juste après avoir fixé `spell.duration`) :
```lua
local decay_start_seconds = math.max(0, duration - WORMLIGHT_DECAY_SECONDS)
fx._warly_decayframe:set(math.floor(decay_start_seconds / GLOBAL.FRAMES + .5))
```

Le calcul de rayon compare alors `frame` (compteur d'écoulement réel, comme en vanilla) à `decay_start` reçu, plutôt qu'à un `_lightmaxframe` figé :
```lua
if frame < decay_start then
    inst.Light:SetRadius(TUNING.WORMLIGHT_RADIUS)
else
    local progress = math.min(1, (frame - decay_start) / decay_frames)  -- decay_frames = fenêtre fixe en frames
    inst.Light:SetRadius(TUNING.WORMLIGHT_RADIUS * (1 - progress))
end
```

**Pourquoi une fenêtre fixe plutôt qu'un pourcentage** : avec un pourcentage (ex: derniers 10% de la durée), le bonus ×1.5 de Warly (tâche 12) allongerait aussi la fenêtre de fondu (72s au lieu de 48s) — pas forcément voulu. Une fenêtre fixe donne un fondu de longueur constante quelle que soit la durée totale, seul le point de départ change.

**Piège dans la branche `_lightdead`** (mort du porteur) : elle doit pousser `frame` vers le point où la lumière est **totalement éteinte** (`decay_start + decay_frames`), pas vers `decay_start` (juste le début du fondu) — sinon la lumière ne s'éteint pas assez vite à la mort du joueur.

### Rechargement de la partie : la durée n'est pas sauvegardée (corrigé en session 18)

`Spell:OnSave` sauvegarde le temps écoulé (`lifetime`), mais pas `duration`. Après un rechargement ou un passage dans les grottes, la mousse de Warly repassait donc de 720 à 960 s (valeur vanilla), et `_warly_decayframe`, non sauvegardée, revenait à 0 : le fondu commençait trop tôt.

**Correctif**, dans `AddPrefabPostInit("wormlight_light_greater")` :

- `OnSave` / `OnLoad` : sauvegardent notre durée (`data.warly_duration`) et la rétablissent.
- `SetGlowDuration(light, duration)` : fixe ensemble la durée du sort et le début du fondu. Utilisée au repas et au chargement.
- `spell.resumefn` : reprend au temps réellement écoulé. La version vanilla le convertit selon sa propre durée.

Vérifier la durée après rechargement (REMOTE, attendu 720 avec le bonus par défaut) :

```lua
c_announce(tostring(ThePlayer.wormlight.components.spell.duration))
```

**Leçon** : toute valeur modifiée à l'exécution doit être testée après un rechargement **et** un passage dans les grottes.

### Le fondu doit tourner sur le serveur aussi (corrigé en session 19)

Notre fondu ne tournait que chez le client. Le serveur gardait la tâche vanilla `OnUpdateLight`, dont le rayon baisse dès le début, sur 960 s. Mesuré dans un monde sans grottes à 576 s : rayon de 1,2 au lieu de 3. Or c'est la lumière du serveur qui compte pour l'obscurité : un joueur proche pourrait se croire éclairé et être attaqué par Charlie (déduit du code, non observé).

**Correctif**, dans `AddPrefabPostInit("wormlight_light_fx_greater")` : `StartGlowUpdate` annule la tâche vanilla et lance la nôtre.

- **Serveur** : appelée après le `setprogress` vanilla, qui démarre ou reprend la lumière.
- **Client** : appelée sur `lightdirty`, comme avant.

Tester sans attendre, avec la durée par défaut (REMOTE, juste après avoir mangé la mousse, attendu 3) :

```lua
local fx = ThePlayer.wormlight.fx fx:setprogress(0.6) c_announce(tostring(fx.Light:GetRadius()))
```

### Nouveaux globals nécessitant `GLOBAL.` (complète la table de la Phase 4)

| Global | Accès |
|--------|-------|
| `TheWorld` | `GLOBAL.TheWorld` — **pas exposé directement dans le sandbox**, même si de nombreux tutos/anciens blocs du fichier l'utilisaient sans préfixe (bug latent jamais déclenché car les prefabs concernés n'avaient jamais été spawnés). Toujours garder aussi le nil-guard : `if not GLOBAL.TheWorld or GLOBAL.TheWorld.ismastersim then return end` — le callback tourne aussi côté client. |
| `WARLY_CONFIG` (ou tout global posé via `require(...)` dans un composant) | Le `require("warly_config")` fait depuis `warly_foodmemory.lua` ne peuple que le `_G` **serveur** (le composant n'existe jamais côté client). Pour que `modmain.lua` y accède des deux côtés, il faut un `GLOBAL.require("warly_config")` séparé en haut de `modmain.lua` (qui s'exécute sur les deux). Et même après ce require, toute référence doit passer par `GLOBAL.WARLY_CONFIG.xxx` — jamais `WARLY_CONFIG.xxx` nu depuis le sandbox mod. |

### Règle Lua utile pour écrire des `test()` de recette : `==` est sûr avec `nil`, `<`/`>` ne le sont pas

```lua
tags.fruit == 2        -- OK même si tags.fruit est nil → false, pas d'erreur
tags.fruit < 2          -- ERREUR si tags.fruit est nil ("attempt to compare nil with number")
tags.fruit and tags.fruit < 2   -- pattern correct, garde obligatoire avant toute comparaison d'ordre
```
Tous les `test()` du fichier suivent déjà ce pattern correctement pour les comparaisons d'ordre — c'est le bon réflexe à garder pour toute nouvelle recette (tâche 11).

### `boneshard` porte le tag `inedible=1` nativement

`cooking.lua` : `AddIngredientValues({"boneshard"}, {inedible=1})`. Donc `tags.inedible` vaut déjà 2 avec seulement 2 boneshards, sans aucun filler. Utile à savoir avant de soupçonner un bug dans un test qui combine `tags.inedible` avec un ingrédient qui porte lui-même ce tag (cas de `bonesoup`, où le test est en fait correct).

### `oneatenfn` dans une table `cooking.recipes[...]` custom : confirmé 100% mort

Re-vérifié via grep sur les sources vanilla : `oneatenfn` n'est lu que par `preparedfoods.lua:123` (`inst.components.edible:SetOnEatenFn(data.oneatenfn)`), sur la table `require("preparedfoods_warly")` d'origine — jamais sur une table passée à `cooking.recipes[...]`. Si un futur plat a besoin d'un effet à la consommation, il faut systématiquement passer par `AddPrefabPostInit(prefab, ...)` + wrapper `edible.oneaten`, jamais par un champ `oneatenfn` dans la table recette locale (source de confusion : ça a l'air de marcher à la lecture, mais ce n'est jamais exécuté).

---

## Session 12 — apparence des plats 100% custom (build animé) et collisions de mods

Contexte : premier plat du mod qui n'est **pas** une modification d'un plat vanilla existant (`spicyburger`, Étape 11). Un plat vraiment nouveau pose un problème que les plats vanilla modifiés n'avaient pas : il n'a pas d'icône de cuisson/d'apparence "tenue en main" fournie par DST.

### `overridesymbolname` — pourquoi l'icône de marmite peut manquer

`cookpot.lua` (`SetProductSymbol`) décide quel symbole afficher sur l'anim pendant la cuisson :
```lua
local symbol = recipe.overridesymbolname or product
local build = recipe.overridebuild or overridebuild or "cook_pot_food"
```
Un plat qui réutilise le build `cook_pot_food` de DST (comme `spicyburger`, temporairement calqué sur `monstertartare`) doit fournir explicitement `overridesymbolname = "monstertartare"` dans la table recette — sinon le moteur cherche un symbole nommé `"spicyburger"`, qui n'existe pas dans ce build, et n'affiche rien.

### Icône d'inventaire vs apparence "tenue en main" — deux mécanismes séparés

| Aspect | Mécanisme | Risque de collision |
|---|---|---|
| Icône d'inventaire (slot) | `Asset("ATLAS")` + `Asset("IMAGE")` + `RegisterInventoryItemAtlas` (voir session 14) — fichier dédié au mod | Aucun — chemin propre au mod |
| Apparence "tenue en main" / dans la marmite | `AnimState:SetBuild(...)` + `OverrideSymbol(...)` sur un **build animé partagé** (`.zip` contenant `anim.bin` + `atlas-0.tex` + `build.bin`) | Réel — build potentiellement partagé entre mods et/ou DST |

L'icône d'inventaire est donc toujours sûre à ajouter dès qu'un plat existe ; c'est l'apparence du build animé qui demande de la prudence.

### Collision de build animé — vérifiée concrètement

Un build Klei compilé encode son **nom interne** dans `build.bin`, indépendamment du nom du fichier `.zip` ou de son dossier. Confirmé par simple inspection texte (`strings -n 4 build.bin`, sans outil spécialisé) : le `cook_pot_food.zip` de Hamlet (DLC0003) contient le même nom de build interne `"cook_pot_food"` que celui de DST — impossible de le charger "à la place" sans collision de nom.

Modifier/étendre directement le `cook_pot_food.zip` de DST a aussi été écarté comme option : `mods.lua` (fonction `LoadMods`) préfixe `package.assetpath` avec le dossier de chaque mod activé, **dans l'ordre de chargement**. Si deux mods fournissent un fichier au même chemin relatif (`anim/cook_pot_food.zip`), c'est systématiquement le **dernier mod chargé** qui gagne pour tout le monde (y compris pour DST lui-même et pour les autres mods qui comptent sur l'original) — un vrai risque de compatibilité, pas seulement théorique.

### Décision retenue : build séparé, nom interne unique

Pour donner une vraie apparence à un plat 100% custom sans ces risques : construire un **build animé séparé avec un nom interne unique** (`"warly_dishes_food"`). Fait en session 14, sans `ktools` : voir la section suivante.

---

## Session 14 — visuels des nouveaux plats : marche à suivre

`ktools` et les Don't Starve Mod Tools ne sont pas nécessaires : deux petits scripts Python (dépendance : Pillow) suffisent.

### Les deux visuels d'un plat

| | Icône | Dessin du monde |
|---|---|---|
| Visible | Inventaire, HUD mémoire | Au sol, dans la marmite |
| Fichier | `images/inventoryimages/<plat>.tex` + `.xml` | `anim/warly_dishes_food.zip` (un seul zip pour tous les plats) |
| Script | `tools/png2ktex.py` | `tools/make_build.py` |

`tools/ktex.py` contient l'encodage `.tex` commun aux deux. Les scripts ne sont pas utilisés par le jeu.

**État** : les 5 plats aux images hors DST sont prêts (icône + dessin). Rien à régénérer, sauf pour changer ou ajouter une image. Les crepes et le parmentier utilisent les visuels vanilla (voir « Emprunter le visuel d'un plat vanilla »).

### Origine des dessins (`Ressources/zips/`, ignoré par git)

| Plat | Zip source | Symbole d'origine |
|---|---|---|
| `spicyburger` | `DLC3/cook_pot_food_2.zip` | `steamedhamsandwich` |
| `sweetsmoothie` | `DLC3/cook_pot_food_2.zip` | `icedtea` |
| `spikyrolls` | `DLC3/cook_pot_food_2.zip` | `nettlelosange` |
| `roastedvegetables` | `DLC3/cook_pot_food_2.zip` | `feijoada` |
| `saltedcodsoup` | `DLC3/cook_pot_food.zip` | `tropicalbouillabaisse` |

### Fabriquer le build

Un build est un zip contenant `atlas-0.tex` (les pixels) et `build.bin` (nom interne, symboles, découpage). Chaque plat est un symbole de 2 images : posé au sol, puis flottant sur l'eau. Le script copie les symboles choisis dans un nouveau build, en les renommant avec l'id du plat. Syntaxe : `zip:ancien_symbole:nouveau_symbole`.

Depuis la racine du projet :

```bash
D=Ressources/zips/DLC3
python3 tools/make_build.py anim/warly_dishes_food.zip warly_dishes_food \
  $D/cook_pot_food_2.zip:steamedhamsandwich:spicyburger \
  $D/cook_pot_food_2.zip:icedtea:sweetsmoothie \
  $D/cook_pot_food_2.zip:nettlelosange:spikyrolls \
  $D/cook_pot_food_2.zip:feijoada:roastedvegetables \
  $D/cook_pot_food.zip:tropicalbouillabaisse:saltedcodsoup
```

Le zip est recréé en entier : toujours lister **tous** les plats.

### Fabriquer une icône

```bash
python3 tools/png2ktex.py Ressources/images/icons_64/spicyburger.png images/inventoryimages spicyburger
```

Entrée : PNG 64×64 à fond transparent. Les 5 PNG de `icons_64/` ont été tirés des dessins du build par un script ponctuel, non conservé.

### Brancher les visuels dans le code

`modmain.lua` (la ligne `ANIM` une seule fois, les autres pour chaque plat) :

```lua
Assets = {
    Asset("ANIM", "anim/warly_dishes_food.zip"),
    Asset("ATLAS", "images/inventoryimages/spicyburger.xml"),
    Asset("IMAGE", "images/inventoryimages/spicyburger.tex"),
}
RegisterInventoryItemAtlas("images/inventoryimages/spicyburger.xml", "spicyburger.tex")
```

Table recette (marmite) : `overridebuild = "warly_dishes_food"`. Pas besoin de `overridesymbolname`, car le symbole porte l'id du plat.

Prefab (au sol) : la bank, donc l'animation, reste celle de DST.

```lua
inst.AnimState:SetBank("cook_pot_food")
inst.AnimState:SetBuild("warly_dishes_food")
inst.AnimState:OverrideSymbol("swap_food", "warly_dishes_food", "spicyburger")
```

### Emprunter le visuel d'un plat vanilla

Cas de `saltedcaramelcrepes` (`freshfruitcrepes`) et `scaryparmentier` (`potatosouffle`). Aucun asset à déclarer, mais le nom emprunté doit être donné à 3 endroits :

| Endroit | Champ |
|---|---|
| `warly_dishes.lua` (au sol, inventaire) | `vanilla_art = "freshfruitcrepes"` dans la table du plat, lu par `MakeDish` |
| `modmain.lua` (marmite) | `overridesymbolname = "freshfruitcrepes"` dans la recette, **sans** `overridebuild` |
| `warly_config.lua` (HUD mémoire) | `ICON_OVERRIDES` |

### Pièges rencontrés

- **`.tex` LaTeX vs Klei** : le premier `spicyburger.tex`, issu d'un convertisseur en ligne, était un document LaTeX. Un vrai `.tex` Klei commence par `KTEX` (`head -c 4 fichier.tex`).
- **`Asset("INV_IMAGE", ...)` ne charge rien pour un mod** : `ShouldIgnoreResolve` (`mainfunctions.lua`) ignore ce type, et l'icône est ensuite cherchée dans les atlas vanilla. Utiliser `RegisterInventoryItemAtlas`.
- **Mipmaps obligatoires** : sans les versions réduites de l'image dans le `.tex`, le rendu est pixelisé. Les scripts les génèrent. L'icône reste un peu pixelisée dans le HUD (affichée à 35 %, `ICON_SCALE`), jugé acceptable.
- **Format `.tex`** : DXT5, alpha prémultiplié, image stockée à l'envers (ligne du bas en premier).

### À vérifier avant publication

Les dessins viennent des DLC de Don't Starve et appartiennent à Klei : vérifier que leurs règles de modding autorisent leur redistribution sur le Workshop.

---

## Session 14 — nouveaux plats, bonus de Warly et régimes (étapes 11 à 13)

### Ajouter un plat : la liste complète

1. `warly_dishes.lua` : une table de données + `MakeDish(table)` dans le `return` final. Champs optionnels : `buff`, `temperature` / `temperatureduration` / `nochill`, `vanilla_art`.
2. `modmain.lua` : icône (`Assets` + `RegisterInventoryItemAtlas`), recette enregistrée dans `cookpot` **et** `portablecookpot` (`archive_cookpot` est rempli automatiquement, voir étape 15), textes via `AddDishStrings`.
3. `warly_config.lua` : ajouter le plat à `EXCLUSIVE_DISHES`. Le bonus de faim, l'option « plats pour tous » et la marmite des archives en dépendent.

Les stats réellement appliquées sont celles du **prefab**. Celles de la recette sont indicatives : garder les deux identiques.

### Durée des effets : `WARLY_CONFIG.GetEffectDuration(eater)`

Point unique (`warly_config.lua`) : `TOTAL_DAY_TIME` pour tous, multiplié par `BUFF_DURATION_BONUS` pour Warly. Cette valeur est remplacée au chargement par l'option `buff_duration` (1.0 / 1.5 / 2.0).

| Type d'effet | Plats | Comment la durée est posée |
|---|---|---|
| Buff (`AddDebuff`) | smoothie, soupe, rolls, légumes, `frogfishbowl`, `voltgoatjelly` | `timer:SetTimeLeft("buffover", duration)` : tous les buffs de nourriture vanilla utilisent ce nom de timer |
| Température | `spicyburger`, `gazpacho` | `item.components.edible.temperatureduration = duration` dans `oneaten` : `Edible:OnEaten` appelle `oneaten` **avant** de lire ce champ |
| Lumière | `glowberrymousse` | `eater.wormlight.components.spell.duration` |

### +15 faim et fraîcheur

Dans `custom_stats_mod_fn`, `hunger` inclut déjà la fraîcheur (`Edible:GetHunger` : ×0.667 jaune, ×0.5 rouge). Le rapport `hunger / edible.hungervalue` donne donc le facteur à appliquer au bonus. Le malus de mémoire vient ensuite. Un plat exclusif ne doit pas avoir une faim de 0 (division).

`foodaffinity` (plats préférés vanilla) n'est pas utilisé : il fonctionne par multiplicateurs (`AFFINITY_15_CALORIES_*`), qui ne donnent +15 que pour des valeurs de faim standard.

### Buffs : particularités

- **`buff_warly_speed`** (`warly_buffs.lua`) : buff maison, ×1.125, même structure que `foodbuffs.lua`.
- **`TUNING.BUFF_PLAYERABSORPTION_MODIFIER = 0.2`** (vanilla 1/3) : modifie aussi l'épice à l'ail vanilla.
- **Les −20 % des légumes rôtis réduisent toute perte de vie**, y compris celle due à la nourriture (tartare : −16 au lieu de −20), car tout passe par `Health:DoDelta`. Comportement normal, conservé.
- **`saltrock`** est déclaré comme ingrédient (`AddIngredientValues`, tag `salt`) : le sel devient acceptable en marmite pour tous les joueurs.

### Régimes : plats mangeables par Wigfrid et Wurt

`Eater:SetDiet(caneat, preferseating)` : `caneat` fait apparaître l'action « Manger », `preferseating` décide de l'acceptation.

| | `caneat` | `preferseating` |
|---|---|---|
| Wigfrid | OMNI | MEAT, GOODIES |
| Wurt | VEGETARIAN | VEGETARIAN (contient GOODIES) |

Ces tests lisent les **tags** `edible_X`, pas `foodtype`. L'option `universal_dishes` (OFF par défaut) ajoute donc le tag `edible_GOODIES` aux plats exclusifs, sans changer leur `foodtype` : Wurt garde son bonus ×1.33 sur les plats végé. Effet secondaire : les merms, leur roi et des poissons végétariens acceptent aussi les plats de viande.

### Limite connue : le Cookbook

Les recettes sont écrites directement dans `cooking.recipes`, sans passer par `AddCookerRecipe`. D'après le code (**non testé en jeu**), les nouveaux plats n'apparaissent pas dans le Cookbook et les plats modifiés y gardent leurs anciennes stats. À traiter avant publication.

---

## Chef Pouch (étape 14)

Le prefab vanilla `spicepack` s'appelle déjà « Chef Pouch » en jeu. Pas de nouveau prefab : le mod le modifie depuis `modmain.lua`. Testé en jeu avec Warly et un autre personnage.

| | Vanilla | Mod | Comment |
|---|---|---|---|
| Emplacements | 6 | 8 | `containers.params.spicepack = containers.params.backpack` |
| Vitesse de pourrissement | ×0.75 (tag `foodpreserver`) | ×0.5 | composant `preserver`, `SetPerishRateMultiplier(0.5)` |
| Coût | 4 `cutgrass`, 4 `twigs`, 2 `nitre` | 4 `cutgrass`, 4 `twigs`, 1 `manrabbit_tail` (bunny puff) | remplacement de `AllRecipes["spicepack"].ingredients` |
| Fabrication | Warly | Warly | `builder_tag = "masterchef"` vanilla, inchangé |
| Équipement | tout le monde | Warly | `equippable.restrictedtag = "masterchef"` |

### Points à retenir

- **Emplacements : serveur et client.** Le serveur stocke les objets, le client dessine le panneau. La ligne `containers.params` est donc hors de tout garde `ismastersim`. Le nombre de cases est déduit de `#slotpos`. Klei fait de même pour `icepack`.
- **Table partagée** : `params.spicepack` et `params.backpack` sont la même table. Modifier l'une modifie l'autre (et `icepack`).
- **Panneau 2x4** : `Asset("ANIM", "anim/ui_backpack_2x4.zip")` est déclaré dans `Assets`, car `spicepack` ne déclare que son panneau 2x3. Le fichier vient de DST, rien à copier.
- **`preserver` remplace `foodpreserver`** : `perishable.lua` ignore le tag quand le composant est présent. Le tag peut donc rester sur l'objet. `PERISH_FOOD_PRESERVER_MULT` n'est pas modifié, car il est global.
- **Sac posé au sol** : d'après le code, un autre joueur peut toujours le fouiller, comme en vanilla. Seuls la fabrication et l'équipement sont réservés à Warly.

### Vérifier la vitesse de pourrissement

Sac équipé, aliment périssable dans la première case, console en REMOTE :

```lua
local c = ThePlayer.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY).components.container; c_announce(c:GetNumSlots().." / "..c:GetItemInSlot(1).components.perishable:CalcModifier())
```

Attendu : `8 / 0.5` au sec et par température douce. Le second chiffre inclut aussi l'environnement :

| Condition | Facteur (`tuning.lua`) | Résultat dans le sac |
|---|---|---|
| Température ambiante < 0 °C | `PERISH_WINTER_MULT` = 0.75 | 0.375 |
| Température ambiante > `OVERHEAT_TEMP` | `PERISH_SUMMER_MULT` = 1.25 | 0.625 |
| Aliment mouillé | `PERISH_WET_MULT` = 1.3 | 0.65 |

**Piège** : obtenir 0.375 en hiver fait croire que l'ancien ×0.75 du sac se cumule avec le nouveau. C'est le facteur de froid, qui a la même valeur. Les aliments `frozen` (glace) sont un cas à part : ils ne pourrissent pas sous 0 °C.

---

## Portable Crock Pot (étape 15)

Pas de nouveau prefab : tout est modifié depuis `modmain.lua`. Testé en jeu avec Warly et un autre personnage.

| | Vanilla | Mod | Comment |
|---|---|---|---|
| Coût | 2 `goldnugget`, 6 `charcoal`, 6 `twigs` | 2 `marble`, 6 `charcoal`, 6 `twigs` | `AllRecipes[...].ingredients` |
| Durée de cuisson (marmite normale = 100 %) | 80 % | 70 % | `TUNING.PORTABLE_COOK_POT_TIME_MULTIPLIER = 0.7` |
| Ouvrir, cuisiner | Warly | tous | retrait du tag `mastercookware` |
| Démonter | Warly | Warly | `inst.candismantle` |
| Fabriquer, poser | Warly | Warly | `builder_tag` et `deployable.restrictedtag` vanilla, inchangés |

### Points à retenir

- **Deux recettes à modifier** : `portablecookpot_item` est la recette de fabrication, `portablecookpot` celle du remboursement par le bâton de déconstruction.
- **`mastercookware` protège trois actions** : ouvrir, cuisiner et démonter. Le retirer libère les trois, d'où `candismantle` pour rebloquer la dernière.
- **Client et serveur** : le post-init n'a pas de garde `ismastersim`. Le client lit le tag et `candismantle` pour lister les actions, le serveur les vérifie à l'exécution.
- **Marteau** : tout joueur peut replier la marmite en objet, comme en vanilla. Conservé volontairement : rien n'est détruit, et seul Warly peut la reposer.

### Qui peut cuisiner quoi, et où

En vanilla, les plats de Warly ne sont enregistrés que dans `portablecookpot`, et rien ne vérifie qui cuisine : leur seule protection est `mastercookware`. Dans le mod, c'est `warly_only` qui contrôle le cuisinier, recette par recette.

**Conséquence** : toute recette de `portablecookpot` sans `warly_only` est désormais ouverte à tous. Trois plats vanilla absents du mod ont donc été retirés (mis à `nil`) : `freshfruitcrepes`, `potatosouffle`, `dragonchilisalad`. Leurs prefabs existent toujours, ainsi que les visuels empruntés. Si une mise à jour de DST ajoute un plat à `preparedfoods_warly.lua`, il faudra le retirer ou le restreindre de la même façon.

### Marmite des archives (`archive_cookpot`)

Marmite fixe des archives (grottes), avec sa propre table de recettes. Une boucle sur `EXCLUSIVE_DISHES` y copie les recettes de `cookpot`. Elle doit rester **après** toutes les définitions de recettes, sinon elle copie des `nil`. Pour tester : `c_spawn("archive_cookpot")`.

---

## Objets de départ (étape 16)

Marmite portable, citrouille, œuf (`bird_egg`), tomate, oignon. Option `start_with_pouch` (OFF par défaut) : Chef Pouch équipé en plus. Testé en jeu.

### La liste : `TUNING.GAMEMODE_STARTING_ITEMS.DEFAULT.WARLY`

`warly.lua` copie cette liste au chargement de son fichier, qui a lieu **après** `modmain.lua` (`main.lua` appelle `LoadMods` avant de charger les prefabs). La modifier dans `modmain.lua` suffit donc, et l'écran de sélection du personnage affiche aussi les bons objets. Ne pas remettre `inst.starting_inventory = ...` dans le post-init : cela remplacerait la liste sans changer l'écran de sélection.

### Icônes de l'écran de sélection

L'écran cherche `<prefab>.tex`. La tomate et l'oignon n'ont pas d'icône à leur nom (en jeu, `veggies.lua` utilise `quagmire_tomato` et `quagmire_onion`). `TUNING.STARTING_ITEM_IMAGE_OVERRIDE` indique la bonne image.

### Le Chef Pouch : équipé, pas donné

Les objets de la liste passent par `Inventory:GiveItem`. Un sac ne va pas dans une case (`cangoincontainer = false`) : il finirait sur le curseur, ou au sol à la manette. Il est donc équipé via `inst._OnNewSpawn`, que `player_common.lua` appelle après la distribution des objets, pour un nouveau personnage seulement (`OnLoad` l'efface). Conséquence : le sac n'apparaît pas sur l'écran de sélection.

### Tester

Une sauvegarde existante ne reçoit rien. Faire `c_despawn()` puis rechoisir Warly. Chaque nouveau personnage reçoit tous les objets, comme en vanilla.

---

## Duplication de plats (étapes 17, 17bis et 18)

Quand Warly cuisine, la marmite peut donner de 1 à 5 exemplaires du plat. Les chances augmentent avec le nombre de fois où il a cuisiné ce plat. Testé en jeu avec Warly et un autre personnage.

| Élément | Où |
|---|---|
| Chances et seuil d'expérience | `DUPLICATION_CHANCES`, `DUPLICATION_MAX_COOKS` dans `warly_config.lua` |
| Expérience et tirage | composant `warly_cookingexperience` |
| Portions dans la marmite, récolte | `AddComponentPostInit("stewer")` dans `modmain.lua` |
| Chiffre et halo sur la marmite | boucle sur `POT_DISPLAY` dans `modmain.lua` |
| Image du halo | `anim/warly_pot_halo.zip`, fabriquée par `tools/make_halo.py` |
| Réglage | option `duplication_max_cooks` : 1, 10, 25 (défaut), 50, 100 ou OFF (`false`) |

### Déroulement

1. **Lancement de la cuisson** : tirage du nombre de portions, stocké dans `stewer.warly_portions` (sauvegardé avec la marmite), puis +1 cuisson pour ce plat.
2. **Fin de la cuisson** : le nombre d'objets s'affiche en haut à droite du plat, s'il dépasse 1. À partir de 2 portions, un halo doré apparaît derrière la marmite.
3. **Récolte** : le joueur qui récolte reçoit tout, même si ce n'est pas Warly.

### Le tirage

Progression = `min(cuissons / DUPLICATION_MAX_COOKS, 1)`. Chaque chance ci-dessous est multipliée par la progression ; le reste donne 1 plat.

| Portions | 5 | 4 | 3 | 2 | 1 |
|---|---|---|---|---|---|
| Chance à expérience maximale | 1 % | 4 % | 9 % | 16 % | 70 % |
| Tirage correspondant | < 0.01 | < 0.05 | < 0.14 | < 0.30 | ≥ 0.30 |

Moyenne à expérience maximale : 1.5 plat par cuisson. Le tirage précède l'ajout d'expérience : la première cuisson d'un plat donne donc toujours 1 exemplaire.

### Points à retenir

- **Expérience liée au personnage** : elle est sauvegardée avec lui, le suit dans les grottes, et disparaît s'il change de personnage. Une cuisson compte pour 1, quel que soit le nombre d'objets obtenus.
- **Autres personnages** : ils n'ont pas le composant, donc toujours 1 portion.
- **Récolte** : `Stewer:Harvest` lit `recipe.stacksize`. Cette table est partagée par toutes les marmites : le mod la modifie pendant l'appel vanilla, puis la restaure aussitôt.
- **Dragées (`jellybean`)** : la recette en donne déjà 3, multipliés par les portions. Le chiffre affiché compte les objets (jusqu'à 15).
- **`NO_DUPLICATION`** : `wetgoop` (plat raté) et `batnosehat` (non empilable, la récolte planterait). Y ajouter tout futur plat non empilable.
- **Marmite brûlée** : un seul plat tombe, comme en vanilla.
- **Plat pourri dans la marmite** : un seul pourri, quel que soit le nombre de portions. Accepté.
- **Durée avant pourrissement dans la marmite** : elle vient du `perishtime` de la **recette** ; une fois récolté, le plat utilise celui du prefab. Les deux doivent être identiques.
- **OFF** : comportement vanilla, toujours 1 portion, sans chiffre (même pour les dragées) ni halo. Une marmite lancée avant le passage à OFF ne donne plus qu'une portion. L'expérience continue d'être comptée et revient si l'option est réactivée.

### Le chiffre et le halo

- **Deux nombres différents** : le chiffre compte les objets, le halo suit les portions. Trois dragées sont un tirage normal : chiffre 3, pas de halo.
- **Réseau** : `net_smallbyte` pour les objets (63 au maximum), `net_tinybyte` pour les portions (7 au maximum), déclarés côté serveur **et** client. Chaque client dessine son propre chiffre et son propre halo, sur des entités locales attachées à la marmite.
- **Mise à jour** : `RunAfter` ajoute une action après les fonctions existantes du stewer (fin de cuisson, chargement, pourrissement, récolte, arrêt).
- **Position du chiffre** : `up` est une hauteur dans le monde, `right` un décalage à l'écran. Valeurs réglées en jeu : 2.3 / 32 pour `cookpot` et `archive_cookpot`, 1.8 / 26 pour `portablecookpot`.
- **Couleur du chiffre** : gris chaud (0.78, 0.72, 0.58), car le blanc pur était agressif la nuit.
- **Halo derrière la marmite** : `SetFinalOffset(-1)`.
- **Lumière** : le halo est une image du monde, il s'assombrit la nuit (`SetLightOverride` permettrait de l'éviter). Le chiffre est un `Label` : il garde sa couleur dans le noir. L'assombrir demanderait de mesurer la lumière en continu, idée abandonnée car trop complexe pour l'intérêt.

### Régler le halo

| Réglage | Où |
|---|---|
| Intensité par nombre de portions | `HALO_INTENSITY` dans `modmain.lua` (0.75 / 0.8 / 0.85 / 0.9 pour 2 / 3 / 4 / 5) |
| Taille par marmite | `POTS` dans `tools/make_halo.py` (normale 1.10, archives 1.00, portable 0.90) |
| Taille par nombre de portions, couleurs, rayons, vitesse | haut de `tools/make_halo.py` |

Après une modification du script, le relancer depuis la racine du projet : `python3 tools/make_halo.py`. Il crée une animation en boucle par marmite et par nombre de portions, de `cookpot_2` à `portablecookpot_5`.

### Tester

Console en REMOTE. Fixer l'expérience, puis simuler 10 000 tirages :

```lua
ThePlayer.components.warly_cookingexperience.cooks.meatballs = 25
```
```lua
local e = ThePlayer.components.warly_cookingexperience; local n = {0,0,0,0,0}; for i = 1, 10000 do local p = e:RollPortions("meatballs"); n[p] = n[p] + 1 end; c_announce(table.concat(n, " / "))
```

| Progression | Attendu (1 / 2 / 3 / 4 / 5 plats) |
|---|---|
| 0 % ou OFF | 10000 / 0 / 0 / 0 / 0 |
| 50 % (12,5 cuissons par défaut) | ~8500 / 800 / 450 / 200 / 50 |
| 100 % | ~7000 / 1600 / 900 / 400 / 100 |

Ne pas utiliser `c_findnext("cookpot")` : elle passe à une autre marmite du monde à chaque appel, pas à la plus proche. `FindClosestEntity` cherche autour du joueur (ici 10 unités), avec un filtre.

Terminer aussitôt la cuisson en cours la plus proche :

```lua
local p = FindClosestEntity(ThePlayer, 10, true, {"stewer"}, nil, nil, function(e) return e.components.stewer:IsCooking() end); local s = p.components.stewer; s:LongUpdate(s:GetTimeToCook())
```

Afficher un niveau de halo sur une marmite dont le plat est prêt (ne change que l'affichage, pas la récolte) :

```lua
local p = FindClosestEntity(ThePlayer, 10, true, {"stewer"}, nil, nil, function(e) return e.components.stewer:IsDone() end); p._warly_count:set(5); p._warly_portions:set(5)
```

Neige immédiate, puis nuit :

```lua
TheWorld:PushEvent("ms_setseason", "winter"); TheWorld:PushEvent("ms_setsnowlevel", 1)
```
```lua
TheWorld:PushEvent("ms_setphase", "night")
```
