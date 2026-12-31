# Mirivue Météo — projet de fiche KDE Store 0.2.0

**Brouillon de publication : ne pas mettre en ligne avant la décision de Pascal.** 
Archive candidate exacte : [run Fedora 52865524387](https://github.com/denamiel/Meteo-KDE/actions/runs/52865524387), artefact portable-validation 18288796830, fichier mirivue-meteo-portable.plasmoid, SHA-256 `3c85fbff8832ba648c017cec274489a05269f7896cd05c2fdc3b92411524287c`. Taille 189 709 octets. Source `2093c8f08dadea9bdc9da08d0c61bba6e3ac61ed`. Aucun module natif spécifique, binaire ou script d'installation dans l'archive. Licence MIT (code), prévisions et recherche CC BY 4.0, icônes météo Yr MIT, données IANA domaine public.

## Intitulé et catégorie

- Nom exact : **Mirivue Météo**
- Catégorie : **Plasma 6 Weather (ID 712)** sous Plasma 6 Extensions (705). Vérifié via [catalogue OCS public](https://api.kde-look.org/ocs/v1/content/categories) et [configuration KDE KNewStuff](https://github.com/KDE/plasma-workspace/blob/master/components/shellprivate/plasmoids.knsrc), qui cible Plasma 6 Extensions. Le filtre search=weather dans 712 renvoie actuellement des applets météo. Vérifier la découverte de Mirivue après publication, pas avant.
- Description courte EN : A clean weather widget for KDE Plasma 6 with configurable panel display and worldwide place search.
- Description courte FR : Un widget météo épuré pour KDE Plasma 6, avec recherche mondiale de lieux et affichage configurable dans la barre des tâches.
- Mots-clés naturels si champ disponible : weather, météo, forecast, Plasma, panel, temperature.
- Site : https://github.com/denamiel/Mirivue-Meteo
- Sources : https://github.com/denamiel/Meteo-KDE (branche candidate avant publication).

## English description

Mirivue Météo is a clean, lightweight weather widget for KDE Plasma. Add it to your desktop or panel and see the temperature and forecasts at a glance.

- Choose independently whether the weather icon, place name and temperature appear in the panel.
- Switch between daily and hourly forecasts, with pressure, humidity, wind and daylight duration.
- Search for places worldwide, or enter your own name, coordinates, elevation and time zone. System location is optional and available only if your desktop provides it.
- Choose the standard Plasma background, transparency or frosted glass (when supported).
- French and English interfaces follow the Plasma language, with English as fallback.

Free for non-commercial use. No account, API key or Home Assistant required. Internet access required for forecasts and place search. QtPositioning is optional; search and manual coordinates work without it. Tested with Plasma 6.6.7 and 6.8.4 in Ubuntu 26.04, Fedora 45 and Arch Linux test environments. Other versions are not yet independently verified.

Weather forecasts from MET Norway. Place search powered by Open-Meteo and GeoNames (CC BY 4.0). Sunrise and sunset are calculated for an unobstructed horizon. Time-zone transitions from the IANA Time Zone Database. Weather symbols by Yr (MIT).

## Description française

Mirivue Météo est un widget météo épuré et léger pour KDE Plasma. Sur le bureau ou dans la barre des tâches, retrouve tes prévisions d'un coup d'œil.

- Configure séparément l'icône météo, le nom du lieu et la température dans la barre des tâches.
- Prévisions quotidiennes et horaires, pression, humidité, vent, durée du jour et horaires du soleil.
- Recherche un lieu dans le monde entier ou renseigne son nom, ses coordonnées, son altitude et son fuseau horaire. La localisation système est facultative.
- Fond Plasma, transparent ou verre dépoli selon les possibilités du bureau.
- Interface française et anglaise, automatiquement selon la langue de Plasma.

Gratuit pour un usage non commercial. Aucun compte, clé d'API ou Home Assistant nécessaire. Connexion Internet requise pour les prévisions et la recherche de lieux. QtPositioning est facultatif. Testé avec Plasma 6.6.7 et 6.8.4 dans des environnements de qualification Ubuntu 26.04, Fedora 45 et Arch Linux. Les autres versions n'ont pas encore été vérifiées indépendamment.

Prévisions MET Norway ; recherche Open-Meteo et GeoNames (CC BY 4.0) ; fuseaux IANA ; icônes Yr (MIT). Les heures du soleil sont calculées sans tenir compte du relief.

## Confidentialité / privacy

FR : aucune inscription, publicité, analyse d'audience intégrée ni suivi permanent. Les recherches sont effectuées uniquement après une demande explicite ; le texte recherché est transmis par HTTPS à Open-Meteo, qui reçoit aussi l'adresse IP de la connexion. Les prévisions transmettent à MET Norway les coordonnées et, si définie, l'altitude choisies ; le fournisseur reçoit l'adresse IP de la connexion et l'identifiant de l'application. Les paramètres et le cache des prévisions (jusqu'à huit lieux) restent stockés localement. Les résultats des recherches sont gardés temporairement en mémoire. La localisation du système n'est demandée qu'en actionnant le bouton ; les services système peuvent avoir leur propre politique. Vérifier les coordonnées avant d'enregistrer un lieu détecté. Un fuseau horaire inconnu utilise celui du système ; mettre régulièrement le widget à jour pour les données IANA.

EN: No sign-up, in-app advertising, analytics or continuous location tracking. Explicit place searches send the search text over HTTPS to Open-Meteo, which also receives the connection IP address. MET Norway receives the configured coordinates and optional elevation, connection IP address and app identifier for forecast requests. Settings and a bounded forecast cache remain on the device; search results are cached temporarily in memory. System geolocation is requested only when explicitly selected and may be subject to the system provider's privacy policy. Review detected coordinates before saving. Unknown time zones fall back to the computer time zone; update the widget for revised IANA rules.

- https://open-meteo.com/en/terms
- https://docs.api.met.no/doc/TermsOfService.html
- https://creativecommons.org/licenses/by/4.0/
- https://www.iana.org/time-zones/tz-link

## Migration pour utilisateurs RPM existants

La version Store conserve l'identifiant `org.denamiel.meteo`. Un essai avec le vrai RPM RC13 signé dans une session Plasma Wayland jetable a confirmé que l'installation locale de l'archive masque le paquet système après redémarrage de Plasma ; deux instances, leurs identifiants et douze réglages (lieu, coordonnées, altitude, détection altitude, fuseau, fond, intensité, décimales et trois choix panneau) sont restés identiques. Désinstallation locale et nouveau redémarrage : reprise du RPM, sans modification de ses fichiers. [Qualification exacte 0.2.0](https://github.com/denamiel/Meteo-KDE/actions/runs/52873547704).

Ne pas désinstaller le RPM ni supprimer les widgets avant la migration. Ne pas ajouter de deuxième widget si les instances existent déjà. Sauvegarder la configuration Plasma avant changement. Une copie utilisateur masque les mises à jour du RPM jusqu'à sa suppression ; choisir à terme un seul circuit de mise à jour. La procédure graphique KNewStuff n'est pas encore testée avec la fiche réelle ; ne pas prétendre avoir vérifié l'installation depuis le Store avant publication.

Retour arrière technique (avec RPM toujours présent) : supprimer uniquement la copie utilisateur via `kpackagetool6 --type Plasma/Applet -r org.denamiel.meteo` sans sudo, puis se déconnecter et reconnecter à Plasma. Contrôler au préalable la présence d'une copie dans `~/.local/share/plasma/plasmoids/org.denamiel.meteo`. Ne pas supprimer l'applet du panneau ni les fichiers de configuration. Ne pas utiliser cette commande si la copie utilisateur n'est pas présente.

## Changelog 0.2.0

Première édition portable pour KDE Store, sans module C++ externe : recherche mondiale en ligne, coordonnées et altitude éditables, fuseaux embarqués IANA 2026e, français/anglais, conservation des affichages du panneau, du cache et des réglages. Le RPM RC13 reste inchangé. Pas de changement à Mirivue Météo Windows.

## Avant mise en ligne

- **Qualification du même fichier 0.2.0 réussie** : Fedora 45 Plasma 6.8.4, Arch Linux Plasma 6.8.4, Ubuntu 26.04 Plasma 6.6.7. [Fedora](https://github.com/denamiel/Meteo-KDE/actions/runs/52865524387), [Arch et Ubuntu](https://github.com/denamiel/Meteo-KDE/actions/runs/52873540743). Installation/désinstallation, vérification SHA-256, deux langues, quatre tailles, sept combinaisons de panneau, rendu verre dépoli et repli logiciel ont passé les tests. Les composants KDE sont réels dans des conteneurs GitHub Actions ; cela ne signifie pas que chaque distribution ou version de Plasma a été testée intégralement.
- QtPositioning réel et service système indisponible validés, module réellement chargé (`source.valid=true`), repli explicite sans blocage, recherche EN six requêtes, 3 MET, [CI 52873625291](https://github.com/denamiel/Meteo-KDE/actions/runs/52873625291). Quatre captures stables réelles FR/EN quotidiennes et horaires examinées (données d'illustration Conflans, 520 × 530, [CI 52881452331](https://github.com/denamiel/Meteo-KDE/actions/runs/52881452331), artefact 18295761182, SHA-256 du ZIP `d6ab3b3b5d100d6ecab793423484643438e5d2319d548cffa49dfab0a6433ec8`). Les commandes de test du visualiseur ont été masquées par son propre bouton, sans retouche de l'image ni changement de l'archive. Utiliser `en-daily.png`, `fr-daily.png`, `en-hourly.png`, `fr-hourly.png` pour la galerie, signaler qu'il s'agit de prévisions de démonstration.
- Catégorie et licence préparées ; lors de la publication vérifier les champs réels du formulaire KDE Store. Utiliser le compte éditeur denamiel déjà actif, sans créer de nouveau compte.
- Présenter à Pascal la version, les résultats et le lien vers la fiche préparée, demander sa décision de publication.
- Après accord, publier l'archive exacte, vérifier téléchargement et SHA-256, puis recherche web et KNewStuff par Mirivue, météo et weather. Ne pas promettre un classement ni une indexation immédiate.
