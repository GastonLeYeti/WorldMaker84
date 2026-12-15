# Hors périmètre de la V1

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

## Options de jeu additionnelles

Un système d'options de jeu additionnelles et optionnelles (règles maison volontairement décalées, contenu improbable pour des sessions ponctuelles entre amis — par exemple des créatures aux capacités improbables ou des règles absurdes pour un one-shot) a été envisagé mais est **explicitement exclu du périmètre de la V1**.

Cette fonctionnalité est purement additive — elle ne dépend d'aucune autre partie du système (moteur, fiche personnage, carte) — et pourra être spécifiée et chiffrée séparément dans une itération ultérieure, sans remise en cause de l'architecture définie dans ce cahier des charges.

## Autour du planning des séances

Le lot **Planning des séances** ([`planning-et-seances.md`](planning-et-seances.md)) entre au périmètre, mais les extensions suivantes en sont **exclues** :

- **Intégration de visioconférence.** Le lieu d'une séance est une valeur descriptive (en ligne, chez le MJ, autre lieu) ; l'application ne crée, n'héberge ni ne rejoint aucun salon audio ou vidéo.
- **Export de calendrier (iCal / .ics) et synchronisation bidirectionnelle** avec Google Agenda, Outlook ou équivalent. Les séances vivent dans l'application et dans les e-mails qu'elle envoie.
- **Sondage de disponibilité** de type « choisissez parmi trois dates ». Le MJ propose une date, les joueurs répondent — il n'y a pas de négociation multi-dates.
- **Notifications push mobiles** et messagerie interne entre membres d'une partie. Les notifications passent exclusivement par l'e-mail et par le temps réel dans l'application.

Ces quatre points sont additifs et pourront être chiffrés séparément. Les séances récurrentes, en revanche, ne sont pas additives — elles changent la modélisation. **[DIFFÉRÉ]** : elles sont repoussées après la V1 et, en V1, le MJ propose chaque séance (voir [`points-ouverts.md`](points-ouverts.md)).
