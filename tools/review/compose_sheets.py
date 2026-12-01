import sys,glob,os
from PIL import Image, ImageDraw
import os; A=os.environ.get('AUDIT_DIR','/root/work/audit')
cams={'0':'side','-90':'opponent','-45':'q45'}
clips=sys.argv[1:] or sorted(os.listdir(A+'/f0'))
for c in clips:
    for y,cn in cams.items():
        fs=sorted(glob.glob(f'{A}/f{y}/{c}/*.png'))
        if not fs: continue
        cols=min(10,len(fs)); cw,ch=200,240; rows=(len(fs)+cols-1)//cols
        out=Image.new('RGB',(cols*cw,rows*ch),(40,40,40))
        for i,f in enumerate(fs):
            im=Image.open(f).convert('RGB'); w,h=im.size
            im=im.crop((int(w*0.18),int(h*0.22),int(w*0.82),int(h*0.98))).resize((cw,ch))
            out.paste(im,((i%cols)*cw,(i//cols)*ch))
            ImageDraw.Draw(out).text(((i%cols)*cw+4,(i//cols)*ch+3),'f%d'%(i+1),fill=(255,255,0))
        out.save(f'{A}/sheets/{c}_{cn}.png')
