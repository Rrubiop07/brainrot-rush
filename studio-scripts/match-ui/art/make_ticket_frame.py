# Ticket frame (top half; the bottom half is the same image turned 180 degrees). 2x pixels; SliceScale 0.5 in game.
import math
from PIL import Image
SS=4
PW,PH=300,200          # piece size (2x px)
R=56                   # notch radius
S=20                   # corner step
T1,G,T2=12,7,5         # outer line, cream gap, inner line
OUT=(24,84,92); IN=(46,125,132); CREAM=(253,243,220)
FH=2*PH
def dist(x,y):
    d=min(x,PW-x,y,FH-y)
    for cx in (0,PW):
        d=min(d,math.hypot(x-cx,y-PH)-R)
    for cx in (0,PW):
        for cy in (0,FH):
            dx=max(abs(x-cx)-S,0); dy=max(abs(y-cy)-S,0)
            d=min(d,math.hypot(dx,dy))
    return d
def colour(d):
    if d<=0: return None
    if d<=T1: return OUT
    if d<=T1+G: return CREAM
    if d<=T1+G+T2: return IN
    return CREAM
im=Image.new("RGBA",(PW,PH))
px=im.load()
for j in range(PH):
    for i in range(PW):
        r=g=b=n=0
        for sj in range(SS):
            for si in range(SS):
                c=colour(dist(i+(si+.5)/SS,j+(sj+.5)/SS))
                if c: r+=c[0]; g+=c[1]; b+=c[2]; n+=1
        px[i,j]=(round(r/n),round(g/n),round(b/n),round(255*n/SS/SS)) if n else (0,0,0,0)
im.save("/Users/ronaldo/Documents/BrainrotRushModels/UI_ticket_frame.png")
full=Image.new("RGBA",(PW,FH)); full.paste(im,(0,0)); full.paste(im.rotate(180),(0,PH))
bg=Image.new("RGBA",full.size,(90,140,200,255)); bg.alpha_composite(full)
bg.resize((PW*2,FH*2)).save("/private/tmp/claude-501/-Users-ronaldo-corona-takeoff-wheels/07cd26d4-9dbd-4e7b-a609-5d2a39029fe9/scratchpad/ticket/preview.png")
print("ok")
