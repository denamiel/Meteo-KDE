# Politique de confidentialité — Mirivue Météo

Mirivue Météo est un widget de bureau libre (licence MIT). Il ne demande ni compte dans l'application, ni géolocalisation automatique. Il ne contient pas de publicité, de télémétrie ou de suivi d'utilisation.

Pour obtenir les prévisions, l'application envoie au service météorologique MET Norway, par HTTPS, uniquement les coordonnées géographiques (latitude, longitude, altitude) configurées, ainsi que les métadonnées techniques d'une requête HTTP (dont l'adresse IP et l'identifiant de l'application). Le service traite ces informations selon sa [politique de confidentialité](https://www.met.no/en/About-us/privacy). Le nom du lieu choisi n'est pas transmis. Les prévisions sont mises en cache localement pour limiter les requêtes.

Les réglages, la position du widget et le dernier bulletin sont conservés dans le stockage local de l'utilisateur. Le verre dépoli lit le papier peint Windows via l'API système IDesktopWallpaper et calcule le flou localement. Aucune capture d'écran, aucune lecture des autres fenêtres, aucun envoi de l'image du papier peint.

L'application ne modifie pas les protections de Windows, ne requiert pas de droits administrateur et ne démarre pas automatiquement sauf activation volontaire de la fonction de démarrage par l'utilisateur dans Windows. La distribution par Microsoft Store relève également des conditions et de la politique de confidentialité de Microsoft.

La désinstallation depuis les paramètres de Windows supprime le paquet et ses données privées. La version portable, si elle existe, reste indépendante : elle peut être supprimée manuellement après avoir fermé le widget, et ses données sont dans `%LOCALAPPDATA%\MeteoWindows`.

Pour une question ou un signalement : [dépôt Météo KDE / Windows](https://github.com/denamiel/Meteo-KDE/issues). Ne publie pas d'informations personnelles dans un ticket.
