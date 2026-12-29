# Mirivue Météo

Plasmoïde autonome pour Plasma 6, inspiré de la disposition épurée d’une carte météo Home Assistant. Il ne communique pas avec Home Assistant, ne nécessite aucun jeton et n'utilise pas de WebView.

- Icônes météo colorées du fournisseur et pictogrammes originaux pour la pression, l’humidité et le vent. Affichage des décimales au choix ; durée théorique du jour pour aujourd’hui et les prévisions quotidiennes, avec heures de lever et coucher pour le jour actuel, calculées sur place à partir de la latitude et de la longitude (horizon dégagé, sans tenir compte des montagnes ; [formules NOAA](https://www.gml.noaa.gov/grad/solcalc/solareqns.PDF)).
- Six jours de prévisions (maximum et minimum disponibles ; aujourd’hui, uniquement les données restantes du modèle, précisées dans une infobulle) ou six échéances horaires. Les jours et heures suivent le fuseau horaire de l’ordinateur.
- Les valeurs sont des **prévisions MET Norway**, pas des mesures de station locale. L'altitude aide le modèle à corriger la température ; la précision en montagne est limitée.
- Bureau ou panneau Plasma ; fond standard ou transparent. Sur le bureau, option verre dépoli avec intensité réglable et pourcentage visible : seul le papier peint local est échantillonné dans la scène Qt Quick, sans capture d’écran ni modification du thème. En cas d’indisponibilité du rendu ou du papier peint, retour automatique au fond Plasma. Titre, détails et prévisions peuvent être masqués séparément.
- La localisation est saisie manuellement : seules les coordonnées et l’altitude configurées sont envoyées à `api.met.no` via HTTPS. Pas de géolocalisation automatique.
- Cache SQLite partagé, respect d’`Expires`, requête conditionnelle `If-Modified-Since`, temporisation des erreurs et absence de rafale de requêtes. En cas d’indisponibilité, indication explicite des dernières prévisions disponibles. Aucune actualisation avant la fin de la validité du cache, même sur clic.

## Installation sur Fedora 45

```sh
sudo dnf copr enable pdenams/Meteo-KDE
sudo dnf install --refresh meteo-kde
```

Les mises à jour sont ensuite distribuées par DNF.

## Installation locale (Plasma 6)

```sh
kpackagetool6 --type Plasma/Applet --install meteo-kde.plasmoid
```

Puis **Ajouter des composants graphiques → Mirivue Météo**. Les mises à jour d’une archive se font avec `kpackagetool6 --type Plasma/Applet --upgrade meteo-kde.plasmoid`.

Le lieu et les coordonnées se règlent dans « Configurer Mirivue Météo ». Pour Albertville, le centre approximatif est 45,68° N / 6,39° E, altitude 340 m. Pour des prévisions dans un autre fuseau, les heures restent celles du système.

## Sources et licences

Le crédit et la licence sont accessibles depuis les paramètres du widget. Les prévisions sont fournies par [MET Norway](https://api.met.no/weatherapi/locationforecast/2.0/documentation), selon la [politique de licence et d’attribution](https://api.met.no/doc/License) (CC BY 4.0/NLOD 2.0). Les icônes météo MIT sont issues de [metno/weathericons](https://github.com/metno/weathericons/tree/89e3173756248b4696b9b10677b66c4ef435db53/weather/svg) ; licence et attribution incluses. Le code est indépendant de Home Assistant ; aucun logo ni code de celui-ci n'est intégré.

## Tests

`node tests/test_weather.js` qualifie le modèle, les coordonnées, le cache (échéances et temporisation), les valeurs, l’agrégation des prévisions et la sécurité des noms de symboles. Le chargement réel Plasma 6 fait l’objet d’un essai séparé avec prévisions fictives.
