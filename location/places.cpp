#include "places.h"
#include <QFile>
#include <QRegularExpression>
#include <QTimeZone>
#include <QVariantMap>
#include <QtMath>
#include <algorithm>
#include <limits>
#include <zlib.h>

namespace {
QString normalize(const QString &input) {
    QString text = input.normalized(QString::NormalizationForm_D).toCaseFolded();
    QString s;
    s.reserve(text.size());
    for (QChar ch : text) {
        if (ch.category() == QChar::Mark_NonSpacing || ch.category() == QChar::Mark_SpacingCombining || ch.category() == QChar::Mark_Enclosing) continue;
        if (ch.isLetterOrNumber()) s += ch;
        else s += QLatin1Char(' ');
    }
    return s.replace(QStringLiteral("œ"), QStringLiteral("oe")).replace(QStringLiteral("æ"), QStringLiteral("ae")).simplified();
}
struct Place {
    QString name, ascii, country, admin, zone, code;
    double lat, lon;
    int altitude;
    bool altitudeKnown;
    qint64 population;
    bool french;
    QVariantMap map() const {
        return {{QStringLiteral("name"),name},{QStringLiteral("label"),name + QStringLiteral(" — ") + (french ? admin + QStringLiteral(", France") : country + (admin.isEmpty() ? QString() : QStringLiteral(" · ") + admin))},
          {QStringLiteral("lat"),QString::number(lat,'f',4)},{QStringLiteral("lon"),QString::number(lon,'f',4)},{QStringLiteral("altitude"),altitude},{QStringLiteral("altitudeKnown"),altitudeKnown},{QStringLiteral("timeZone"),zone},{QStringLiteral("code"),code}};
    }
};
template<class Visitor> bool visit(const QUrl &path, bool france, Visitor visitor) {
    if (!path.isLocalFile()) return false;
    const QByteArray native = QFile::encodeName(path.toLocalFile());
    gzFile input = gzopen(native.constData(), "rb");
    if (!input) return false;
    char line[4096];
    int count=0;
    while(gzgets(input,line,sizeof(line))) {
        QByteArray bytes(line);
        if (!bytes.endsWith('\n')) { gzclose(input); return false; }
        auto f=QString::fromUtf8(bytes.chopped(1)).split(QLatin1Char('\t'));
        if (f.size() != (france?10:9)) continue;
        // The French national register replaces GeoNames FR entries, avoiding
        // duplicate homonyms from two sources. Overseas territories retain
        // GeoNames entries if not in the French departmental register.
        if (!france && (f[2]==QStringLiteral("FR") || f[2]==QStringLiteral("GP") || f[2]==QStringLiteral("MQ") || f[2]==QStringLiteral("GF") || f[2]==QStringLiteral("RE") || f[2]==QStringLiteral("YT"))) continue;
        bool a=false,b=false,c=false;
        double lat=f[4].toDouble(&a),lon=f[5].toDouble(&b);
        int alt=f[6].toInt(&c);
        if (!a || !b || !qIsFinite(lat)||!qIsFinite(lon)||qAbs(lat)>90||qAbs(lon)>180||f[0].isEmpty()) continue;
        visitor(Place{f[0],f[1],f[2],f[3],f[7],france?f[9]:QString(),lat,lon,(c&&alt>=-400&&alt<=9000)?alt:0,c&&alt>=-400&&alt<=9000,f[8].toLongLong(),france});
        ++count;
    }
    int err=Z_OK; gzerror(input,&err);
    const int closeCode=gzclose(input);
    return count>0 && (err==Z_OK || err==Z_STREAM_END) && closeCode==Z_OK;
}
struct Ranked { int rank; Place place; };
bool better(const Ranked &a,const Ranked &b) {
    if (a.rank!=b.rank) return a.rank<b.rank;
    if (a.place.french!=b.place.french) return a.place.french;
    if(a.place.population!=b.place.population) return a.place.population>b.place.population;
    return a.place.name<b.place.name;
}
double distance(double a,double b,double c,double d) {
    double x=qDegreesToRadians(c-a), y=qDegreesToRadians(d-b);
    double h=qPow(qSin(x/2),2)+qCos(qDegreesToRadians(a))*qCos(qDegreesToRadians(c))*qPow(qSin(y/2),2);
    return 12742.0*qAsin(qSqrt(qBound(0.,h,1.)));
}
}
Places::Result Places::search(const QUrl &world,const QUrl &france,const QString &query) {
    const QString q=normalize(query.left(100));
    if(q.size()<2) return {{},true};
    const auto terms=q.split(QLatin1Char(' '),Qt::SkipEmptyParts);
    QList<Ranked> top;
    auto match=[&](Place p) {
        const QString name=normalize(p.name), ascii=normalize(p.ascii);
        const QString area=normalize(p.admin+QLatin1Char(' ')+p.country+QLatin1Char(' ')+p.code+(p.french?QStringLiteral(" France"):QString()));
        // At least the first token should match the place name, except exact
        // INSEE code. Remaining terms can identify department or country.
        if(!name.contains(terms[0])&&!ascii.contains(terms[0])&&p.code!=q) return;
        const QString all=name+QLatin1Char(' ')+ascii+QLatin1Char(' ')+area;
        for(const auto &t:terms) if(!all.contains(t)) return;
        const int rank=(name==q||ascii==q||p.code==q)?0 : (name.startsWith(q)||ascii.startsWith(q))?1 : (name.startsWith(terms[0])||ascii.startsWith(terms[0]))?2:3;
        Ranked r{rank,std::move(p)};
        auto pos=std::lower_bound(top.begin(),top.end(),r,better);
        if(top.size()<30 || pos!=top.end()) {
            top.insert(pos,std::move(r)); if(top.size()>30) top.removeLast();
        }
    };
    bool a=visit(france,true,match),b=visit(world,false,match);
    QVariantList list;
    for(const auto &p:top) list.append(p.place.map());
    return {list,a&&b};
}
QVariantMap Places::nearest(const QUrl &world,const QUrl &france,double lat,double lon) {
    if(!qIsFinite(lat)||!qIsFinite(lon)||qAbs(lat)>90||qAbs(lon)>180) return {};
    double best=10.0;
    QVariantMap result;
    auto match=[&](const Place &p) {
        if(qAbs(p.lat-lat)>0.1) return;
        const double km=distance(lat,lon,p.lat,p.lon);
        if(km<best) { best=km;result=p.map(); }
    };
    bool a=visit(france,true,match),b=visit(world,false,match);
    if(!a||!b) return {};
    return result;
}
