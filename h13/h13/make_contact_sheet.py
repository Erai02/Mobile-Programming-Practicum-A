from PIL import Image, ImageDraw
from pathlib import Path
files=sorted(Path('laporan/review').glob('page_*.png'),key=lambda p:int(p.stem.split('_')[1]))
ims=[]
for p in files:
 im=Image.open(p).convert('RGB'); im.thumbnail((360,510)); canvas=Image.new('RGB',(380,540),'white'); canvas.paste(im,((380-im.width)//2,20)); ImageDraw.Draw(canvas).text((8,3),p.stem,fill='black'); ims.append(canvas)
sheet=Image.new('RGB',(380*4,540*2),'#ddd')
for i,im in enumerate(ims): sheet.paste(im,((i%4)*380,(i//4)*540))
sheet.save('laporan/review/contact.png')
print('contact sheet',len(ims))
