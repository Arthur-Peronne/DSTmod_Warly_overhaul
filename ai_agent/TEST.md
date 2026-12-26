# Tests de régression — Warly Overhaul

Checklist à cocher au fur et à mesure. Pour chaque test : `[ ]` → `[x]` si OK, ou noter le problème juste en dessous de la ligne (`→ BUG: ...`).

Setup recommandé : nouvelle partie (ou save existante), Warly, `c_announce()` en console REMOTE pour les vérifs serveur, `GLOBAL` requis comme d'habitude en console.

---

## 1. Stats de base Warly (Phase 1)

- [x] Faim max = 200 (vérifier à la sélection du personnage)
- [x] Taux de décroissance de la faim = normal (Wilson), pas le +20% vanilla de Warly
- [x] Sanité max = 150
- [x] Inventaire de départ vide (pas de potato/garlic)
- [x] Pas de fast fire-cooking (tag `expertchef` absent — cuire un feu normalement, comparer le temps à un autre personnage)
-> REMARQUE : le test me semble peu convaincant
- [x] Pas de craft de seasoning station / grinding mill / spice pack disponible dans le crafting menu
- [x] `portablespicer_item` / `portableblender_item` : même si obtenus via `c_give`, ne peuvent pas être déployés (deployable bloqué)
- [x] `portableblender` (posé) : prototyper bloqué (pas de craft dessus)

---

## 2. Mémoire alimentaire FIFO (Phase 2)

### Mécanique de base
- [x] Manger un plat une 1ère fois → stats normales (mult = 1)
- [x] Manger le **même** plat une 2e fois d'affilée → stats réduites (mult = multiplicateur occurrence 1, défaut 0.75)
- [x] 3e fois → mult occurrence 2 (défaut 0.50)
- [x] 4e fois → mult occurrence 3 (défaut 0.25)
- [x] 5e fois → mult occurrence 4 (défaut 0.00) → **refus de manger** (voir section refus ci-dessous)
- [x] Manger un plat **différent** entre deux occurrences du même plat → le compteur d'occurrence du plat répété n'est pas affecté par le plat different (FIFO correcte)
- [x] Vérifier que la réduction s'applique bien aux 3 stats (HP, faim, sanité) proportionnellement

### Taille de la file (N) dynamique
- [x] Début de partie (< jour 35) → N = 2
- [x] Avancer à jour ≥ 35 (`TheWorld.state.cycles = 35` en console) → N passe à 3 (vérifier via le HUD, section 3)
- [x] Avancer à jour ≥ 70 → N passe à 4
- [x] Avec l'option "Food Memory Size" fixée (2/3/4 au lieu de "Default") → N reste fixe peu importe le jour

### Refus de manger (mult = 0)
- [x] À la 5e occurrence du même plat : Warly refuse de manger (animation de refus, pas l'animation de manger normale)
- [x] Pas de son de consommation ni d'ACTIONFAIL ("I can't do that") au refus
- [x] Speech "Enough already!" (SAME_OLD_5) prononcé au refus
- [x] Le repas refusé n'est **pas** consommé (reste dans l'inventaire/le slot après le refus)
- [x] Un **potion/objet avec tag `potion`** n'est jamais bloqué par ce mécanisme (si applicable en jeu)

### Speeches liés aux occurrences
-> REMARQUE: peux-tu me rappeler les textes correspondant aux SAME_OLD 1, 2 et 4 ?
- [x] 2e repas identique → speech SAME_OLD_1
- [x] 3e repas identique → speech SAME_OLD_2
- [x] 4e repas identique → speech SAME_OLD_4 (SAME_OLD_3 volontairement sauté)
- [x] 5e repas identique (refus) → speech SAME_OLD_5
- [x] 1er repas (jamais mangé) → pas de speech SAME_OLD (speech normal TASTY ou autre)

### Sauvegarde / chargement
- [x] Manger plusieurs plats différents, sauvegarder et recharger la partie → la file FIFO est conservée (mêmes plats dans le même ordre)
- [x] Après rechargement, le multiplicateur est correctement recalculé pour le prochain repas identique

---

## 3. HUD mémoire alimentaire (Phase 3)

- [x] Widget visible sous le badge de sanité (alignement colonne cœur), par défaut activé
- [x] N slots affichés correspondant à la taille de mémoire actuelle (2, 3 ou 4)
- [x] Icône correcte affichée dans chaque slot pour chaque plat mangé (ordre : plus récent en haut ou bas — vérifier cohérence avec la queue)
- [x] Slot vide (fond neutre, pas de rouge/jauge "vide") quand aucun plat à cet emplacement
- [x] Mise à jour immédiate du widget après chaque repas (pas de plantage serveur au moment de manger)
- [x] Changement de N (passage jour 35 ou 70, ou via `TheWorld.state.cycles =`) → le widget se redimensionne correctement (ajout/suppression de slots)
- [x] Ressusciter → le widget réapparaît
- [x] Compatibilité **Combined Status** (si installé) : position stable et correcte, avec et sans effet mouillé (wetness)
- [x] Sans Combined Status : position stable, avec et sans effet mouillé
- [x] Option "Food Memory HUD" = OFF → le widget n'apparaît pas du tout
- [x] Option "Food Memory HUD position" : tester au moins 2 valeurs différentes (ex. 80 et 200) → le widget se décale verticalement en conséquence
- [x] Reconnexion / rechargement de save avec file déjà remplie → le HUD affiche immédiatement le bon état (pas de slots vides au premier affichage)

---

## 4. Options du mod (modinfo.lua)

- [x] "Food Memory Size" : Default / Fixed 2 / Fixed 3 / Fixed 4 → chacune change effectivement N (cf. section 2)
- [x] "Memory Multiplier (1st/2nd/3rd/4th repeat)" : changer une valeur (ex. multiplier_1 à 0.50) → le malus au 2e repas identique reflète bien la nouvelle valeur
- [x] Mettre "Memory Multiplier (4th repeat)" à une valeur **non nulle** → à la 5e occurrence, Warly mange normalement (pas de refus, car mult ≠ 0)
- [x] Remettre 4th repeat à 0.00 → le refus revient

---

## 5. Restriction "cuisinables par Warly uniquement" (Phase 4, mécanisme warly_only)

- [x] Un **autre personnage** (ex. Wilson) ne peut pas obtenir les plats exclusifs listés ci-dessous, même avec les bons ingrédients dans la marmite (le test de recette échoue, aucun plat ne sort, ou un plat vanilla générique sort à la place)
- [x] **Warly** peut cuisiner chaque plat exclusif listé ci-dessous, aussi bien sur un **cookpot normal** que sur le **portable cookpot**
- [x] Vérifier qu'il n'y a pas de régression sur un plat **vanilla non-exclusif** (ex. meatballs) : toujours cuisinable par tout le monde normalement

---

## 6. Plats vanilla modifiés (Phase 4, étape 10) — un par un

### Moqueca
- [x] Recette : fish + onion/onion_cooked + tomato/tomato_cooked, pas d'ingrédient inedible
- [x] Stats : HP 60 / Faim **90** (vs 112.5 vanilla) / Sanité 33
- [x] Icône correcte à la sortie de la marmite et dans l'inventaire

### Bone bouillon (bonesoup)
- [x] Recette : 2 boneshard + onion/onion_cooked, pas plus de 2 ingrédients inedible au total
- [x] Stats : HP 32 / Faim 150 / Sanité 5 (identiques vanilla)

### Monstertartare
- [x] Vérifier que ça ne marche pas avec seulement les Durians ! (au moins une monster meat)
- [x] Stats : HP -20 / **Faim 75** (vs 62.5 vanilla) / Sanité -20

### Fish cordon bleu (frogfishbowl)
- [x] Recette : 2 froglegs (cru ou cuit, mélange ok) + fish ≥ 1, pas d'inedible
- [x] Stats : HP 20 / Faim 37.5 / Sanité -10
- [x] Pas de conflit de priorité avec Surf'n'Turf (le bon plat sort si les deux recettes sont théoriquement satisfaites)
- [x] Buff `buff_moistureimmunity` dure **1 jour complet** (TOTAL_DAY_TIME) au lieu de la durée vanilla courte (day_time) — chronométrer ou vérifier au minimum "dure clairement plus longtemps que d'habitude"

### Asparagazpacho (gazpacho)
- [x] Recette : 2 asparagus (cru/cuit) + frozen ≥ 2
- [x] Stats : HP 3 / Faim 25 / Sanité 10 (identiques vanilla)
- [x] Effet de froid (température -40) dure **1 jour complet** au lieu de la durée vanilla
-> OK il y avait un bug (durée non modifiée) --> corrigé

### Grim galette (nightmarepie)
- [x] Recette : 2 nightmare fuel + au moins 1 valeur veggie (plus besoin de potato+onion précisément)
- [x] Stats : **HP 5** (vs 1 vanilla) / Faim 25 / Sanité 5
- [x] Effet vanilla conservé : swap HP ↔ Sanité en pourcentage à la consommation

### Volt goat chaud-froid (voltgoatjelly)
- [x] Recette : lightninggoathorn + sweetener ≥ 1 + frozen ≥ 1
- [x] Stats : HP 3 / Faim 37.5 / **Sanité 5** (vs 10 vanilla)
- [x] Buff `buff_electricattack` dure **1 jour complet** au lieu de la durée vanilla

### Glowberry mousse (glowberrymousse)
- [x] Recette : wormlight (ou 2 wormlight_lesser) + fruit ≥ 2, pas meat, pas inedible
- [x] Stats : HP 3 / Faim 25 / Sanité 10
- [x] La lumière (wormlight) dure **1 jour complet** après consommation (pas la durée vanilla de 2 jours, pas infinie)
- [x] La lumière reste à pleine intensité jusqu'aux 60 dernières secondes, puis décroît progressivement jusqu'à 0 (fenêtre de fondu fixe, pas un pourcentage)
- [x] Synchronisation client : la décroissance visuelle de la lumière est fluide côté client (pas de saut brusque ou de désync)
- [ ] (Si possible de tester à plusieurs) : un autre joueur qui mange la mousse bénéficie aussi de la durée/décroissance correcte

---

## 7. Spicy burger (Phase 4, étape 11 — premier plat nouveau)

- [x] Recette : 2 pepper (cru/cuit) + meat ≥ 1, pas d'inedible
- [x] Stats : HP 3 / Faim 37.5 / Sanité 10
- [x] Buff chaud : +40°C pendant 1 jour complet (pas d'icône de buff dédiée — normal par design, c'est un modificateur passif)
- [x] Icône correcte à la sortie de la marmite (placeholder emprunté à monstertartare — acceptable pour l'instant)
- [ ] Icône correcte dans l'inventaire (vraie icône `spicyburger.tex`, pas le placeholder)
- [ ] Icône correcte dans le widget HUD mémoire (section 3) après consommation
- [ ] Apparence "tenue en main" : actuellement un placeholder (visuel de monstertartare) — **non bloquant**, juste à confirmer que ça ne crashe pas
- [x] Le plat se comporte normalement avec la mémoire FIFO (malus de répétition, refus à la 5e fois, etc. — section 2)
- [ ] Le plat est bien dans la liste des plats donnant le bonus +15 faim prévu en étape 12 — **non applicable pour l'instant, bonus pas encore implémenté**

---

## 8. Checks généraux / non-régression

- [x] Pas de message d'erreur Lua dans les logs client ou serveur au chargement du mod
- [x] Pas de message d'erreur au chargement d'une save existante
- [x] Pas de crash lors d'un cycle complet : cuisiner → manger → refuser → sauvegarder → recharger
- [x] Mod compatible avec au moins un autre mod HUD courant (Combined Status) sans conflit visuel majeur
- [x] Jouer un autre personnage que Warly dans la même partie : aucun comportement du mod ne s'applique à lui (pas de mémoire FIFO, pas de HUD, plats exclusifs non cuisinables)

### 9. Checks nouveau plat

**Cuisine**
- [ ] La recette marche, dans le cookpot normal et le portable cookpot
- [ ] Un ingrédient interdit (ex. twigs) empêche le plat de sortir
**Visuels et textes**
- [ ] Dessin correct dans la marmite et au sol
- [ ] Icône correcte dans l'inventaire et dans le HUD
- [ ] Nom au survol et réplique de Warly (Option + clic gauche)
**Consommation**
- [ ] Vie / faim / sanité conformes à CONTENT.md
- [ ] L'effet fonctionne et dure 1 jour (480 s)
- [ ] Manger le plat plusieurs fois réduit ses stats (mémoire FIFO)