#pragma once
#include <QVariant>
#include <QString>
#include <QUrl>

namespace Places {
struct Result { QVariantList items; bool ok = false; };
Result search(const QUrl &world, const QUrl &france, const QString &query);
QVariantMap nearest(const QUrl &world, const QUrl &france, double lat, double lon);
}
