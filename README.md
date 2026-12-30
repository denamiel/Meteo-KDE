# Mirivue Météo

Plasmoïde autonome pour Plasma 6, inspiré de la disposition épurée d’une carte météo Home Assistant. Il ne communique pas avec Home Assistant, ne nécessite aucun jeton et n'utilise pas de WebView.

- Icônes météo colorées du fournisseur et pictogrammes originaux pour la pression, l’humidité et le vent. Affichage des décimales au choix ; durée théorique du jour pour aujourd’hui et les prévisions quotidiennes, avec heures de lever et coucher pour le jour actuel, calculées sur place à partir de la latitude et de la longitude (horizon dégagé, sans tenir compte des montagnes ; [formules NOAA](https://www.gml.noaa.gov/grad/solcalc/solareqns.PDF)).
- Six jours de prévisions (maximum et minimum disponibles ; aujourd’hui, uniquement les données restantes du modèle, précisées dans une infobulle) ou six échéances horaires. Les jours et heures suivent le fuseau du lieu choisi, ou celui de l’ordinateur par défaut.
- Les valeurs sont des **prévisions MET Norway**, pas des mesures de station locale. L'altitude aide le modèle à corriger la température ; la précision en montagne est limitée.
- Bureau ou panneau Plasma ; fond standard ou transparent. Sur le bureau, option verre dépoli avec intensité réglable et pourcentage visible : seul le papier peint local est échantillonné dans la scène Qt Quick, sans capture d’écran ni modification du thème. En cas d’indisponibilité du rendu ou du papier peint, retour automatique au fond Plasma. Titre, détails et prévisions peuvent être masqués séparément.
- Recherche hors ligne, géolocalisation facultative sur demande ou saisie manuelle. Seules les coordonnées et l’altitude configurées sont envoyées à `api.met.no` via HTTPS.
- Cache SQLite partagé, respect d’`Expires`, requête conditionnelle `If-Modified-Since`, temporisation des erreurs et absence de rafale de requêtes. En cas d’indisponibilité, indication explicite des dernières prévisions disponibles. Aucune actualisation avant la fin de la validité du cache, même sur clic.

## Installation sur Fedora 45

```sh
sudo dnf copr enable pdenams/Meteo-KDE
sudo dnf install --refresh meteo-kde
```

Les mises à jour sont ensuite distribuées par DNF.

## Installation locale (Plasma 6)

Le code est commun aux distributions Plasma 6, mais depuis RC11 la recherche exige le module C++ Qt 6 `org.denamiel.meteolocation` compilé et installé dans les imports QML de la distribution. Le catalogue doit également être assemblé par `tools/assemble-places.py` (appelé par CMake). Le RPM Fedora 45 contient ces éléments ; une archive du plasmoïde seule ne suffit plus à l'installation complète. Les autres distributions ne disposent pas encore de paquet qualifié.

Après installation du module natif compatible :

```sh
kpackagetool6 --type Plasma/Applet --install meteo-kde.plasmoid
```

Puis **Ajouter des composants graphiques → Mirivue Météo**. Les mises à jour d’une archive se font avec `kpackagetool6 --type Plasma/Applet --upgrade meteo-kde.plasmoid`.

Le lieu et les coordonnées se règlent dans « Configurer Mirivue Météo ». Pour Albertville, le centre approximatif est 45,68° N / 6,39° E, altitude 340 m. Pour des prévisions dans un autre fuseau, le fuseau du lieu sélectionné est utilisé.

## Sources et licences

Le crédit et la licence sont accessibles depuis les paramètres du widget. Les prévisions sont fournies par [MET Norway](https://api.met.no/weatherapi/locationforecast/2.0/documentation), selon la [politique de licence et d’attribution](https://api.met.no/doc/License) (CC BY 4.0/NLOD 2.0). Les icônes météo MIT sont issues de [metno/weathericons](https://github.com/metno/weathericons/tree/89e3173756248b4696b9b10677b66c4ef435db53/weather/svg) ; licence et attribution incluses. Le code est indépendant de Home Assistant ; aucun logo ni code de celui-ci n'est intégré.

## Tests

`node tests/test_weather.js` qualifie le modèle, les coordonnées, le cache (échéances et temporisation), les valeurs, l’agrégation des prévisions et la sécurité des noms de symboles. Le chargement réel Plasma 6 fait l’objet d’un essai séparé avec prévisions fictives.

### Choisir un lieu

La recherche est locale : Un catalogue commun aux éditions Windows et KDE contient **308 278 lieux** : 222 646 lieux internationaux GeoNames, 34 969 communes officielles (API Géo) et 50 663 localités, quartiers et hameaux français (GeoNames), métropole et outre-mer. Les résultats indiquent le département et, pour les quartiers lorsque connue, la commune de rattachement. Recherche insensible aux accents, classement des correspondances exactes puis population ; les homonymes affichent leur département ou code pays/région. Sélectionner une proposition et appliquer les réglages. La commune française utilise son centre géographique approximatif ; l'altitude peut être calculée automatiquement par MET Norway. Le fuseau du lieu est utilisé pour les prévisions et le soleil, sinon celui de l'ordinateur. Les réglages existants et l'entrée manuelle sont conservés. « Me localiser » sollicite GeoClue seulement sur demande, avec délai limité, sans suivi en arrière-plan ; le service du système peut recourir au réseau selon sa configuration. En cas d’indisponibilité/refus, utiliser la recherche locale ou les coordonnées. Précision variable ; vérifier puis appliquer. Aucune requête météo pour la nouvelle position avant application.

Sources et licences : `package/contents/locations/LICENSE-GEONAMES.txt`, `LICENSE-COMMUNES.txt`.

La base commune, issue du MSIX Windows 0.1.6 construit le 29 décembre 2026 ([run 52546297588](https://github.com/denamiel/Meteo-KDE/actions/runs/52546297588)), est archivée en dix segments dans `location-data/world/` et vérifiée par SHA-256 (`350a1f5bae71a849ecabbdaee7358ba2b0d4478071ccd0a84b3165795a2991f4`). `tools/assemble-places.py` assemble exactement le même fichier que Windows, sans télécharger de données lors de la construction RPM. Les futures éditions doivent épingler le même instantané et le mettre à jour ensemble. Le module natif Qt 6 rend la recherche asynchrone et n’utilise pas d’API de recherche en ligne.

### Affichage dans le panneau Plasma

Le plasmoïde placé directement dans une barre des tâches horizontale affiche par défaut l’icône météo, le nom du lieu et la température. Dans ses paramètres, section **Barre des tâches**, sélectionnez indépendamment les trois informations ; au moins une reste affichée. Les réglages de la carte détaillée (sur le bureau ou dans la fenêtre contextuelle) sont indépendants. L’option Décimales s’applique également à la température du panneau. Un panneau vertical dispose les informations en pile, avec un nom éventuellement abrégé selon la largeur. Dans une zone de notification qui impose une taille d’icône fixe, privilégiez l’ajout direct au panneau pour afficher le texte.
