# GTA VI • Notes de développement pour DAN

30 décembre 2026 | Mode solo

## GTA VI en solo

Les bases pour reprendre un mod sous VODKA 1.0.2.1, VISE et Phone Kit.

### La règle à garder

Une fonction du jeu peut accepter une demande sans en appliquer l’effet. Après chaque opération, relire ce qui a changé. Un véhicule existe-t-il encore ? Le solde a-t-il baissé ? Le silencieux est-il monté ? En cas de doute, garder un état en attente et éviter de répéter le paiement.

### Trois niveaux de preuve

En jeu indique une observation du joueur ou de ses journaux sous VISE 0.9.9. Le code décrit le comportement prévu de CIA Services 1.2.0. Les simulations vérifient les décisions du mod avec des réponses artificielles. VISE 1.2.0 et CIA Services 1.2.0 ont des numéros identiques et des validations distinctes.

### Séparer la page et la logique

Le script Luau réside dans scripts/, ses modules dans scripts/lib/ et la page dans scripts/phone_kit/apps/. La page demande via phone_kit.call. Le script contrôle le prix et les conditions, puis utilise phone_kit.reply ou phone_kit.to_page. Les avis de mise à jour passent par la page lorsque le réseau le permet.

### Préserver la fluidité

Sous 0.9.9, le banc de test décrit dans le PDF impose 120 000 pas par appel. Répartir les recherches sur plusieurs images. Réserver chaque image au vol et aux commandes. Un contrôle toutes les 250 ms suffit souvent. Isoler les erreurs de chaque service, puis restaurer les commandes en cas d’échec.

**En pratique**

Valider le type des arguments avant chaque nouvelle fonction native. Retenter la résolution après chargement et ne mémoriser que les succès.

*Rovena, GTA 6, ce que CIA Services nous a appris sur le jeu, p. 1–4 et 12.*

## Livraison et carte

Le monde se charge autour du joueur. Un point éloigné reste un emplacement provisoire.

### Choisir un emplacement

En jeu, inspecter les alentours à 180 m pour les livraisons fixes, à 9–50 m pour les voitures proches et à 50–80 m pour les caisses. Contrôler le sol, la pente (environ 23° maximum), la route, l’eau, le toit, les entités puis les obstacles. Un intérieur signalé sans toit peut être un faux positif.

### Éviter le blocage du LAZER

Le journal du point 11 montre un sol trouvé et un contrôle de zone refusé. Rien ne permet d’identifier l’obstacle exact. Le catalogue actuel réserve le point 11 aux véhicules terrestres et hélicoptères. Les avions utilisent les points 01, 06, 14 et 16. Sur 19 sites relevés, 07, 13 et 19 sont exclus.

### Créer une seule fois

Valider le modèle et attendre son chargement, au plus 20 s dans la procédure documentée. Revérifier la place. Une file occupée autorise un nouvel essai sans débit. Avec 0.9.9, retrouver par modèle et proximité. Le suivi par ticket des versions récentes reste à tester en jeu. Éviter la téléportation pendant la livraison.

### Séparer repère et itinéraire

Le script lit le GPS du joueur sans le déplacer ni l’effacer. Le repère de livraison peut être masqué séparément. Préférer le style objectif 0x1857A152 au style GPS 0x85C4987B. Le rôle exact du style dans les plantages passés reste incertain. Avant retrait, vérifier la position car le numéro du repère peut être réutilisé.

**Pour retrouver le code**

Les coordonnées sont dans cia_services_sites.luau. Les données d’ateliers se trouvent dans cia_services_rental.luau. Une altitude GPS nulle doit être réévaluée sur place.

*PDF, p. 4–5 et 9–11. Journal p11 et sources des sites en version 1.2.0.*

## Véhicules et paiements

Conserver les véhicules précédents permet de commander à nouveau sans dépendre de leur suppression.

### Une seule location suivie

Le remplacement échouait même après trois appels de suppression. Le nouveau service réserve un emplacement distinct. Seule la dernière commande payée reste suivie. End rental retire le suivi. Aucune suppression forcée ni limite numérique volontaire. Le jeu peut décharger les entités. Le délai de cinq minutes reste visible.

### Facturer sans doublon

Huit tranches de solde BuckMe déterminent les prix. En cas de changement, demander une nouvelle confirmation. Écrire l’état avant et après le débit. Une réponse de 1 peut indiquer une demande acceptée. Relire le solde jusqu’à cinq secondes. La location est payée avant livraison. Les autres services le sont après réussite.

### Préserver les équipements

Poser la configuration de police sur un véhicule neuf avant de le personnaliser. SET_VEHICLE_FIXED peut la retirer. Recontrôler les traceurs au démarrage puis l’état de vol et l’alarme. Un emplacement lu à zéro ne confirme pas à lui seul le retrait. Le Patriot a résisté à des tirs en essai. Les explosions restent dangereuses.

### Distinguer code et résultat

Le script restitue la moitié des baisses ordinaires de carburant. Le doublement exact de l’autonomie reste à mesurer. Vérifier Pay ’n’ Spray par modèle, surtout pour les voitures banalisées. Une nouvelle session doit repartir sans location active. L’état d’un paiement incertain mérite un contrôle séparé.

**Identifiants utiles**

Emplacement du traceur 0x8C570222. Vitres 0xB8F23806. Pneus 0x814A5969. Les modèles et identifiants 64 bits restent du texte. Comparer les chaînes après normalisation de la casse.

*PDF, p. 3–6, 11 et 14–16. Simulations de location et de facturation de CIA Services 1.2.0.*

## Armes et extraction

Le rapport de Rovena s’arrête avant la correction du silencieux. Le test RC4 complète ce constat.

### Silencieux du kit Assassin

Le joueur a confirmé le silencieux sur le FF-SR en RC4. La 1.2.0 intervient sur l’objet tenu et vérifie le montage ainsi que l’état silencieux. Le reçu doré dans l’application signale le succès. La roue native peut garder son image d’origine. La variante Internal Affairs reste distincte et non garantie. Long Range garde le FF-50.

### Inventaire et téléphone

Prévoir deux armes de poing et deux armes longues visibles. Pour une remise automatique, éviter de remplacer une arme du joueur sans accord. Vérifier l’inventaire réel, les munitions et le gilet. Fermer le téléphone avant de remettre les armes ou de changer de siège. Utiliser les notifications du jeu.

### Police et extraction

Contrôler les étoiles puis la reconnaissance du visage, de la tenue et du véhicule. Rétablir les réactions de la police après le délai prévu. Pour le vol, la trajectoire scriptée a donné de meilleurs résultats que TASK_HELI_MISSION. Limiter l’accélération, revérifier la zone depuis les airs et asseoir le joueur comme passager.

### Partenaire et parachute

Vérifier la présence du partenaire avant le départ et libérer les commandes en cas d’échec. La 1.2.0 contrôle le parachute et peut prévenir le joueur. Son ouverture reste manuelle. L’essai réel de saut reste à faire. Pour les tenues, conserver le corps, la tête, les cheveux et le chargement des pièces pendant toute la scène.

**Références du catalogue**

FF-SR 0x2F824957, variante 0xE96513DC, silencieux 0xC434F4E4, FF-50 0xF6F083A9. Revalider ces identifiants à chaque changement de profil.

*PDF, p. 6–9, 11 et 16. Retour RC4, modules crate et extraction de la 1.2.0.*

## True Knife

Anciennement Impact Lab. La version 0.3.0 mesure la localisation des impacts possibles au couteau.

### Ce que révèle la capture F12

Sur 102,39 s, le script 0.2.3 a vu 23 identifiants et 14 modèles. Les 71 pertes de santé concernent 12 identifiants et 7 modèles. Un modèle peut être partagé et un identifiant peut être réattribué. Un PNJ invisible au filtre peut aussi être absent de la zone chargée.

### Relecture des 71 pertes

Le filtre retient 33 impacts possibles. Il isole 36 pertes répétées de 1 PV sur le même os, une perte éloignée et un passage à zéro rapproché. Les 33 événements se répartissent entre tronc (18), tête (6), cou (3), bras (3), cuisse droite (2) et os inconnu (1). Plusieurs événements peuvent correspondre au même geste.

### Reconnaître le même os

Le nom de la tête correspond à 0x34C53E77. Son indice observé varie entre 218 et 220. Résoudre l’indice pour chaque PNJ. Sur 62 relectures, 58 renvoient le même os et 4 sont indéterminées. Ne pas attribuer arbitrairement une région à 0x8BABE5A3. Le couteau de combat est identifié par 0x4969611C.

### Ce que mesure la 0.3.0

Pour chaque candidat connu, mesurer la position de l’os par rapport au PNJ puis la relire après environ 250 ms. Le cap est en radians. L’avant vaut (−sin h, cos h). Une animation peut déplacer l’os dans ce repère. Il faut encore déterminer la surface, l’orientation et la persistance avant de dessiner une entaille.

**Essai suivant**

Hors mission, F12, un essai à vide puis des contacts espacés. Garder le couteau une seconde. F12, RAPPORT.cmd et Analyse.html. Vérifier les repères valides et relus. Aucun effet visuel ajouté.

*Journal F12 du 30 décembre 2026 à 18 h 49, relecture locale et tests simulés de True Knife 0.3.0.*

## Reprendre le projet

Le cycle de test doit couvrir les refus du jeu, les interruptions et les mises à jour.

### Avant une modification

Conserver le ZIP publié et les sources associées. Partir d’un journal court, relever la version du jeu, de VISE, de Phone Kit et du mod. Tester un changement à la fois. Pour un plantage, exporter le rapport avant la prochaine session. Comparer avec le mod désactivé puis sans téléportation.

### À chaque nouvelle fonction

Contrôler handle_valid puis DOES_ENTITY_EXIST, y compris après une attente. Ne pas appeler de native à la fermeture du jeu. Les écritures dans vise.storage doivent être relues. En cas de doute, journaliser le contexte et renoncer à modifier une autre entité. Garder les tâches de diagnostic désactivées au repos.

### État de CIA Services 1.2.0

Les tests locaux couvrent le catalogue, les quatre services, les erreurs de paiement, le compte à rebours, le GPS et les avis de mise à jour. Neuf scripts Luau passent la validation stricte VISE 1.2.0. La vérification statique des 74 signatures ne teste pas le moteur. Windows et la version finale en jeu restent à vérifier.

### Suite proposée

Mesurer d’abord la stabilité du suivi de True Knife sur plusieurs squelettes. Pour CIA Services, vérifier l’accès au coffre sur une seule voiture puis tester un renfort et une mission courte. Garder les grades et les remises pour après la validation du paiement. Les tenues et véhicules personnalisés restent exploratoires.

**Documents de travail**

Conserver le PDF original pour les tableaux complets et les identifiants. Le kit de publication contient les sources de CIA Services. Le ZIP True Knife contient les tests et la relecture CSV.

*Synthèse du 30 décembre 2026 pour DAN. Témoignages du joueur, rapport de Rovena et contrôles locaux.*
