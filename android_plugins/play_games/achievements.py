"""Rebuild Play Games import from the game's medal thresholds. Requires Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import csv, io, json, re, sys, zipfile, math

src = (Path(__file__).resolve().parents[2]/'core/service_record.gd').read_text()
targets = json.loads(re.search('const TARGETS = (.*?)\\nconst TITLES',src,re.S)[1])
labels = [
 ('Campaign','Campaña','Complete {} different story missions.','Completa {} misiones distintas de la historia.'),
 ('Survival','Supervivencia','Reach wave {} in Survival.','Alcanza la oleada {} en Supervivencia.'),
 ('Veteran','Veterano','Finish {} battles in any mode except the tutorial.','Termina {} batallas en cualquier modo salvo el tutorial.'),
 ('Victories','Victorias','Win {} battles in Story or Capture the Flag.','Gana {} batallas en Historia o Captura la bandera.'),
 ('Flag Bearer','Abanderado','Reach {} total team captures in Capture the Flag.','Suma {} capturas de equipo en Captura la bandera.'),
 ('Undefeated','Invicto','Win {} consecutive Story or Capture the Flag matches.','Gana {} partidas seguidas en Historia o Captura la bandera.'),
 ('CTF Victories','Victorias de bandera','Win {} Capture the Flag matches.','Gana {} partidas de Captura la bandera.'),
 ('Weekly Challenge','Reto semanal','Score points in {} different weekly challenges.','Puntúa en {} retos semanales distintos.')]
first = {0:('Complete a story mission.','Completa una misión de la historia.'),2:('Finish a battle outside the tutorial.','Termina una batalla fuera del tutorial.'),3:('Win a Story or Capture the Flag battle.','Gana una batalla en Historia o Captura la bandera.'),4:('Record a team capture in Capture the Flag.','Consigue una captura de equipo en Captura la bandera.'),6:('Win a Capture the Flag match.','Gana una partida de Captura la bandera.'),7:('Score points in a weekly challenge.','Puntúa en un reto semanal.')}
def medal(k,j):
    im=Image.new('RGBA',(1024,1024),'#17221f')
    d=ImageDraw.Draw(im)
    silk=['#b63c39','#357796','#967649','#398368','#8b548c','#c56431','#326078','#79893b'][k]
    metal=['#e59a62','#cfdee4','#ffd371','#ffdd8a','#ffe8a6'][j]
    def circle(r,c):
        d.ellipse((512-r,575-r,512+r,575+r),fill=c)
    for x in range(-1024,1024,14):
        d.line((x,0,x+1024,1024),fill='#1d2b26',width=4)
    d.rectangle((277,0,747,468),fill=silk)
    for x in [295,338,665,708]:
        d.rectangle((x,0,x+20,389),fill=metal)
    for x in range(285,741,10):
        d.line((x,0,x,389),fill='#15190e',width=1)
    for r,c in [(403,'#111812'),(387,'#704729'),(374,metal),(356,'#80522a'),(347,metal),(307,'#543d22'),(299,'#182821'),(279,silk),(266,'#24362e')]:
        circle(r,c)
    for a in range(0,360,5):
        cx=512+326*math.cos(math.radians(a))
        cy=575+326*math.sin(math.radians(a))
        d.ellipse((cx-6,cy-6,cx+6,cy+6),fill='#916539')
    def star(x,y,r):
        points=[(x+math.sin(i*math.pi/5)*r*(.46 if i%2 else 1), y-math.cos(i*math.pi/5)*r*(.46 if i%2 else 1)) for i in range(10)]
        for i in range(10):
            d.polygon([(x,y),points[i-1],points[i]],fill=metal if i%2 else '#a9763e')
    star(512,558,147)
    for n in range(j+1):
        a=(n-j/2)*.49
        star(512+210*math.sin(a),575-210*math.cos(a),42)
    d.text((512,747),['I','II','III','IV','V'][j],font=ImageFont.truetype('DejaVuSans-Bold.ttf',94),anchor='mm',fill=metal)
    buf=io.BytesIO()
    im.resize((512,512), Image.Resampling.LANCZOS).save(buf,'PNG')
    return buf.getvalue()

with zipfile.ZipFile(sys.argv[1],'w',compression=8) as z:
    meta,loc,icons=[],[],[]
    for k,(en,es,fmt,fmt_es) in enumerate(labels):
        for j,t in enumerate(targets[k]):
            idx=5*k+j
            tier=' '+['I','II','III','IV','V'][j]
            desc,des_es=first[k] if t==1 else (fmt.format(t),fmt_es.format(t))
            meta.append([en+tier,desc,'False','','Revealed',[5,10,15,25,40][j],idx+1])
            for lang in ['es-ES','es-419']:
                loc.append([en+tier,es+tier,des_es,lang])
            name=f'medal_{idx:02}.png'
            icons.append([en+tier,name])
            z.writestr(name,medal(k,j))
    for name,rows in [('Metadata',meta),('Localizations',loc),('IconsMappings',icons)]:
        output=io.StringIO()
        csv.writer(output).writerows(rows)
        z.writestr('Achievements'+name+'.csv',output.getvalue().encode())
