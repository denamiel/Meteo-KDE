import QtQuick
import QtTest
import "../package/contents/ui" as Widget

Item {
    width:440; height:260
    Item {
        id: wallpaper; anchors.fill:parent
        Rectangle { anchors.fill:parent; color:"#ff0000" }
        Repeater {
            model:56
            Rectangle { required property int index; x:index*4; width:4; height:parent.height; color:index%2===0?"black":"white" }
        }
    }
    Widget.FrostedBackground {
        id: frosted
        x:20; y:20; width:128; height:128
        wallpaper:wallpaper; requested:true; strength:0; tintColor:"transparent"
    }
    TestCase {
        name:"FrostedBackground"; when:windowShown
        function contrast(image) {
            var lo=1; var hi=0
            for(var x=20; x<100; x++) {
                var value=image.pixel(x,64).r
                lo=Math.min(lo,value); hi=Math.max(hi,value)
            }
            return hi-lo
        }
        function test_blur_and_movement() {
            tryCompare(frosted,"ready",true,5000)
            wait(500)
            var sharp=contrast(grabImage(frosted))
            verify(sharp>0.6,"Wallpaper sampling should show sharp stripes: "+sharp)
            frosted.strength=1
            wait(500)
            var blurred=contrast(grabImage(frosted))
            verify(blurred < sharp*0.65,"Blur must reduce wallpaper stripe contrast: "+blurred)
            frosted.x=270
            tryVerify(function(){return Math.abs(frosted.sampleRegion.x-270)<1},3000)
            wait(500)
            var pixel=grabImage(frosted).pixel(64,64)
            verify(pixel.r>0.8 && pixel.g<0.2 && pixel.b<0.2,"Moving widget must sample the new red region")
            frosted.requested=false
            tryCompare(frosted,"ready",false)
        }
    }
}
