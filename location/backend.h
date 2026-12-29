#pragma once
#include "places.h"
#include <QObject>
#include <QFutureWatcher>
#include <QGeoPositionInfoSource>
#include <QTimer>
#include <QPointer>

class LocationBackend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QUrl world READ world WRITE setWorld)
    Q_PROPERTY(QUrl france READ france WRITE setFrance)
    Q_PROPERTY(bool searching READ searching NOTIFY searchingChanged)
    Q_PROPERTY(bool locating READ locating NOTIFY locatingChanged)
    Q_PROPERTY(QVariantList results READ results NOTIFY resultsChanged)
    Q_PROPERTY(QString searchMessage READ searchMessage NOTIFY resultsChanged)
public:
    explicit LocationBackend(QObject *parent=nullptr);
    ~LocationBackend() override;
    QUrl world() const { return m_world; }
    QUrl france() const {return m_france; }
    void setWorld(const QUrl &v){m_world=v;}
    void setFrance(const QUrl &v){m_france=v;}
    bool searching() const {return m_searchActive;}
    bool locating() const {return m_locating;}
    QVariantList results() const {return m_results;}
    QString searchMessage() const {return m_searchMessage;}
    Q_INVOKABLE void search(const QString &query);
    Q_INVOKABLE void locate();
    Q_INVOKABLE void cancelLocation();
    Q_INVOKABLE QVariantMap localParts(double ms, const QString &zone) const;
signals:
    void searchingChanged();
    void locatingChanged();
    void resultsChanged();
    void locationReady(QVariantMap position);
    void locationFailed(QString message);
private:
    void launchSearch();
    void endLocation();
    void failLocation(const QString &message);
    QUrl m_world,m_france;
    QFutureWatcher<Places::Result> m_watcher;
    QString m_query,m_activeQuery,m_searchMessage;
    QVariantList m_results;
    bool m_locating=false;
    bool m_searchActive=false;
    QPointer<QGeoPositionInfoSource> m_source;
    QTimer m_deadline;
};
