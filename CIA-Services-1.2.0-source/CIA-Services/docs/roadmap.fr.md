# CIA Services — pistes après la version 1.2.0-rc1

Les fonctions ci-dessous restent à prototyper. Les trois mods fournis servent de références. Aucun fichier de ces mods n’est inclus dans CIA Services.

## Coffre de service

Limiter l’interaction au véhicule de la location active, stationné et présent, parmi Patriot ’92, Stockade ’99, Stanier G2, Buffalo ’19 et Bison 1800. Vérifier son identifiant et son modèle avant chaque interaction. Tester la roue native au coffre, les animations, le rangement et la reprise d’une arme ainsi que les tenues. Aucune inscription permanente de la voiture au garage. Ne jamais modifier le coffre du véhicule personnel.

Trunk Anywhere 0.1.11 décrit une roue à distance basée sur un véhicule enregistré, sous VISE 1.0.0. Le plugin fourni est compilé. Sa notice ne démontre pas qu’un véhicule de location peut être associé au rangement natif sous VISE 0.9.9. Vérifier cette association avant de proposer un bouton. Tester les cinq carrosseries, la fin de suivi, un changement de location, une disparition du véhicule et un rechargement. Si les objets ne peuvent pas être récupérés sans perte ni duplication, désactiver le dépôt.

## Renforts

Étudier les rôles distincts de dirty_work_crew, dirty_work_squad et dirty_work_guards dans Dirty Work 3.0 pour VODKA. Concevoir une équipe mobile de un à trois agents. Appliquer les huit paliers BuckMe et facturer uniquement après arrivée de toute l’équipe. Protéger les deux protagonistes. Valider le suivi en voiture et à pied, les sièges disponibles et le départ de l’équipe. Tester les invites natives sur L2 sans perturber la visée, les interactions normales ou le téléphone. Aucun panneau superposé.

## Opérations et GPS

Prototype proposé : un message d’un numéro masqué propose une escorte. Le joueur accepte dans le téléphone, rejoint la source, la récupère puis la dépose. Le débriefing accorde une récompense unique. L’inbox et la gestion des étapes de Dirty Work donnent des exemples de séparation entre messages, état et nettoyage. Vérifier si Phone Kit permet un expéditeur masqué. Ne pas simuler un SMS avec un overlay.

GPS Tools 1.7.0 utilise les événements gps_tools:stops, gps_tools:way et gps_tools:trip dans gps_tools_ui.luau. Ce sont des événements internes observés, sans garantie de stabilité. Garder les objectifs CIA indépendants du trajet du joueur. Afficher seulement le prochain objectif avec un repère natif distinct. Ne jamais recréer un point GPS effacé. Ne pas activer la conduite automatique. Tester sans GPS Tools, avec plusieurs arrêts et en cas de modification du trajet. Retirer uniquement les repères de la mission en cas d’échec, de mort, d’annulation ou de fin de session.

## Progression

Réserver les grades à de nouveaux avantages, véhicules, armes ou tenues. Calculer le tarif de base selon le solde avant commande, appliquer une remise plafonnée une seule fois et afficher le prix arrondi avant confirmation. Tester tous les seuils de richesse avec chaque grade. Préserver les services déjà débloqués.

## Autre référence à tester

RydeMeEscort 0.9.0 ne fournit que RydeMeEscort.asi, sans documentation ni sources. À examiner séparément en jeu si une mission d’escorte est retenue. Aucune hypothèse de compatibilité et aucune dépendance ajoutée.
