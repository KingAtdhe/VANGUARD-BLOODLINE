#!/bin/bash
# $1 = clip suffix (e.g. ATTACK_COUNTER_HOOK_01), $2 = key frames "1,6,14", $3 = out dir tag
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
C=$1; K=$2; O=${PROOF_DIR:-/root/work/fix}/$3; mkdir -p $O
for y in 0 -90 -45; do rm -rf $O/f$y; (CLIP_VIEW_YAW=$y timeout 900 xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/clip_frames.gd -- kairo $O/f$y $C 360 > /dev/null 2>&1 &); done
for b in RightUpperLeg LeftUpperLeg LeftLowerLeg RightLowerLeg RightUpperArm LeftUpperArm Neck; do d=1.0; [ $b = Neck ] && d=0.7
  timeout 300 xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/joint_closeup.gd -- kairo $O/close_$b.png $C $b $K $d 240 > /dev/null 2>&1
  [ -f ${PROOF_DIR:-/root/work/fix}/rest_$b.png ] || timeout 300 xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/godot/joint_closeup.gd -- kairo ${PROOF_DIR:-/root/work/fix}/rest_$b.png IDLE_A $b 1 $d 240 > /dev/null 2>&1
done
while pgrep -f "clip_frames.gd -- kairo $O" > /dev/null; do sleep 5; done
python3 - "$O" "$C" <<'PY'
import sys,glob
from PIL import Image, ImageDraw
O,C=sys.argv[1],sys.argv[2]
for y,cn in (('0','side'),('-90','opponent'),('-45','q45')):
    fs=sorted(glob.glob(f'{O}/f{y}/{C}/*.png'))
    cols=min(10,len(fs)); cw,ch=200,240; rows=(len(fs)+cols-1)//cols
    out=Image.new('RGB',(cols*cw,rows*ch),(40,40,40))
    for i,f in enumerate(fs):
        im=Image.open(f).convert('RGB'); w,h=im.size
        im=im.crop((int(w*0.18),int(h*0.22),int(w*0.82),int(h*0.98))).resize((cw,ch))
        out.paste(im,((i%cols)*cw,(i//cols)*ch)); ImageDraw.Draw(out).text(((i%cols)*cw+4,(i//cols)*ch+3),'f%d'%(i+1),fill=(255,255,0))
    out.save(f'{O}/{C}_{cn}.png')
PY
echo done $O
