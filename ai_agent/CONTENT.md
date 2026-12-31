# Warly Mod — Spécifications complètes (version à jour)

## Stats de base

| Stat    | Valeur |
|---------|--------|
| Santé   | 150    |
| Faim    | 200 (baissée depuis 250)   | 
| Sanité  | 150    |

---

## Contraintes (Flaws)

### 1. Régime alimentaire
Warly ne peut manger que des plats de crock pot (vanilla + ses plats exclusifs). Comportement identique au Warly DST vanilla, non modifié.

### 2. Mémoire alimentaire — REWORK COMPLET
Remplacement du système vanilla (fenêtre temporelle) par une queue FIFO des N derniers repas.

**Taille de la queue selon la progression (âge du joueur sur le serveur) :**

| Jours     | Saisons si joueur arrive jour 1 | N |
|-----------|------------------|---|
| 1 – 35    | Automne + Hiver  | 2 |
| 36 – 70   | Printemps + Été  | 3 |
| 71+       | Année 2+         | 4 |

**Malus :**
- Multiplicateurs fixes et configurables indépendamment dans les options du mod
- 4 occurrences = 0% → **Warly refuse de manger le plat** (refus dur, sans seuil d'urgence, même en cas de famine — intentionnel)
- Le malus s'applique à : faim, santé, sanité

**Multiplicateurs effectifs (valeurs par défaut, configurables) :**

| Occurrences dans la queue | Multiplicateur |
|---------------------------|----------------|
| 0                         | 100%           |
| 1                         | 75%            |
| 2                         | 50%            |
| 3                         | 25%            |
| 4                         | 0% (refus)     |

**Affichage :** rappel visuel sous la jauge de faim — option ON/OFF dans les paramètres du mod.

---

## Pouvoirs (Powers)

### 1. Objets spéciaux

**Portable Crock Pot**
- Coût de craft : 2 marbles (au lieu de 2 or) / 6 coals / 6 twigs
- Vitesse de cuisson : 70% de la durée vanilla (plus rapide)
- Utilisable par tous pour cuisiner les recettes normales
- Les recettes exclusives Warly sont cuisinables sur n'importe quel crock pot (pas uniquement le portable)
- Construction / assemblage / démontage : uniquement par Warly

**Chef Pouch**
- Coût de craft : 1 bunny puff / 4 grass / 4 twigs
- 8 slots, multiplicateur de spoilage 0.5
- Construction et Équipable uniquement par Warly (check tag standard DST)

### 2. Objet de départ

- Portable Crock Pot uniquement et citrouille, oeuf, tomate, oignon (1 exemplaire de chaque)
- Chef pouch (en option)

### 3. Plats exclusifs (15 plats)

Cuisinables par Warly uniquement, sur n'importe quel crock pot.

**Légende colonnes :**
- **Code** : id du prefab en jeu, à utiliser en console (ex. `c_give("gazpacho")`). Les plats vanilla modifiés gardent leur id vanilla
- **Type** : restriction diététique des personnages (Meat = Wurt ne peut pas manger, Veggie = Wigfrid ne peut pas manger, All = tout le monde peut manger)
- **Exclusions** : Non-edible = twigs/rot interdits comme filler dans la recette ; / = pas de restriction filler

---

#### A — Feeding dishes

| Plat                  | Code                  | Ingrédients                                    | Exclusions  | Type  | HP  | Faim | Sanité |
|-----------------------|-----------------------|------------------------------------------------|-------------|-------|-----|------|--------|
| Moqueca               | `moqueca`             | 1 fish value + 1 onion + 1 tomato              | Non-edible  | Meat  | +60 | +90  | +33    |
| Salted caramel crepes | `saltedcaramelcrepes` | 1 dairy + 1 honey + 0.5 fruit value + 1 salt   | Non-edible  | Veggie| +50 | +50  | +50    |
| Bone bouillon         | `bonesoup`            | 2 bone shards + 1 onion                        | Non-edible  | Meat  | +32 | +150 | +5     |
| Scary parmentier      | `scaryparmentier`     | 1 pumpkin + 1 batilisk wing + 1 egg            | Non-edible  | Meat| +5  | +90  | +5     |
| Monster tartare       | `monstertartare`      | 2 toxic ingredients, including 1 monster meat  | Non-edible  | Meat  | -20 | +75  | -20    |

---

#### B — Status dishes (stats)

| Plat        | Code                  | Ingrédients                        | Exclusions | Type | HP | Faim | Sanité | Effet                     | Durée |
|-------------|-----------------------|------------------------------------|------------|------|----|------|--------|---------------------------|-------|
| Grim galette| `nightmarepie`        | 2 nightmare fuels + 1 vegetable value | /       | Veggie | +5 | +25  | +5     | Swap HP ↔ Sanité (instantané) | /  |

---

#### C — Status dishes (éléments)

| Plat               | Code                  | Ingrédients                       | Exclusions | Type  | HP  | Faim  | Sanité | Effet               | Durée  |
|--------------------|-----------------------|-----------------------------------|------------|-------|-----|-------|--------|---------------------|--------|
| Spicy burger       | `spicyburger`         | 2 peppers + 1 meat value          | Non-edible | Meat  | +3  | +37.5 | +10    | +40°C               | 1 jour |
| Asparagazpacho     | `gazpacho`            | 2 asparagus + 2 ices              | Non-edible | Veggie| +3  | +25   | +10    | -40°C               | 1 jour |
| Fish cordon bleu   | `frogfishbowl`        | 2 frog legs + 1 fish value        | Non-edible | Meat  | +20 | +37.5 | -10    | Wetness immunity    | 1 jour |
| Glowberry mousse   | `glowberrymousse`     | 1 wormlight (ou 2 wormlight_lesser) + 2 fruit value | Non-edible, meat | Veggie| +3  | +25   | +10    | Émission de lumière (rayon torch / miner hat) | 1 jour |

NB: Fish cordon bleu priority increased to 35 to prevail over Surf'n'turf

---

#### D — Bonus dishes (utility)

| Plat           | Code                  | Ingrédients                      | Exclusions | Type  | HP  | Faim  | Sanité | Effet                        | Durée  |
|----------------|-----------------------|----------------------------------|------------|-------|-----|-------|--------|------------------------------|--------|
| Sweet smoothie | `sweetsmoothie`       | 2 honeys + 2 ices                | / | Veggie| +5  | +15   | +10    | x2 damage sur ressources (arbres / rochers / structures) | 1 jour |
| Salted cod soup| `saltedcodsoup`       | 2 salt crystals + 1 fish value   | Non-edible | Meat  | +15 | +37.5 | +5     | +12,5% movement speed          | 1 jour |

---

#### E — Bonus dishes (combat)

| Plat                  | Code                  | Ingrédients                         | Exclusions | Type  | HP  | Faim  | Sanité | Effet                             | Durée  |
|-----------------------|-----------------------|-------------------------------------|------------|-------|-----|-------|--------|-----------------------------------|--------|
| Spiky fruit rolls           | `spikyrolls`          | 2 pomegranate + 1 cactus            | Non-edible, meat | Veggie| -3  | +25   | +10    | +20% damage given                 | 1 jour |
| Roasted vegetables    | `roastedvegetables`   | 2 garlics + 1 vegetable value       | Non-edible, meat | Veggie| +15 | +25   | +5     | -20% damage taken                 | 1 jour |
| Volt goat chaud-froid | `voltgoatjelly`       | 1 volt goat horn + 1 honey + 1 ice  | /          | All   | +3  | +37.5 | +5     | electric damage | 1 jour |

---

### 4. Autres pouvoirs

#### A — Effets spéciaux des plats exclusifs pour Warly

- **Durée des effets x1.5** pour Warly uniquement (s'applique aux Status éléments et Bonus dishes)
- **Plat préféré** : chaque plat exclusif donne +15 faim bonus à la consommation
- Ces deux bonus sont **cumulatifs avec le système de mémoire** (ils s'appliquent avant le malus)

#### B — Duplication des produits du crockpot

- **Chances de duplication** d'un plat cuisiné au crockpot, après l'avoir cuisiné N fois (N vaut 25 par défaut): 70% 1 plat (normal), 16% 2 plats, 9% 3 plats, 4% 4 plats, 1% 5 plats (soit une espérance mathématique de 1,5 plats)
- La croissance des chances de duplication est linéaire au fil de l'accumulation de l'expérience sur ce plat (ex: après 12,5 meatballs, on a 8% d'avoir 2 plats, 4,5% d'avoir 3 plats etc.)

A REECRIRE EN TABLEAU 

---

## Suppressions par rapport au Warly vanilla

| Supprimé |
|----------|
| +20% hunger drain |
| Système de mémoire basé sur le temps (2 jours) |
| Fast fire-cooking |
| Objets de départ : 2 potatoes + 1 garlic |
| Portable grinding mill |
| Portable seasoning station |
| Assaisonnements : garlic powder, honey crystals, chili flakes, seasoning salt |


---

## Options du mod

### Taille de la mémoire alimentaire (4 valeurs configurables)
Si default, on continue comme le mod habituel (2 au départ, puis 3 jour 36, puis 4 jour 71). Sinon, valeur fixe tout au long du jeu.
Valeurs par défaut : default, 2, 3, 4

### Multiplicateurs de mémoire (4 valeurs configurables)
Chaque multiplicateur (1re, 2e, 3e, 4e occurrence) est réglable indépendamment.
Valeurs par défaut : 0.75 / 0.50 / 0.25 / 0.00.
Options: 0.00, 0.05, 0.10, 0.15, ......, 0.95, 1.00 pour chacune des 4 valeurs 

### Position verticale du HUD mémoire (`hud_y_offset`) : CLIENT x2
ON/OFF
Et décalage vertical et/ou horizontal de la colonne de slots. 
Utile quand d'autres mods (Combined Status avec beaucoup d'options) ajoutent des éléments qui entrent en conflit avec la position par défaut.
Options : -50 / -40 / ... / 0 (défaut) / ... / +40 / +50.

### Durée des effets pour Warly (toggle ON/OFF)
Modifie le bonus de durée x1.5 sur les buffs des plats exclusifs pour Warly.
Valeur par défaut : 1.5.
Options: 1.0, 1.5, 2.0

### Plats mangeables par tous (toggle ON/OFF)
Permet à Wigfrid de manger les plats Veggie et à Wurt de manger les plats Meat/Fish.
Les restrictions "Non-edible" (ingrédients) ne sont pas affectées par ce toggle.

### Chef Pouch au départ (toggle ON/OFF)
Par defaut OFF 

### Nombre de plats nécessaires pour maximiser les chances de duplication de plat
Valeur par défaut : 50
Options: 10, 20, default, 100, OFF

---

## Divergences vanilla → mod

| Stat / Mécanisme | Vanilla          | Mod                     |
|------------------|------------------|-------------------------|
| Hunger           | 250              | 200                     |
| Hunger rate      | +20%             | Supprimé                |
| Sanity           | 200              | 150                     |
| Mémoire          | Timer 2 jours    | FIFO N repas            |
| Refus manger     | Non (min 30%)    | Oui, à 4 occurrences    |
| Multiplicateurs  | {.9,.8,.65,.5,.3}| {1, .75, .50, .25, 0}   |

A MODIFIER : PLUTOT RESUME DES MODIFS (FIFO, PLATS MODIFIES, DUPLICATION, BONUS WARLY PERSO)