#include "backend.h"
#include <QQmlExtensionPlugin>
#include <qqml.h>
class MeteoLocationPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override { qmlRegisterType<LocationBackend>(uri,1,0,"LocationBackend"); }
};
#include "plugin.moc"
