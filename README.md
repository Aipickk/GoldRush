# Gold Rush

**For World of Warcraft: Forever.** Gold Rush tells you how much gold you really make per hour, where to farm for your level with your own auction house prices, and what every item is worth.

## Features

- **Farming session**: gold per hour from the coins you pick up and the value of everything you loot, with your farming time and your best loot. Pause it, start a new one, and it pauses on its own while you are away (/afk). Money from merchants, the auction house, the mail and trades is left out: only what the field gives you counts.
- **Gold per hour counter**: a small bar on screen with your current rate. Shift + click pauses or resumes the session.
- **Farm spots tab**: 31 open-world spots from level 8 to 60 (gnolls, elementals, owlbeasts, rocs, turtles, ogres, satyrs, devilsaurs, frostsabers...), ranked by what one kill is worth with your prices. Hover a spot for each monster, its level and its best drops with their chance and value. Skinning is counted when you have it, and shown apart when you don't. At level 55 and above, six dungeon runs with the gold per hour given by the guides.
- **Gathering tab**: herbs and ores with the skill needed, your own skill, what one unit sells for and the zones where they grow.
- **Prices in tooltips**: the auction house price (and how old it is) and the merchant price of every item.
- English and French.

## Where the prices come from

Addons can't read prices on the Internet, so Gold Rush uses what your game sees, on your realm and faction:

- **Full auction house scan**: open the auction house and click **Gold Rush Scan**. The game allows one full scan every 15 minutes; it reads every auction and keeps the lowest price of each item.
- **Your searches**: every search you make at the auction house records the prices it shows.
- **Auctionator or TradeSkillMaster**: their prices are used when they are installed.
- **Merchants**: until an auction price is known, and whenever a merchant pays more.

The value of an item is what selling it brings: the lowest auction price minus the 5% auction house cut, or the merchant price when that is better.

## How the value of a spot is worked out

For each monster, Gold Rush knows its loot as recorded on Wowhead Forever on 30 November 2026: each item, its chance to drop and how many drop at once. The value of one kill is the sum of chance × count × your price, averaged over the monsters of the spot. Coins dropped by monsters come on top. Prices move a lot on a young realm (Giant Eggs went from about 1 gold to 15 silver in a week), which is why the ranking uses your prices rather than numbers from a guide.

## Commands

- `/gr` or `/goldrush`: show or hide the window
- `/gr spots`: farm spots
- `/gr gather`: gathering
- `/gr pause`: pause or resume the session
- `/gr new`: start a new session
- `/gr counter`: show or hide the counter
- `/gr reset`: move the window and the counter back to their default places
- `/gr minimap`: show or hide the minimap button
- `/gr help`: list the commands

## Minimap button and settings

- A button sits around the minimap: left click opens or closes the window, right click opens the settings, and you can drag it around the minimap.
- Gold Rush has its own page in the game menu: Options > AddOns > Gold Rush, with the counter, the tooltip prices and the pause while away.

## Names in French

Monster names come from the game itself when it knows the creature. Otherwise, on a French client, they come from the French World of Warcraft Classic database of pfQuest (github.com/shagu/pfQuest, MIT license).

## Fonts

The window uses Cinzel and Inter, under the SIL Open Font License (license files in Media/Fonts).

---

# Ruée vers l'or

**Pour World of Warcraft: Forever.** Ruée vers l'or te dit combien d'or tu gagnes vraiment par heure, où farmer à ton niveau avec tes propres prix de l'hôtel des ventes, et ce que vaut chaque objet.

## Fonctions

- **Session de farm** : or par heure à partir des pièces ramassées et de la valeur de tout ce que tu ramasses, avec ton temps de farm et ton meilleur butin. Mets-la en pause, commences-en une nouvelle, et elle se met en pause toute seule quand tu es absent (/afk). L'argent des marchands, de l'hôtel des ventes, du courrier et des échanges n'est pas compté : seulement ce que le terrain te rapporte.
- **Compteur d'or par heure** : une petite barre à l'écran avec ton rythme du moment. Maj + clic met la session en pause ou la reprend.
- **Onglet Endroits** : 31 endroits en extérieur du niveau 8 au niveau 60 (gnolls, élémentaires, œufs géants, rocs, tortues, ogres, satyres, diablosaures, sabres-de-givre...), classés selon ce que rapporte un monstre tué avec tes prix. Survole un endroit pour voir chaque monstre, son niveau et son meilleur butin avec sa chance et sa valeur. Le Dépeçage est compté si tu l'as, et affiché à part sinon. À partir du niveau 55, six parcours de donjon avec l'or par heure donné par les guides.
- **Onglet Récolte** : herbes et minerais avec la compétence requise, ta compétence, ce que rapporte une unité et les zones où les trouver.
- **Prix dans l'infobulle** : le prix de l'hôtel des ventes (et son âge) et le prix du marchand de chaque objet.
- Français et anglais.

## D'où viennent les prix

Un addon ne peut pas lire de prix sur Internet, donc Ruée vers l'or utilise ce que ton jeu voit, sur ton royaume et pour ta faction :

- **Scan complet de l'hôtel des ventes** : ouvre l'hôtel des ventes et clique sur **Scan Ruée vers l'or**. Le jeu permet un scan complet toutes les 15 minutes ; il lit toutes les ventes et garde le prix le plus bas de chaque objet.
- **Tes recherches** : chaque recherche que tu fais à l'hôtel des ventes enregistre les prix qu'elle affiche.
- **Auctionator ou TradeSkillMaster** : leurs prix sont utilisés s'ils sont installés.
- **Marchands** : tant qu'aucun prix de l'hôtel des ventes n'est connu, et quand un marchand paie plus.

La valeur d'un objet, c'est ce que sa vente rapporte : le prix le plus bas de l'hôtel des ventes moins la commission de 5 %, ou le prix du marchand s'il est meilleur.

## Comment la valeur d'un endroit est calculée

Pour chaque monstre, Ruée vers l'or connaît son butin tel que Wowhead Forever l'a relevé le 30 novembre 2026 : chaque objet, sa chance de tomber et combien en tombent à la fois. La valeur d'un monstre tué est la somme de chance × nombre × ton prix, en moyenne sur les monstres de l'endroit. Les pièces lâchées par les monstres viennent en plus. Les prix bougent beaucoup sur un royaume jeune (l'Œuf géant est passé d'environ 1 pièce d'or à 15 pièces d'argent en une semaine), c'est pour ça que le classement utilise tes prix et pas les chiffres d'un guide.

## Commandes

- `/gr` ou `/goldrush` : afficher ou cacher la fenêtre
- `/gr endroits` : endroits de farm
- `/gr recolte` : récolte
- `/gr pause` : mettre en pause ou reprendre la session
- `/gr nouvelle` : commencer une nouvelle session
- `/gr compteur` : afficher ou cacher le compteur
- `/gr reset` : remettre la fenêtre et le compteur à leur place de départ
- `/gr minicarte` : afficher ou cacher le bouton de la minicarte
- `/gr aide` : liste des commandes

## Bouton de la minicarte et réglages

- Un bouton se trouve autour de la minicarte : clic gauche pour ouvrir ou fermer la fenêtre, clic droit pour les réglages, et tu peux le faire glisser autour de la minicarte.
- Ruée vers l'or a sa propre page dans le menu du jeu : Options > AddOns > Ruée vers l'or, avec le compteur, les prix dans l'infobulle et la pause pendant l'absence.

## Noms en français

Les noms des monstres viennent du jeu quand il connaît déjà la créature. Sinon, sur un client français, ils viennent de la base française de World of Warcraft Classic de pfQuest (github.com/shagu/pfQuest, licence MIT).

## Polices

La fenêtre utilise Cinzel et Inter, sous licence SIL Open Font License (fichiers de licence dans Media/Fonts).
