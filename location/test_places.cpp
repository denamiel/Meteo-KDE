#include "backend.h"
#include "places.h"
#include <QTest>
#include <QDir>
#include <QDateTime>
#include <QElapsedTimer>

static QUrl world, france;
class TestPlaces : public QObject {
    Q_OBJECT
private slots:
    void albertville() {
        auto r=Places::search(world,france,QStringLiteral("Albertville"));
        QVERIFY(r.ok);
        QVERIFY(r.items.size()>=3);
        auto a=r.items.first().toMap();
        QCOMPARE(a["name"].toString(),QStringLiteral("Albertville"));
        QVERIFY(a["label"].toString().contains(QStringLiteral("Savoie (73)")));
        QCOMPARE(a["timeZone"].toString(),QStringLiteral("Europe/Paris"));
        QVERIFY(!a["altitudeKnown"].toBool());
        QCOMPARE(Places::search(world,france,QStringLiteral("Albertville 73")).items.size(),1);
    }
    void homonyms() {
        auto r=Places::search(world,france,QStringLiteral("Saint Aubin"));
        QVERIFY(r.ok); QVERIFY(r.items.size()>4);
        auto r2=Places::search(world,france,QStringLiteral("Saint Aubin 91"));
        QVERIFY(r2.ok); QVERIFY(!r2.items.isEmpty());
        QVERIFY(r2.items.first().toMap()["label"].toString().contains(QStringLiteral("91")));
        auto r3=Places::search(world,france,QStringLiteral("L Abergement Clemenciat"));
        QVERIFY(r3.ok); QVERIFY(!r3.items.isEmpty());
        QCOMPARE(r3.items.first().toMap()["name"].toString(),QStringLiteral("L'Abergement-Clémenciat"));
        auto r4=Places::search(world,france,QStringLiteral("Saint Denis Reunion"));
        QVERIFY(r4.ok); QVERIFY(!r4.items.isEmpty());
        QCOMPARE(r4.items.first().toMap()["timeZone"].toString(),QStringLiteral("Indian/Reunion"));
    }
    void smallerTown() {
        auto r=Places::search(world,france,QStringLiteral("Rochefourchat"));
        QVERIFY(r.ok); QVERIFY(!r.items.isEmpty());
        QCOMPARE(r.items.first().toMap()["name"].toString(),QStringLiteral("Rochefourchat"));
    }
    void validation() {
        QVERIFY(Places::search(world,france,QString()).items.isEmpty());
        QVERIFY(Places::search(world,france,QStringLiteral("x")).items.isEmpty());
        QVERIFY(Places::search(world,france,QStringLiteral("xxxxxxxxxxxxxx")).items.isEmpty());
        QVERIFY(!Places::search(QUrl::fromLocalFile("/no-such-location-data"),france,QStringLiteral("Albertville")).ok);
        QVERIFY(Places::search(world,france,QStringLiteral("saint")).items.size()<=30);
    }
    void asynchronousSearch() {
        LocationBackend backend;
        backend.setWorld(world); backend.setFrance(france);
        QVERIFY(!backend.locating()); // construction never requests position
        backend.search(QStringLiteral("Albertville"));
        backend.search(QStringLiteral("Rochefourchat"));
        QTRY_VERIFY_WITH_TIMEOUT(!backend.searching(),15000);
        QVERIFY(!backend.results().isEmpty());
        QCOMPARE(backend.results().first().toMap()["name"].toString(),QStringLiteral("Rochefourchat"));
        backend.search(QStringLiteral("Saint"));
        backend.search(QString());
        QTRY_VERIFY_WITH_TIMEOUT(!backend.searching(),15000);
        QVERIFY(backend.results().isEmpty());
        QVERIFY(!backend.locating());
        backend.cancelLocation();
    }
    void clocks() {
        LocationBackend backend;
        const double ms=QDateTime::fromString(QStringLiteral("2026-12-29T23:30:00Z"),Qt::ISODate).toMSecsSinceEpoch();
        auto paris=backend.localParts(ms,QStringLiteral("Europe/Paris"));
        auto reunion=backend.localParts(ms,QStringLiteral("Indian/Reunion"));
        auto newyork=backend.localParts(ms,QStringLiteral("America/New_York"));
        QCOMPARE(paris["day"].toInt(),30); QCOMPARE(paris["hour"].toInt(),0);
        QCOMPARE(reunion["hour"].toInt(),3);
        QCOMPARE(newyork["day"].toInt(),29); QCOMPARE(newyork["hour"].toInt(),18);
        QVERIFY(!backend.localParts(ms,QStringLiteral("invalid-zone")).isEmpty());
        const double dst=QDateTime::fromString(QStringLiteral("2026-03-29T01:30:00Z"),Qt::ISODate).toMSecsSinceEpoch();
        QCOMPARE(backend.localParts(dst,QStringLiteral("Europe/Paris"))["hour"].toInt(),3);
    }
};
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    if(argc!=2) return 2;
    QDir dir(QString::fromLocal8Bit(argv[1])); world=QUrl::fromLocalFile(dir.absoluteFilePath("places.tsv.gz")); france=QUrl::fromLocalFile(dir.absoluteFilePath("communes-fr.tsv.gz"));
    TestPlaces test;return QTest::qExec(&test,1,argv);
}
#include "test_places.moc"
