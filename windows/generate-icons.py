"""Convert the same licensed SVG assets as Météo KDE to WPF resources."""
from pathlib import Path
import cairosvg
from PIL import Image
root=Path(__file__).resolve().parents[1]
src=root/"package/contents/icons"
output=root/"windows/src/Assets"
output.mkdir(parents=True,exist_ok=True)
icons=list(src.glob("*.svg"))+list((src/"details").glob("*.svg"))
assert len(icons)>80
for p in icons:
    cairosvg.svg2png(url=str(p),write_to=str(output/(p.stem+".png")),output_width=128,output_height=128)
cairosvg.svg2png(url=str(root/"data/meteo-kde.svg"),write_to=str(output/"meteo.png"),output_width=256,output_height=256)
Image.open(output/"meteo.png").save(output/"meteo.ico",sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])
assert all((output/(name+".png")).stat().st_size>100 for name in ["pressure","humidity","wind","daylight","cloudy","clearsky_day"])
