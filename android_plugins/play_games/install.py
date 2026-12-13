"""Inject the optional plugin into a freshly extracted Godot Android template."""
from pathlib import Path
import re, shutil

here = Path(__file__).resolve().parent
game = here.parents[1]
build = game / 'android/build'
config = (game/'core/play_link.gd').read_text()
app = re.search(r'^const PROJECT = "([0-9]*)"', config, re.M)[1]
if not app:
    print("Play Games disabled (project not linked)")
    exit(0)
main = build/'src/main'
manifest = main/'AndroidManifest.xml'
s = manifest.read_text()
assert '</application>' in s
manifest.write_text(s.replace('</application>', '''
    <meta-data android:name="com.google.android.gms.games.APP_ID" android:value="@string/tank_games_id"/>
    <meta-data android:name="org.godotengine.plugin.v2.TankGames" android:value="com.pabloprieto.games.TankGames"/>
    </application>'''))
res = main/'res/values/tank_games.xml'
res.parent.mkdir(exist_ok=True, parents=True)
res.write_text(f'<resources><string name="tank_games_id" translatable="false">{app}</string></resources>')
java = main/'java/com/pabloprieto/games/TankGames.java'
java.parent.mkdir(exist_ok=True, parents=True)
shutil.copy(here/'TankGames.java', java)
with (build/'build.gradle').open('a') as f:
    f.write('\ndependencies { implementation "com.google.android.gms:play-services-games-v2:22.1.0" }\n')
