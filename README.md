# Gold Rush

**For World of Warcraft: Forever.** Gold Rush tells you how much gold you really make per hour, where to farm for your level with your own auction house prices, what to sell and where, what to craft, which auctions are bargains, and how far you are from your gold goal.

## Features

- **Farming session**: gold per hour from the coins you pick up and the value of everything you loot, with your farming time and your best loot. Pause it, start a new one, and it pauses on its own while you are away (/afk). Money from merchants, the auction house, the mail and trades is left out: only what the field gives you counts.
- **Resizable window**: drag its bottom right corner to make it bigger or smaller; everything inside adapts to the new size, which is kept.
- **Gold per hour counter**: a small bar on screen with your current rate. Shift + click pauses or resumes the session.
- **Farm spots tab**: 69 open-world spots from level 8 to 60 (gnolls, elementals, owlbeasts, rocs, turtles, ogres, satyrs, devilsaurs, frostsabers, black dragonkin, Stone Guardians...), ranked by what one kill is worth with your prices. Hover a spot for each monster, its level and its best drops with their chance and value. Skinning is counted when you have it, and shown apart when you don't. Each spot shows the exact coordinates where the most of its monsters stand (from the Wowhead Forever maps); click it to put a waypoint there (TomTom when installed).
- **Fishing**: in the Farm spots tab, 34 zones ranked by what one catch is worth with your prices.
- **Dungeons**: in the Farm spots tab, 11 dungeons from Scarlet Monastery to Stratholme ranked by what a trash kill is worth with your prices, with their best drops, plus seven level 60 dungeon runs with the gold per hour given by the guides. The farms the guides advise against or that hotfixes weakened (The Drowned City trash, the Zul'Farrak graveyard zombies, the Blackmaw Hold devotees, the Scarlet Monastery chests...) are listed at the bottom, marked "To avoid", with the reason. A counter shows your dungeon entries this hour: WoW Forever allows 5 per dungeon per hour.
- **Loot alert**: a warning on screen and a sound when loot worth at least 1 gold (adjustable) or an epic item lies in the loot window.
- **Sell tab**: every item of your bags, bank and mail (read when you open them), where it sells best and what it brings, with the totals on top. Items worth much more at the auction house than at a merchant are marked. Sell all your grey items in one click at a merchant.
- **Craft tab**: the recipes of your professions (read when you open their window), with the cost of their materials and what the item sells for, sorted by profit. Materials already in your bags count for what selling them would bring, and the tab shows how many you can craft with them. Cooldowns (Transmute: Arcanite, Mooncloth...) with the time left, and a message when one that earns gold is ready.
- **Waylaid Crates**: in the Craft tab, the 30 Waylaid Crates ranked by what one point of Merchant's Favor costs in gold with your prices, the cheapest first. Each crate shows its cheapest bundle and its Favor, and its tooltip lists every way to fill it with its cost and its cost per Favor, how much of each you have, and what the empty crate would sell for. Crates in your bags, and the ones your bags can fill, are marked. Crate tooltips show their Favor and the cheapest way to fill them. Turn the filled crates in to Dokimi (The Barrens, Horde) or Marcy Baker (Redridge Mountains, Alliance). On top of the list, the one-time quests You're Hired! (+25 Favor) and Special Deliveries (+30 Favor) while you have not done them, and at the bottom what the Craftsman's Writs give since the hotfixes of 8 December 2026.
- **Market tab**: the bargains of your last full scan (items sold under what a merchant pays for them, or at 70% of their usual price or less) and the prices that moved the most.
- **Price history**: the lowest price of each day is kept for 14 days; item tooltips show an arrow with the change against the usual price.
- **Ledger tab**: a gold goal (for example 1000 for the epic mount) with the farming time left at your rate, the gold of all your characters with today's and this week's change, your best and last sessions, and your gold per hour by place and by day.
- **Gathering tab**: herbs and ores with the skill needed, your own skill, what one unit sells for and the zones where they grow.
- **Prices in tooltips**: the auction house price (and how old it is) and the merchant price of every item.
- English and French.

## Where the prices come from

Addons can't read prices on the Internet, so Gold Rush uses what your game sees, on your realm and faction:

- **Full auction house scan**: open the auction house and click **Gold Rush Scan** (under the bottom right corner of the auction house, also in the Market tab or with `/gr scan`). The game allows one full scan every 15 minutes; it reads every auction and keeps the lowest price of each item.
- **Your searches**: every search you make at the auction house records the prices it shows.
- **Auctionator or TradeSkillMaster**: their prices are used when they are installed.
- **Merchants**: until an auction price is known, and whenever a merchant pays more.

The value of an item is what selling it brings: the lowest auction price minus the 5% auction house cut, or the merchant price when that is better.

## How the value of a spot is worked out

For each monster, Gold Rush knows its loot as recorded on Wowhead Forever (30 November to 3 December 2026): each item, its chance to drop and how many drop at once. The value of one kill is the sum of chance × count × your price, averaged over the monsters of the spot (in dungeons, the monsters killed most often weigh the most; bosses are left out, and so are the Zul'Farrak graveyard zombies, which no longer drop loot). Coins dropped by monsters come on top. Prices move a lot on a young realm (Giant Eggs went from about 1 gold to 15 silver in a week), which is why the ranking uses your prices rather than numbers from a guide.

## Commands

- `/gr` or `/goldrush`: show or hide the window
- `/gr spots`: farm spots
- `/gr gather`: gathering
- `/gr sell`, `/gr craft`, `/gr market`, `/gr ledger`: the other tabs
- `/gr crates`: the Waylaid Crates, by cost per point of Merchant's Favor
- `/gr junk`: sell your grey items (at a merchant)
- `/gr scan`: full auction house scan (at the auction house)
- `/gr goal 1000`: set a gold goal of 1000 gold (`/gr goal` alone clears it)
- `/gr pause`: pause or resume the session
- `/gr new`: start a new session
- `/gr counter`: show or hide the counter
- `/gr reset`: move the window and the counter back to their default places, and give the window its first size
- `/gr minimap`: show or hide the minimap button
- `/gr help`: list the commands

## Minimap button and settings

- A button sits around the minimap: left click opens or closes the window, right click opens the settings, and you can drag it around the minimap.
- Gold Rush has its own page in the game menu: Options > AddOns > Gold Rush, with the counter, the tooltip prices, the pause while away and the loot alert.

## Names in French

Monster names come from the game itself when it knows the creature. Otherwise, on a French client, they come from the French World of Warcraft Classic database of pfQuest (github.com/shagu/pfQuest, MIT license).

## Fonts

The window uses Cinzel and Inter, under the SIL Open Font License (license files in Media/Fonts).

---

# Ruée vers l'or

**Pour World of Warcraft: Forever.** Ruée vers l'or te dit combien d'or tu gagnes vraiment par heure, où farmer à ton niveau avec tes propres prix de l'hôtel des ventes, quoi vendre et où, quoi fabriquer, quelles ventes sont de bonnes affaires, et où tu en es de ton objectif d'or.

## Fonctions

- **Session de farm** : or par heure à partir des pièces ramassées et de la valeur de tout ce que tu ramasses, avec ton temps de farm et ton meilleur butin. Mets-la en pause, commences-en une nouvelle, et elle se met en pause toute seule quand tu es absent (/afk). L'argent des marchands, de l'hôtel des ventes, du courrier et des échanges n'est pas compté : seulement ce que le terrain te rapporte.
- **Fenêtre redimensionnable** : fais glisser son coin en bas à droite pour l'agrandir ou la rétrécir ; tout le contenu s'adapte à la nouvelle taille, qui est gardée.
- **Compteur d'or par heure** : une petite barre à l'écran avec ton rythme du moment. Maj + clic met la session en pause ou la reprend.
- **Onglet Endroits** : 69 endroits en extérieur du niveau 8 au niveau 60 (gnolls, élémentaires, œufs géants, rocs, tortues, ogres, satyres, diablosaures, sabres-de-givre, draconiens noirs, gardes de pierre...), classés selon ce que rapporte un monstre tué avec tes prix. Survole un endroit pour voir chaque monstre, son niveau et son meilleur butin avec sa chance et sa valeur. Le Dépeçage est compté si tu l'as, et affiché à part sinon. Chaque endroit indique les coordonnées exactes où se trouvent le plus de ses monstres (cartes de Wowhead Forever) ; un clic dessus pose un repère sur ta carte (dans TomTom s'il est installé).
- **Pêche** : dans l'onglet Endroits, 34 zones classées selon ce que rapporte une prise avec tes prix.
- **Donjons** : dans l'onglet Endroits, 11 donjons du Monastère écarlate à Stratholme classés selon ce que rapporte un monstre tué (hors boss) avec tes prix, avec leur meilleur butin, et sept parcours de donjon au niveau 60 avec l'or par heure donné par les guides. Les farms que les guides déconseillent ou que les correctifs ont affaiblis (monstres de la cité Submergée, zombies du cimetière de Zul'Farrak, dévots du Repaire des Noiregueules, coffres du Monastère écarlate...) sont listés en bas, marqués « À éviter », avec la raison. Un compteur montre tes entrées en donjon cette heure : WoW Forever en permet 5 par donjon et par heure.
- **Alerte de butin** : un avertissement à l'écran et un son quand un butin d'au moins 1 po (réglable) ou un objet épique se trouve dans la fenêtre de butin.
- **Onglet Vendre** : chaque objet de tes sacs, de ta banque et de ton courrier (lus quand tu les ouvres), où il se vend le mieux et ce qu'il rapporte, avec les totaux en haut. Les objets qui valent bien plus à l'hôtel des ventes que chez un marchand sont signalés. Vente de tous les objets gris en un clic chez un marchand.
- **Onglet Fabriquer** : les recettes de tes métiers (lues quand tu ouvres leur fenêtre), avec le coût des composants et le prix de vente de l'objet, triées par bénéfice. Les composants déjà dans tes sacs comptent pour ce que leur vente rapporterait, et l'onglet montre combien tu peux en fabriquer avec. Temps de recharge (Transmutation : Arcanite, Étoffe lunaire...) avec le temps restant, et un message quand une recette rentable est prête.
- **Caisses égarées** : dans l'onglet Fabriquer, les 30 Caisses égarées classées selon ce que coûte un point de Faveur marchande en or avec tes prix, la moins chère en tête. Chaque caisse affiche son lot le moins cher et sa Faveur, et son infobulle liste toutes les façons de la remplir avec leur coût et leur coût par point de Faveur, ce que tu en as déjà, et ce que rapporterait la caisse vide. Les caisses de tes sacs, et celles que tes sacs peuvent remplir, sont signalées. L'infobulle des caisses indique leur Faveur et la façon la moins chère de les remplir. Rapporte les caisses remplies à Dokimi (Les Tarides, Horde) ou à Marcy Fournier (Les Carmines, Alliance). En haut de la liste, les quêtes uniques « You're Hired! » (+25 Faveurs) et « Special Deliveries » (+30 Faveurs) tant que tu ne les as pas faites, et en bas ce que rapportent les mandats d'artisan depuis les correctifs du 8 décembre 2026.
- **Onglet Marché** : les bonnes affaires de ton dernier scan complet (objets vendus moins cher que ce qu'en paie un marchand, ou à 70 % de leur prix habituel ou moins) et les prix qui ont le plus bougé.
- **Historique des prix** : le prix le plus bas de chaque jour est gardé 14 jours ; l'infobulle des objets montre une flèche avec l'écart par rapport au prix habituel.
- **Onglet Bilan** : un objectif d'or (par exemple 1000 pour la monture épique) avec le temps de farm restant à ton rythme, l'or de tous tes personnages avec la progression du jour et de la semaine, tes meilleures et dernières sessions, et ton or par heure par endroit et par jour.
- **Onglet Récolte** : herbes et minerais avec la compétence requise, ta compétence, ce que rapporte une unité et les zones où les trouver.
- **Prix dans l'infobulle** : le prix de l'hôtel des ventes (et son âge) et le prix du marchand de chaque objet.
- Français et anglais.

## D'où viennent les prix

Un addon ne peut pas lire de prix sur Internet, donc Ruée vers l'or utilise ce que ton jeu voit, sur ton royaume et pour ta faction :

- **Scan complet de l'hôtel des ventes** : ouvre l'hôtel des ventes et clique sur **Scan Ruée vers l'or** (sous le coin en bas à droite de l'hôtel des ventes, aussi dans l'onglet Marché ou avec `/gr scan`). Le jeu permet un scan complet toutes les 15 minutes ; il lit toutes les ventes et garde le prix le plus bas de chaque objet.
- **Tes recherches** : chaque recherche que tu fais à l'hôtel des ventes enregistre les prix qu'elle affiche.
- **Auctionator ou TradeSkillMaster** : leurs prix sont utilisés s'ils sont installés.
- **Marchands** : tant qu'aucun prix de l'hôtel des ventes n'est connu, et quand un marchand paie plus.

La valeur d'un objet, c'est ce que sa vente rapporte : le prix le plus bas de l'hôtel des ventes moins la commission de 5 %, ou le prix du marchand s'il est meilleur.

## Comment la valeur d'un endroit est calculée

Pour chaque monstre, Ruée vers l'or connaît son butin tel que Wowhead Forever l'a relevé (du 30 novembre au 3 décembre 2026) : chaque objet, sa chance de tomber et combien en tombent à la fois. La valeur d'un monstre tué est la somme de chance × nombre × ton prix, en moyenne sur les monstres de l'endroit (en donjon, les monstres les plus souvent tués comptent le plus ; les boss ne sont pas comptés, ni les zombies du cimetière de Zul'Farrak, qui ne donnent plus de butin). Les pièces lâchées par les monstres viennent en plus. Les prix bougent beaucoup sur un royaume jeune (l'Œuf géant est passé d'environ 1 pièce d'or à 15 pièces d'argent en une semaine), c'est pour ça que le classement utilise tes prix et pas les chiffres d'un guide.

## Commandes

- `/gr` ou `/goldrush` : afficher ou cacher la fenêtre
- `/gr endroits` : endroits de farm
- `/gr recolte` : récolte
- `/gr vendre`, `/gr fabriquer`, `/gr marche`, `/gr bilan` : les autres onglets
- `/gr caisses` : les Caisses égarées, par coût par point de Faveur marchande
- `/gr gris` : vendre tes objets gris (chez un marchand)
- `/gr scan` : scan complet de l'hôtel des ventes (à l'hôtel des ventes)
- `/gr objectif 1000` : objectif de 1000 po (`/gr objectif` seul l'efface)
- `/gr pause` : mettre en pause ou reprendre la session
- `/gr nouvelle` : commencer une nouvelle session
- `/gr compteur` : afficher ou cacher le compteur
- `/gr reset` : remettre la fenêtre et le compteur à leur place de départ, et la fenêtre à sa taille de départ
- `/gr minicarte` : afficher ou cacher le bouton de la minicarte
- `/gr aide` : liste des commandes

## Bouton de la minicarte et réglages

- Un bouton se trouve autour de la minicarte : clic gauche pour ouvrir ou fermer la fenêtre, clic droit pour les réglages, et tu peux le faire glisser autour de la minicarte.
- Ruée vers l'or a sa propre page dans le menu du jeu : Options > AddOns > Ruée vers l'or, avec le compteur, les prix dans l'infobulle, la pause pendant l'absence et l'alerte de butin.

## Noms en français

Les noms des monstres viennent du jeu quand il connaît déjà la créature. Sinon, sur un client français, ils viennent de la base française de World of Warcraft Classic de pfQuest (github.com/shagu/pfQuest, licence MIT).

## Polices

La fenêtre utilise Cinzel et Inter, sous licence SIL Open Font License (fichiers de licence dans Media/Fonts).
