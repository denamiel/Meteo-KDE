import sys
from PIL import Image,ImageStat
def contrast(path):
  im=Image.open(path).convert('L')
  w,h=im.size
  assert w>40 and h>40,(w,h)
  # Exclude rounding, boundaries and border, sample only the actual rendered glass.
  region=im.crop((w//4,h//4,3*w//4,3*h//4))
  lo,hi=region.getextrema()
  return ImageStat.Stat(region).stddev[0],lo,hi
sharp=contrast(sys.argv[1])
blur=contrast(sys.argv[2])
print('METEO_KDE_QA pixels:',sharp,blur)
assert sharp[0]>12,sharp
assert blur[0]<sharp[0]*0.55,(sharp,blur)
