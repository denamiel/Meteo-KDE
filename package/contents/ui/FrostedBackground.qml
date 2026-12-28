import QtQuick
import QtQuick.Window
import QtQuick.Effects

// Only sample the wallpaper Item provided by Plasma. Never capture the screen.
Item {
    id: glass
    property Item wallpaper: null
    property bool requested: false
    property real strength: 0.65
    property color tintColor: Qt.rgba(0.1, 0.1, 0.1, 0.55)
    readonly property bool graphicsAvailable: GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown
    readonly property bool ready: requested && graphicsAvailable && validRegion
    property bool validRegion: false
    property rect sampleRegion: Qt.rect(0,0,1,1)

    function locate() {
        var w=wallpaper
        if (!requested || !graphicsAvailable || !w || !visible || width < 1 || height < 1 ||
            !glass.Window.window || w.Window.window !== glass.Window.window) {
            validRegion=false; return
        }
        // Avoid recursive sampling if a wallpaper plugin exposes an unexpected item.
        for (var p=glass; p; p=p.parent) {
            if (p===w) { validRegion=false; return }
        }
        for (var q=w; q; q=q.parent) {
            if (q===glass) { validRegion=false; return }
        }
        var a=mapToItem(w,0,0)
        var b=mapToItem(w,width,height)
        if (!isFinite(a.x+a.y+b.x+b.y) || b.x<=a.x || b.y<=a.y ||
            a.x < -1 || a.y < -1 || b.x > w.width+1 || b.y > w.height+1) {
            validRegion=false; return
        }
        var r=Qt.rect(Math.max(0,a.x),Math.max(0,a.y),Math.min(w.width,b.x)-Math.max(0,a.x),Math.min(w.height,b.y)-Math.max(0,a.y))
        if (r.width<=0 || r.height<=0) { validRegion=false; return }
        if (r.x!==sampleRegion.x || r.y!==sampleRegion.y || r.width!==sampleRegion.width || r.height!==sampleRegion.height)
            sampleRegion=r
        validRegion=true
    }
    onRequestedChanged: locate()
    onWallpaperChanged: locate()
    onWidthChanged: locate()
    onHeightChanged: locate()
    onVisibleChanged: locate()
    Timer {
        interval:250; repeat:true; triggeredOnStart:true
        running:glass.requested && glass.visible && glass.graphicsAvailable
        onTriggered:glass.locate()
    }
    // Allocate and render only while the effect is active; cap the texture for HiDPI/large widgets.
    Loader {
        anchors.fill:parent
        active:glass.ready
        sourceComponent: Item {
            ShaderEffectSource {
                id: texture
                sourceItem: glass.wallpaper
                sourceRect: glass.sampleRegion
                hideSource:false
                live:true
                recursive:false
                visible:false
                textureSize:Qt.size(Math.max(1,Math.min(768,Math.ceil(glass.width))),Math.max(1,Math.min(768,Math.ceil(glass.height))))
            }
            Rectangle {
                id: mask
                anchors.fill:parent
                radius: 8
                color:"white"
                layer.enabled:true
                visible:false
            }
            MultiEffect {
                anchors.fill:parent
                source:texture
                autoPaddingEnabled:false
                blurEnabled:true
                blurMax:48
                blur:Math.max(0,Math.min(1,glass.strength))
                maskEnabled:true
                maskSource:mask
            }
            Rectangle { anchors.fill:parent; radius:8; color:glass.tintColor; border.color:Qt.rgba(1,1,1,0.12) }
        }
    }
}
