#include "backend.h"
#include <QtConcurrent/QtConcurrentRun>
#include <QDateTime>
#include <QTimeZone>
#include <cmath>

LocationBackend::LocationBackend(QObject *parent):QObject(parent) {
    connect(&m_watcher,&QFutureWatcher<Places::Result>::finished,this,[this] {
        auto r=m_watcher.result();
        m_searchActive=false;
        if(m_query!=m_activeQuery) {launchSearch();return;}
        m_results=r.items;
        m_searchMessage=!r.ok?QStringLiteral("Base de lieux indisponible ou incomplète. Les coordonnées manuelles restent possibles."):m_results.isEmpty()&&m_query.trimmed().size()>=2?QStringLiteral("Aucun lieu trouvé. Essaie un nom plus court ou un département."):QString();
        emit resultsChanged();emit searchingChanged();
    });
    m_deadline.setSingleShot(true);
    connect(&m_deadline,&QTimer::timeout,this,[this]{failLocation(QStringLiteral("Localisation indisponible dans le délai. Choisis une ville ou les coordonnées manuelles."));});
}
LocationBackend::~LocationBackend(){endLocation();}
void LocationBackend::search(const QString &query) {
    m_query=query.left(100);
    m_results.clear();m_searchMessage.clear();emit resultsChanged();
    if (!m_searchActive) launchSearch();
}
void LocationBackend::launchSearch() {
    m_activeQuery=m_query;
    if(m_query.trimmed().size()<2) {emit searchingChanged();return;}
    const auto world=m_world,france=m_france; const auto query=m_query;
    m_searchActive=true;
    m_watcher.setFuture(QtConcurrent::run([world,france,query]{return Places::search(world,france,query);}));
    emit searchingChanged();
}
void LocationBackend::locate() {
    if(m_locating) return;
    m_locating=true;emit locatingChanged();
    const QVariantMap params{{QStringLiteral("desktopId"),QStringLiteral("org.denamiel.meteo-location")}};
    m_source=QGeoPositionInfoSource::createSource(QStringLiteral("geoclue2"),params,this);
    if(!m_source) {failLocation(QStringLiteral("GeoClue est absent ou inaccessible. La recherche de ville fonctionne hors ligne."));return;}
    connect(m_source,&QGeoPositionInfoSource::errorOccurred,this,[this](QGeoPositionInfoSource::Error e) {
        if(e==QGeoPositionInfoSource::NoError) return;
        failLocation(e==QGeoPositionInfoSource::AccessError?QStringLiteral("Accès à la localisation refusé. Aucun réglage modifié."):QStringLiteral("Localisation indisponible. Choisis une ville ou saisis les coordonnées."));
    });
    connect(m_source,&QGeoPositionInfoSource::positionUpdated,this,[this](const QGeoPositionInfo &info) {
        if(!m_locating || !info.isValid()) return;
        const auto coord=info.coordinate();
        if(!coord.isValid()) return;
        // Reject stale fixes; the default service may return cached data.
        if(!info.timestamp().isValid() || qAbs(info.timestamp().msecsTo(QDateTime::currentDateTimeUtc()))>300000) return;
        const double lat=coord.latitude(),lon=coord.longitude();
        const double accuracy=info.hasAttribute(QGeoPositionInfo::HorizontalAccuracy)?info.attribute(QGeoPositionInfo::HorizontalAccuracy):-1.0;
        QVariantMap result{{QStringLiteral("name"),QStringLiteral("Position détectée")},{QStringLiteral("lat"),QString::number(lat,'f',3)},{QStringLiteral("lon"),QString::number(lon,'f',3)},{QStringLiteral("altitude"),0},{QStringLiteral("altitudeKnown"),false},{QStringLiteral("timeZone"),QString()},{QStringLiteral("accuracy"),accuracy}};
        // Do not infer city name from a low-precision fix. The user can name
        // a detected location or choose an exact municipality offline.
        endLocation();
        emit locationReady(result);
    });
    m_deadline.start(17000);
    m_source->requestUpdate(15000);
}
void LocationBackend::endLocation() {
    m_deadline.stop();
    if(m_source) {
        auto *source=m_source.data();m_source=nullptr;
        source->disconnect(this);source->stopUpdates();source->deleteLater();
    }
    if(m_locating){m_locating=false;emit locatingChanged();}
}
void LocationBackend::cancelLocation(){endLocation();}
void LocationBackend::failLocation(const QString &message){if(!m_locating)return;endLocation();emit locationFailed(message);}
QVariantMap LocationBackend::localParts(double ms,const QString &zone) const {
    if(!std::isfinite(ms)||std::abs(ms)>8.64e15) return {};
    QTimeZone tz(zone.toUtf8());if(!tz.isValid()) tz=QTimeZone::systemTimeZone();
    const auto local=QDateTime::fromMSecsSinceEpoch(static_cast<qint64>(ms),tz);
    if(!local.isValid()) return {};
    const auto date=local.date(); const auto time=local.time();
    return {{QStringLiteral("year"),date.year()},{QStringLiteral("month"),date.month()-1},{QStringLiteral("day"),date.day()},{QStringLiteral("weekday"),date.dayOfWeek()%7},{QStringLiteral("hour"),time.hour()},{QStringLiteral("minute"),time.minute()},{QStringLiteral("midnight"),static_cast<double>(date.startOfDay(tz).toMSecsSinceEpoch())}};
}
