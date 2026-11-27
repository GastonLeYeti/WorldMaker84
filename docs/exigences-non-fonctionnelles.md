# Exigences non fonctionnelles

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Les objectifs ci-dessous cadrent les attentes générales ; les valeurs précises restent à affiner avec le prestataire au regard de sa proposition d'architecture d'hébergement.

- Temps réel perçu comme **instantané** pour les actions critiques (déplacement de pion, résultat de dé) dans le cadre d'une session jouée par un petit groupe (une table de jeu de rôle classique).
- **[TRANCHÉ]** Jusqu'à **10 joueurs + le MJ** par partie, soit 11 comptes connectés, plus un éventuel **écran TV appairé** : jusqu'à **12 connexions simultanées** au canal d'une même `Party`.
- **[TRANCHÉ]** La plateforme n'est pas à usage strictement solo : plusieurs MJ (entourage de l'auteur du projet) l'utiliseront en parallèle, avec plusieurs parties et univers actifs simultanément. Ce n'est pas un facteur de charge massive, mais cela confirme que le cloisonnement strict des données par utilisateur (voir [`securite.md`](securite.md)) est un vrai prérequis fonctionnel, pas une précaution excessive.
- **[TRANCHÉ]** Hébergement **cloud** (pas d'auto-hébergement).

> **[DIFFÉRÉ]** Fournisseur cloud précis et service exact (VM classique, PaaS type Render/Heroku, conteneurs...) : choix repoussé à la fin de la bêta, avec les fournisseurs IA et e-mail. D'ici là, `assume_ssl` reste désactivé (voir [`environnement-dev.md`](environnement-dev.md)).

- L'architecture doit rester **maintenable par une seule personne** côté client final : privilégier la simplicité opérationnelle (peu de composants distincts à exploiter) à l'optimisation pour une charge à grande échelle non attendue à ce stade.

## Exigences propres au lot Planning des séances

- **[OBLIGATOIRE]** Le volume d'e-mails reste faible par nature (quelques envois par séance, quelques séances par mois et par table), mais l'exécution doit être **fiable dans le temps** : un rappel programmé plusieurs jours à l'avance doit survivre à un redéploiement de l'application. La file de jobs et son stockage sont donc persistants, jamais en mémoire.
- **[OBLIGATOIRE]** Un échec d'envoi d'e-mail ne doit jamais faire échouer l'action qui l'a déclenché : proposer une séance réussit même si le service d'envoi est indisponible, et l'envoi est réessayé.
- **[OBLIGATOIRE]** Les dates et heures sont stockées en UTC ; l'exactitude de l'affichage local, y compris aux changements d'heure saisonniers, fait partie des attendus.
- **[À VALIDER]** Faut-il conserver une trace des e-mails envoyés (journal d'envoi consultable par le MJ), ou l'état des réponses suffit-il ? Non maquetté.
