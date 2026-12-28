# Météo Windows — prototype portable 0.1.0

Portage indépendant du widget Météo KDE, en C# / WPF natif, pour Windows 11 x64 (22H2 ou ultérieur recommandé pour le matériau acrylique). Pas de service, de modification de la configuration Windows, d'administration, de module navigateur, ni de géolocalisation automatique.

Extraire le ZIP et lancer `MeteoWindows.exe` si la politique de sécurité du poste l'autorise. L'exécutable autonome inclut .NET ; il n'est pas signé Authenticode. Ne pas contourner SmartScreen ou les restrictions de l'organisation. Si nécessaire, demander au service informatique de valider la source et le fichier. Les réglages et le dernier bulletin sont conservés dans le dossier utilisateur local `%LOCALAPPDATA%\MeteoWindows`, pas dans le système.

Le clic droit dans le widget ou l'icône de la zone de notification donne accès à Configurer, Actualiser et Quitter. Faire glisser le panneau pour le déplacer. Largeur, détails, décimales, titre, durée du jour, prévisions et trois modes de fond sont configurables. Par défaut, le panneau n'est pas toujours au premier plan ; l'option correspondante est facultative. Ce panneau indépendant n'est pas une extension d'Explorer, donc ne modifie pas le shell et peut être masqué par les fenêtres ou par Afficher le bureau. L'icône de notification permet de le rappeler.

Le fond verre dépoli utilise le matériau Desktop Acrylic fourni par DWM (`DWMWA_SYSTEMBACKDROP_TYPE` = transient window). Windows gère le flou, et le curseur module la teinte, pas le rayon de flou. Repli sur fond opaque lisible si indisponible ; respect du contraste élevé. Le rendu peut varier selon le thème et le réglage de transparence du système.

MET Norway : https://api.met.no/weatherapi/locationforecast/2.0/documentation ; données sous CC BY 4.0/NLOD 2.0 (https://api.met.no/doc/License). Les extrema quotidiens sont agrégés localement ; ceux du jour ne couvrent que les données disponibles ; la durée du jour est calculée selon l'approximation NOAA, horizon dégagé. Les icônes météo issues de metno/weathericons sont sous licence MIT (voir licences). Le lieu par défaut est le centre approximatif d'Albertville (45,68/6,39/340). Seule la localisation configurée est envoyée au fournisseur via HTTPS. Cache local, Expires, If-Modified-Since, délai de réessai, pas de requête avant expiration même sur clic.

## Qualification

Tests du modèle et du client météo avec réponses simulées (sans connexion), compilation .NET, lancement WPF et contrôle des dispositions/paramètres, contrôle du ZIP, SHA-256. Le rendu DWM réel doit être vérifié sur Windows 11, le runner CI pouvant ne pas offrir les mêmes fonctions graphiques.
