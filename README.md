# Mirivue Météo — prototype portable KDE Store

Branche expérimentale : la version RC13 Fedora reste inchangée. Ne pas utiliser cette branche sur un poste quotidien. Voir [cahier de qualification](docs/KDE-STORE.md).

Le plasmoïde utilise le service de recherche de lieux Open-Meteo (non commercial) sur demande explicite, et MET Norway pour les prévisions. Le nom, les coordonnées, le fuseau et l'altitude restent modifiables localement. Pas de catalogue mondial ni module C++ requis à l'exécution. Le fichier ZoneData.js est créé par le workflow de qualification avant la construction de l'archive ; aucune installation ni téléchargement supplémentaire au lancement. Géolocalisation QtPositioning facultative.

Les données Open-Meteo proviennent de GeoNames (CC BY 4.0). Prévisions MET Norway (CC BY 4.0/NLOD 2.0), icônes MIT metno/weathericons. Les licences du catalogue historique restent dans le dépôt, sans que le catalogue soit nécessaire dans l'archive portable. Les conditions de redistribution, l'attribution IANA et les essais multidistributions restent à valider avant publication.

## Langues
Français et anglais dans le même widget, sélection automatique par Plasma (Ki18n, catalogue `po/fr.po`). Le nom **Mirivue Météo** est conservé. Les nombres suivent les paramètres régionaux de l’ordinateur ; les noms de lieux choisis restent inchangés.
