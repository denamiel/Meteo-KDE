# Préparation Microsoft Store — Météo Windows

Le format MSIX garde la fenêtre WPF et son moteur ; aucune installation ni modification de la version portable. La variante Store cible Windows 11 x64 et requiert seulement le réseau pour MET Norway et l'exécution bureau normale (capacité `runFullTrust`, sans élévation). Le démarrage natif est déclaré désactivé : l'utilisateur choisit de l'activer dans Paramètres > Applications > Démarrage après installation.

La première ouverture importe, si accessible, les préférences du widget portable sans modifier l'original. Les paramètres du Store sont ensuite conservés dans LocalState. Quitter et désactiver l'ancien raccourci de démarrage avant de lancer la version Store pour éviter les doubles instances. Pas de suppression automatique de l'ancienne version.

## Qualification et publication séparées

- La CI utilise une identité fictive et un certificat de développement éphémère, uniquement sur le runner Windows jetable. Ce paquet n'est pas destiné à un poste utilisateur.
- Pour fabriquer un paquet de soumission, utiliser l'identité exacte de l'application réservée dans Partner Center : Name, Publisher et PublisherDisplayName. La version MSIX a quatre composantes ; la dernière vaut zéro. Ne jamais réutiliser l'identité fictive pour le Store.
- Microsoft signe le paquet après certification. Choisir la diffusion privée (groupe du compte Microsoft du testeur), prix gratuit, Windows 11. Le compte développeur et l'acceptation des conditions doivent être validés par le propriétaire.
- Prévoir une fiche en français, les captures du widget, la politique de confidentialité hébergée avec une URL HTTPS stable, et justifier `runFullTrust` : application WPF de bureau classique avec fenêtre outil, icône de notification, accès en lecture au papier peint et prévisions HTTPS ; pas de service ni d'élévation.
- Tester l'installation du paquet sur Windows, puis vérifier les exigences de certification avant soumission. La validation de CI n'est pas la certification Microsoft.
