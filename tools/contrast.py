# Checks the WCAG contrast of Roomy's colour tokens in light and dark. Run: python3 tools/contrast.py
# Keep the hex values in step with ios/Shared/Theme.swift.
import sys
def lum(h):
    c=[(h>>16)&255,(h>>8)&255,h&255]
    out=[]
    for v in c:
        v/=255
        out.append(v/12.92 if v<=0.03928 else ((v+0.055)/1.055)**2.4)
    return 0.2126*out[0]+0.7152*out[1]+0.0722*out[2]
def cr(a,b):
    la,lb=lum(a),lum(b)
    if la<lb: la,lb=lb,la
    return (la+0.05)/(lb+0.05)
T={'light':dict(ink=0x141414,muted=0x63636A,tert=0xA6A6AB,canvas=0xF6F6F3,surface=0xFFFFFF,surface2=0xEDEDE9,line=0xE2E2DD,button=0x141414,onbutton=0xFFFFFF,mint=0x0E9B7B,link=0x0A7F64,accentfill=0x0A7F64,onaccent=0xFFFFFF,danger=0xD93A3F,white=0xFFFFFF),
   'dark':dict(ink=0xF2F2EF,muted=0x9D9DA3,tert=0x5C5C61,canvas=0x0B0B0C,surface=0x161617,surface2=0x232325,line=0x2B2B2E,button=0xF2F2EF,onbutton=0x141414,mint=0x4FD6AE,link=0x5EDDB8,accentfill=0x4FD6AE,onaccent=0x06251D,danger=0xD93A3F,white=0xFFFFFF)}
pairs=[('ink','canvas',4.5),('ink','surface',4.5),('ink','surface2',4.5),('muted','canvas',4.5),('muted','surface',4.5),('muted','surface2',4.5),
('link','canvas',4.5),('link','surface',4.5),('onbutton','button',4.5),('onaccent','accentfill',4.5),('white','danger',4.5),('mint','surface',3.0),('mint','canvas',3.0),('tert','surface',1.0),('muted','surface2',4.5)]
bad=0
for t,c in T.items():
    for a,b,need in pairs:
        r=cr(c[a],c[b]); ok=r>=need; bad+= not ok
        print(f"{t:5} {a:10} on {b:9} {r:5.2f}:1 {'ok' if ok else 'FAIL'} (needs {need})")
sys.exit(1 if bad else 0)
