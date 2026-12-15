# Sécurité et contrôle d'accès

[← Retour au sommaire](../CAHIER_DES_CHARGES.md)

Les règles suivantes sont **impératives et non négociables** ; toute proposition technique du prestataire doit s'y conformer.

## Règles générales

- **[OBLIGATOIRE]** Aucune requête ne doit retourner ou accepter de modifier une ressource (`Party`, `Character`, `TokenPosition`, référentiel d'univers...) sans vérifier explicitement que l'utilisateur authentifié y a effectivement droit (propriétaire MJ, ou membre via `PartyMembership`). Une ressource identifiée uniquement par son identifiant technique dans une requête, sans filtrage par l'utilisateur courant, est un défaut bloquant.
- **[OBLIGATOIRE]** Le calcul de visibilité (brouillard de guerre, informations réservées au MJ) est produit côté serveur et jamais transmis en clair à un client qui ne doit pas y avoir accès, même si l'interface ne l'affiche pas : un client technique inspectant le trafic réseau ne doit voir que ce que son rôle autorise.
- **[OBLIGATOIRE]** La protection CSRF doit rester active sur l'ensemble des actions de mutation, y compris les actions d'édition de carte ou de référentiel appelées en arrière-plan (format JSON/AJAX).
- **[OBLIGATOIRE]** HTTPS est forcé en production, sans exception.
- **[OBLIGATOIRE]** Toute clé ou identifiant de service tiers (fournisseur de génération IA, service d'envoi d'e-mails, etc.) est exclusivement chargé depuis des variables d'environnement ou un mécanisme de secrets chiffrés — jamais en dur dans le code source ou les fichiers de configuration versionnés.
- **[OBLIGATOIRE]** Toute réponse HTML porte une **Content Security Policy stricte à nonce**, en mode appliqué (jamais `report_only`) : `default-src 'self'`, `object-src 'none'`, `frame-ancestors 'none'`, `base-uri 'self'`, et `script-src` / `style-src` limités à `'self'` plus un nonce tiré au hasard à chaque requête. `'unsafe-inline'` et `'unsafe-eval'` sont interdits. Toute balise `<script>`, `<style>` ou feuille de style d'un gabarit porte ce nonce (`csp_meta_tag`, `javascript_include_tag`, `stylesheet_link_tag`, `vite_*_tag`, `javascript_tag`, qui l'ajoutent automatiquement) ; pas de gestionnaire d'événement ni d'attribut `style` en ligne dans le HTML (les styles se posent par feuille de style ou par l'API CSSOM). L'origine du serveur Vite (HTTP et WebSocket de rechargement à chaud) n'est autorisée qu'en développement, jamais en test ni en production. La configuration est dans `config/initializers/content_security_policy.rb`.
- **[OBLIGATOIRE]** Chaque abonnement à un canal temps réel (voir [`flux-temps-reel.md`](flux-temps-reel.md)) vérifie l'autorisation d'accès à la connexion, pas uniquement au niveau de l'affichage : un client ne doit pas pouvoir s'abonner au canal d'une `Party` à laquelle il n'appartient pas.

## Taille maximale du corps d'une requête

- **[OBLIGATOIRE]** Le corps d'une requête HTTP est limité à **1 Mio (1 048 576 octets)**. Au-delà, la réponse est un 413 envoyé avant le routage, le décodage des paramètres et tout contrôleur : rien n'est créé ni modifié.
- La limite est appliquée par le middleware Rack `RequestBodyLimit` (`lib/middleware/request_body_limit.rb`, constante `RequestBodyLimit::MAX_BYTES`), monté avant `Rack::MethodOverride`. Il refuse sans le lire un corps dont l'en-tête `Content-Length` dépasse la limite, et interrompt la lecture d'un corps envoyé en morceaux (chunked) dès qu'il la dépasse.
- Thruster, devant Puma dans le conteneur, applique la même valeur par `MAX_REQUEST_BODY` (`Dockerfile`) : le corps est refusé avant d'atteindre l'application. Les deux valeurs restent identiques.
- La valeur laisse de la marge à la plus grosse requête légitime, une édition de carte 100 × 100 de 10 000 changements (environ 0,5 Mio), et reste sous la limite de 4 Mio du décodeur de formulaires de Rack. Aucun envoi de fichier par l'utilisateur n'existe : pas d'exception à prévoir.

## Envoyer le jeton CSRF avec une mutation JSON

La protection CSRF est configurée une fois pour toutes dans `ApplicationController` (`protect_from_forgery with: :exception`) : une mutation (POST, PATCH, PUT, DELETE), en HTML comme en JSON, sans jeton valide de la session est rejetée en 422 et n'exécute rien. Aucun contrôleur ne la désactive ni ne l'affaiblit ; un test de la suite (`spec/security/csrf_guard_spec.rb`) échoue sinon.

Pour envoyer une mutation JSON depuis l'île React ou un contrôleur Stimulus :

- lire le jeton dans la balise `<meta name="csrf-token" content="...">` du `<head>` (générée par `csrf_meta_tags` dans le layout) ;
- le transmettre dans l'en-tête `X-CSRF-Token` de chaque requête, avec `Content-Type: application/json` ;
- ne jamais le copier dans le stockage local ni dans une variable globale : le relire dans la balise à chaque appel.

```js
const token = document.querySelector('meta[name="csrf-token"]').content
await fetch(url, {
  method: "PATCH",
  headers: { "Content-Type": "application/json", "X-CSRF-Token": token },
  body: JSON.stringify(payload)
})
```

## Jetons sans session authentifiée

Deux mécanismes de l'application donnent un accès sans compte connecté. Ils obéissent aux mêmes principes :
portée minimale, durée bornée, aucune élévation possible.

- **[OBLIGATOIRE]** Le **lien secret du mode TV** (voir [`vue-tv.md`](vue-tv.md)) est propre à une seule `Party`, en lecture seule, sans identité d'utilisateur, d'une durée de 12 h que seul le MJ peut prolonger. Il ne permet jamais d'émettre un événement de mutation sur le canal temps réel, et ne donne accès à aucune autre partie. Sa révocation, son expiration ou la fermeture de la partie l'invalident et déconnectent les écrans ; un lien invalide renvoie une réponse identique, sans révéler l'existence de la partie. Le secret n'est stocké que sous forme de condensat SHA-256 (index unique), il est comparé à temps constant, et il n'apparaît dans aucun journal (le slug de `/tv/…` est filtré dans le chemin et dans les paramètres journalisés, ainsi que le paramètre `tv_secret` du WebSocket). La base garantit un seul lien non révoqué par partie (index unique partiel).
- **[OBLIGATOIRE]** Une connexion temps réel identifiée par un lien TV (sans compte) ne peut s'abonner qu'à `TvChannel` : la classe de base des canaux refuse tout abonnement sans compte, et seul `TvChannel` lève cette garde. Un futur canal est donc réservé aux comptes par défaut.
- **[OBLIGATOIRE]** Avant la mise en production, les journaux de la couche hors application (proxy, répartiteur de charge, hébergeur) sont réglés pour ne pas conserver le secret : chemin `/tv/<date>-<nom>-<secret>` et requête `/cable?tv_secret=…` (masquer ou tronquer le chemin et la query string de ces deux routes). L'application filtre déjà ses propres journaux.
- **[OBLIGATOIRE]** Un **jeton de réponse de présence** contenu dans un e-mail de séance (voir [`planning-et-seances.md`](planning-et-seances.md)) est signé, à usage unique et à portée strictement limitée : il autorise uniquement l'enregistrement d'une réponse, pour une séance et un membre donnés. Il **n'ouvre aucune session**, ne donne accès à aucune autre ressource, et expire au plus tard à l'heure de la séance. Le jeton n'apparaît dans aucun journal de l'application : le segment de `/seances/reponse/<jeton>` est remplacé par `[FILTERED]` dans le chemin journalisé (même filtre que le slug de `/tv/…`), et les journaux de la couche hors application doivent le masquer de même.
- **[OBLIGATOIRE]** La consommation d'un jeton, quel qu'il soit, ne doit révéler ni l'existence d'autres parties, ni l'adresse e-mail ou l'identité des autres membres.
- **[OBLIGATOIRE]** Ces jetons ne sont jamais des identifiants devinables : ils sont signés ou tirés d'une source cryptographiquement sûre, et leur validation est à temps constant.

## Code de partie partageable

- **[OBLIGATOIRE]** Le **code de partie** est un code aléatoire (source cryptographiquement sûre), stocké en clair afin que le MJ seul puisse le réafficher. Il est filtré des journaux de l'application, et n'est jamais présent dans une projection destinée à un autre membre.
- **[OBLIGATOIRE]** Une partie n'a qu'un seul code actif à la fois ; il est révoqué à la fermeture de la partie.
- **[OBLIGATOIRE]** Le code se saisit uniquement en `POST`, jamais dans l'URL (ni chemin, ni query string).
- **[OBLIGATOIRE]** La réponse est uniforme : « code invalide » dans tous les cas d'échec (code inconnu, code révoqué, partie pleine, partie fermée), sans révéler l'existence de la partie.
- **[OBLIGATOIRE]** Les essais de saisie sont limités à 10 par 3 minutes, par adresse IP et par compte.
- **[OBLIGATOIRE]** Les invitations nominatives sont soumises à une limite de débit par compte.

## Confidentialité des coordonnées

- **[OBLIGATOIRE]** L'adresse e-mail d'un compte n'est jamais communiquée aux autres membres d'une partie, ni affichée dans l'interface, ni présente dans une réponse d'API reçue par un autre membre. Les membres d'une partie se reconnaissent par leur pseudo et leur identifiant lisible.
- **[OBLIGATOIRE]** Les e-mails de notification partent d'une adresse de service de la plateforme, sans exposer l'adresse de l'émetteur humain, et sans champ de réponse pointant vers lui.
- **[OBLIGATOIRE]** Les envois d'e-mails sont soumis à une limitation de débit par partie et par utilisateur, afin que la fonction de relance ne puisse pas servir d'outil de harcèlement ou d'envoi en masse.
