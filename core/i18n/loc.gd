class_name Loc
extends RefCounted
## Idiomas del juego. El texto del código está en español y es la clave: en español se muestra
## tal cual; en los demás idiomas se busca en su tabla (EnglishTable, FrenchTable, ItalianTable,
## JapaneseTable, PortugueseTable, IndonesianTable, HindiTable, GermanTable, RussianTable) y, si no
## está, también se muestra tal cual.
## Uso: Loc.t("TEXTO") o Loc.t("PUNTOS %d") % valor. Cambiar de idioma: GameSettings.set_language().

const LANGUAGES: Array[String] = ["es", "en", "fr", "it", "ja", "pt", "id", "hi", "de", "ru"]
const LANGUAGE_NAMES: Dictionary = {"es": "ESPAÑOL", "en": "ENGLISH", "fr": "FRANÇAIS", "it": "ITALIANO", "ja": "日本語",
		"pt": "PORTUGUÊS", "id": "INDONESIA", "hi": "हिन्दी", "de": "DEUTSCH", "ru": "РУССКИЙ"}
## Subconjunto de Noto Sans JP (licencia OFL) con los caracteres japoneses del juego: se añade a
## la fuente por defecto como respaldo, así el japonés se ve igual en todos los móviles.
const JAPANESE_FONT: String = "res://assets/fonts/NotoSansJP-Subset.otf"
## Noto Sans Devanagari (licencia OFL), para el hindi.
const DEVANAGARI_FONT: String = "res://assets/fonts/NotoSansDevanagari-Medium.ttf"

## Etiquetas de recompensas; orden de idiomas LANGUAGES sin el español.
const REWARD_TEXT: Dictionary = {
	"¿CONTINUAR?": ["CONTINUE?", "CONTINUER ?", "CONTINUARE?", "続けますか？", "CONTINUAR?", "LANJUTKAN?", "जारी रखें?", "WEITERMACHEN?", "ПРОДОЛЖИТЬ?"],
	"SÍ": ["YES", "OUI", "SÌ", "はい", "SIM", "YA", "हाँ", "JA", "ДА"],
	"NO": ["NO", "NON", "NO", "いいえ", "NÃO", "TIDAK", "नहीं", "NEIN", "НЕТ"],
	"TE HAN ABATIDO": ["YOU WERE KILLED", "VOUS AVEZ ÉTÉ ABATTU", "SEI STATO UCCISO", "敵に倒された", "VOCÊ FOI ABATIDO", "KAMU TEWAS", "आप मारे गए", "DU WURDEST GETÖTET", "ВАС УБИЛИ"],
	"REINICIAR MISIÓN": ["RESTART MISSION", "RECOMMENCER LA MISSION", "RIAVVIA MISSIONE", "ミッションをやり直す", "REINICIAR MISSÃO", "ULANGI MISI", "मिशन फिर शुरू करें", "MISSION NEU STARTEN", "НАЧАТЬ МИССИЮ ЗАНОВО"],
	"APOYO OPCIONAL": ["OPTIONAL SUPPORT","SOUTIEN FACULTATIF","SUPPORTO FACOLTATIVO","任意の支援","APOIO OPCIONAL","DUKUNGAN OPSIONAL","वैकल्पिक सहायता","OPTIONALE UNTERSTÜTZUNG","ДОПОЛНИТЕЛЬНАЯ ПОМОЩЬ"],
	"KIT PREPARADO": ["KIT READY","KIT PRÊT","KIT PRONTO","修理キット準備完了","KIT PRONTO","KIT SIAP","किट तैयार","REPARATURSATZ BEREIT","КОМПЛЕКТ ГОТОВ"],
	"VER ANUNCIO: KIT +25% BLINDAJE": ["WATCH AD: +25% ARMOR KIT","VOIR PUB : KIT +25 % BLINDAGE","GUARDA ANNUNCIO: KIT +25% CORAZZA","広告を見る：装甲＋25％キット","VER ANÚNCIO: KIT +25% BLINDAGEM","TONTON IKLAN: KIT +25% ZIRAH","विज्ञापन देखें: कवच +25% किट","WERBUNG: +25 % PANZERUNGS-KIT","РЕКЛАМА: КОМПЛЕКТ +25% БРОНИ"],
	"Se usa una vez al quedar con la mitad de blindaje o menos.": ["Used once when armor reaches half or less.","Utilisé une fois à la moitié du blindage ou moins.","Si usa una volta con corazza al 50% o meno.","装甲が半分以下になった時に1回使用。","Usado uma vez com metade da blindagem ou menos.","Dipakai sekali saat zirah tinggal separuh atau kurang.","कवच आधा या कम होने पर एक बार उपयोग।","Einmal bei halber Panzerung oder weniger.","Один раз при половине брони или меньше."],
	"PRUEBA PREPARADA": ["TRIAL READY","ESSAI PRÊT","PROVA PRONTA","試乗準備完了","TESTE PRONTO","UJI COBA SIAP","परीक्षण तैयार","TEST BEREIT","ПРОБА ГОТОВА"],
	"VER ANUNCIO: PROBAR ESTE TANQUE": ["WATCH AD: TRY THIS TANK","VOIR PUB : ESSAYER CE CHAR","GUARDA ANNUNCIO: PROVA QUESTO CARRO","広告を見る：この戦車を試す","VER ANÚNCIO: TESTAR ESTE TANQUE","TONTON IKLAN: COBA TANK INI","विज्ञापन देखें: इस टैंक को आज़माएँ","WERBUNG: DIESEN PANZER TESTEN","РЕКЛАМА: ИСПЫТАТЬ ЭТОТ ТАНК"],
	"Solo para esta partida; no desbloquea el tanque.": ["For this battle only; does not unlock the tank.","Pour cette bataille uniquement ; pas de déblocage.","Solo per questa battaglia; non sblocca il carro.","この戦闘のみ。戦車は解放されません。","Só nesta batalha; não desbloqueia o tanque.","Hanya untuk pertempuran ini; tank tidak terbuka permanen.","केवल इस लड़ाई के लिए; टैंक अनलॉक नहीं होगा।","Nur für dieses Gefecht; keine Freischaltung.","Только на этот бой; танк не открывается."],
	"KIT DE REPARACIÓN: +25% DE BLINDAJE": ["REPAIR KIT: +25% ARMOR","KIT DE RÉPARATION : +25 % BLINDAGE","KIT RIPARAZIONE: +25% CORAZZA","修理キット：装甲＋25％","KIT DE REPARAÇÃO: +25% BLINDAGEM","KIT PERBAIKAN: +25% ZIRAH","मरम्मत किट: कवच +25%","REPARATURKIT: +25 % PANZERUNG","РЕМКОМПЛЕКТ: +25% БРОНИ"],
	"VER ANUNCIO: DUPLICAR MÉRITOS (+%d)": ["WATCH AD: DOUBLE MERITS (+%d)","VOIR PUB : DOUBLER MÉRITES (+%d)","GUARDA ANNUNCIO: RADDOPPIA MERITI (+%d)","広告を見る：功績2倍（＋%d）","VER ANÚNCIO: DOBRAR MÉRITOS (+%d)","TONTON IKLAN: GANDAKAN JASA (+%d)","विज्ञापन देखें: योग्यता दोगुनी (+%d)","WERBUNG: VERDIENSTE VERDOPPELN (+%d)","РЕКЛАМА: УДВОИТЬ ЗАСЛУГИ (+%d)"],
	"VER ANUNCIO: CONTINUAR CON 50% DE BLINDAJE": ["WATCH AD: CONTINUE WITH 50% ARMOR","VOIR PUB : REPRENDRE À 50 % DE BLINDAGE","GUARDA ANNUNCIO: CONTINUA CON CORAZZA AL 50%","広告を見る：装甲50％で復帰","VER ANÚNCIO: CONTINUAR COM 50% DE BLINDAGEM","TONTON IKLAN: LANJUT DENGAN 50% ZIRAH","विज्ञापन देखें: 50% कवच के साथ जारी रखें","WERBUNG: MIT 50 % PANZERUNG WEITER","РЕКЛАМА: ПРОДОЛЖИТЬ С 50% БРОНИ"],
	"¡DE VUELTA AL COMBATE!": ["BACK IN ACTION!","DE RETOUR AU COMBAT !","DI NUOVO IN COMBATTIMENTO!","戦闘に復帰！","DE VOLTA AO COMBATE!","KEMBALI BERTEMPUR!","युद्ध में वापसी!","ZURÜCK IM GEFECHT!","СНОВА В БОЮ!"],
	"VER ANUNCIO: CONSERVAR %d MÉRITOS": ["WATCH AD: KEEP %d MERITS","VOIR PUB : GARDER %d MÉRITES","GUARDA ANNUNCIO: CONSERVA %d MERITI","広告を見る：功績%dを保持","VER ANÚNCIO: MANTER %d MÉRITOS","TONTON IKLAN: SIMPAN %d JASA","विज्ञापन देखें: %d योग्यता रखें","WERBUNG: %d VERDIENSTE BEHALTEN","РЕКЛАМА: СОХРАНИТЬ %d ЗАСЛУГ"],
}

const MISSION_MAP_TEXT: Dictionary = {
	"Tus faros te han delatado": ["Your headlights gave you away", "Tes phares t’ont trahi", "I tuoi fari ti hanno tradito", "ヘッドライトで見つかった", "Os teus faróis denunciaram-te", "Lampu tankmu membocorkan posisimu", "तुम्हारी हेडलाइट ने तुम्हारा पता दे दिया", "Deine Scheinwerfer haben dich verraten", "Тебя выдали фары"],
	"OBJETIVO": ["OBJECTIVE", "OBJECTIF", "OBIETTIVO", "目標", "OBJETIVO", "TUJUAN", "उद्देश्य", "ZIEL", "ЦЕЛЬ"],
	"CAUSA DE LA DERROTA": ["CAUSE OF DEFEAT", "CAUSE DE LA DÉFAITE", "CAUSA DELLA SCONFITTA", "敗北の原因", "CAUSA DA DERROTA", "PENYEBAB KEKALAHAN", "हार का कारण", "GRUND DER NIEDERLAGE", "ПРИЧИНА ПОРАЖЕНИЯ"],
	"ÓPTICA · %s · 10× O MÁS": ["OPTICS · %s · 10× OR MORE","OPTIQUE · %s · 10× OU PLUS","OTTICA · %s · 10× O PIÙ","照準器 · %s · 10倍以上","ÓTICA · %s · 10× OU MAIS","OPTIK · %s · 10× ATAU LEBIH","प्रकाशिकी · %s · 10× या अधिक","OPTIK · %s · 10× ODER MEHR","ОПТИКА · %s · ОТ 10×"],
	"ABRIR MAPA": ["OPEN MAP", "OUVRIR LA CARTE", "APRI MAPPA", "地図を開く", "ABRIR MAPA", "BUKA PETA", "नक्शा खोलें", "KARTE ÖFFNEN", "ОТКРЫТЬ КАРТУ"],
	"BORRAR TRAZO": ["ERASE ROUTE", "EFFACER LE TRACÉ", "CANCELLA TRACCIATO", "経路を消す", "APAGAR TRAÇADO", "HAPUS RUTE", "मार्ग मिटाएँ", "ROUTE LÖSCHEN", "СТЕРЕТЬ МАРШРУТ"],
	"SALIDA": ["START", "DÉPART", "PARTENZA", "出発", "PARTIDA", "MULAI", "प्रस्थान", "START", "СТАРТ"],
	"CRUCE": ["CROSSROADS", "CARREFOUR", "INCROCIO", "交差点", "CRUZAMENTO", "PERSIMPANGAN", "चौराहा", "KREUZUNG", "ПЕРЕКРЁСТОК"],
	"Ruta marcada. Ya puedes comenzar.": ["Route marked. You can start now.", "Itinéraire tracé. Vous pouvez commencer.", "Percorso segnato. Puoi cominciare.", "経路を記入しました。開始できます。", "Trajeto marcado. Já podes começar.", "Rute ditandai. Kamu bisa mulai.", "मार्ग चिह्नित है। अब शुरू कर सकते हैं।", "Route eingezeichnet. Du kannst beginnen.", "Маршрут отмечен. Можно начинать."],
	"Traza la ruta desde SALIDA, pasando por el CRUCE, hasta el puesto. También puedes tocar los tres puntos.": ["Draw a route from START via the CROSSROADS to the post. You can also tap the three points.", "Tracez le trajet du DÉPART au poste en passant par le CARREFOUR. Vous pouvez aussi toucher les trois points.", "Traccia il percorso dalla PARTENZA al posto di comando passando per l’INCROCIO. Puoi anche toccare i tre punti.", "出発地点から交差点を通って司令部まで経路を描こう。3つの地点を順にタップしても構いません。", "Traça a rota da PARTIDA ao posto pelo CRUZAMENTO. Também podes tocar nos três pontos.", "Gambar rute dari MULAI melalui PERSIMPANGAN ke pos. Kamu juga bisa mengetuk ketiga titik.", "प्रस्थान से चौराहे होते हुए चौकी तक मार्ग बनाएं। तीनों बिंदुओं पर क्रम से टैप भी कर सकते हैं।", "Zeichne den Weg vom START über die KREUZUNG bis zum Posten. Du kannst auch alle drei Punkte antippen.", "Проведите маршрут от СТАРТА через ПЕРЕКРЁСТОК к штабу. Можно также нажать на три точки по порядку."],
	"Busca el edificio con antena en el mapa y tócalo para marcar el objetivo.": ["Find the building with an antenna on the map and tap it to mark the objective.", "Repérez le bâtiment avec une antenne et touchez-le pour marquer l’objectif.", "Trova sulla mappa l’edificio con l’antenna e toccalo per segnare l’obiettivo.", "地図でアンテナのある建物を見つけ、タップして目標を示そう。", "Encontra no mapa o edifício com antena e toca nele para marcar o objetivo.", "Cari bangunan berantena di peta dan ketuk untuk menandai sasaran.", "नक्शे पर एंटीना वाली इमारत ढूँढें और लक्ष्य चिह्नित करने के लिए टैप करें।", "Finde auf der Karte das Haus mit Antenne und tippe darauf, um das Ziel zu markieren.", "Найдите на карте здание с антенной и нажмите на него, чтобы отметить цель."],
	"Sector marcado. Identifica el mismo símbolo con la óptica.": ["Sector marked. Identify the same symbol through the optics.", "Secteur marqué. Identifiez le même symbole dans les jumelles.", "Settore segnato. Identifica lo stesso simbolo con l’ottica.", "区画を記入した。同じ印を照準器で探そう。", "Setor marcado. Identifica o mesmo símbolo pela ótica.", "Sektor ditandai. Kenali simbol yang sama lewat optik.", "क्षेत्र चिह्नित है। प्रकाशिकी में वही निशान पहचानें।", "Sektor markiert. Erkenne das gleiche Symbol in der Optik.", "Сектор отмечен. Найдите тот же знак в оптику."],
	"Marca en orden: cruce, puente y puesto aliado.": ["Mark in order: crossroads, bridge, allied post.", "Marquez dans l’ordre : carrefour, pont, poste allié.", "Segna in ordine: incrocio, ponte, posto alleato.", "交差点、橋、味方の拠点の順に印を付けよう。", "Marca por ordem: cruzamento, ponte, posto aliado.", "Tandai berurutan: persimpangan, jembatan, pos sekutu.", "क्रम से चिह्नित करें: चौराहा, पुल, मित्र चौकी।", "Markiere der Reihe nach: Kreuzung, Brücke, alliierter Posten.", "Отметьте по порядку: перекрёсток, мост, пост союзников."],
	"Elige por dónde entrar: por la pista o junto al cauce seco.": ["Choose an approach: the track or beside the dry riverbed.", "Choisissez l’accès : par la piste ou le long du lit asséché.", "Scegli da dove entrare: per la pista o lungo il letto asciutto.", "街道か、干上がった川沿いか、進入口を選ぼう。", "Escolhe por onde entrar: pela pista ou junto ao leito seco.", "Pilih jalur masuk: melalui jalan tanah atau sisi alur sungai kering.", "प्रवेश चुनें: कच्चे रास्ते से या सूखी नदी के किनारे से।", "Wähle die Zufahrt: über die Piste oder am trockenen Flussbett.", "Выберите вход: по дороге или вдоль сухого русла."],
	"Último avistamiento: %s. Marca el sector de ese tanque.": ["Last sighting: %s. Mark that tank’s sector.", "Dernière observation : %s. Marquez le secteur de ce char.", "Ultimo avvistamento: %s. Segna il settore di quel carro.", "最終目撃：%s。その戦車がいた区画を選ぼう。", "Último avistamento: %s. Marca o setor desse tanque.", "Penampakan terakhir: %s. Tandai sektor tank itu.", "अंतिम बार दिखा: %s। उस टैंक का क्षेत्र चिह्नित करें।", "Letzte Sichtung: %s. Markiere den Sektor dieses Panzers.", "Последнее наблюдение: %s. Отметьте сектор этого танка."],
	"ÚLTIMO AVISTAMIENTO": ["LAST SIGHTING", "DERNIÈRE OBSERVATION", "ULTIMO AVVISTAMENTO", "最終目撃", "ÚLTIMO AVISTAMENTO", "PENAMPAKAN TERAKHIR", "अंतिम स्थान", "LETZTE SICHTUNG", "ПОСЛЕДНЕЕ НАБЛЮДЕНИЕ"],
	"CARTELES ILUMINADOS": ["SIGNS LIT", "PANNEAUX ÉCLAIRÉS", "CARTELLI ILLUMINATI", "照らした標識", "PLACAS ILUMINADAS", "RAMBU TERSINARI", "रोशन संकेत", "BELEUCHTETE SCHILDER", "ОСВЕЩЁННЫЕ ЗНАКИ"],
	"PUENTE": ["BRIDGE", "PONT", "PONTE", "橋", "PONTE", "JEMBATAN", "पुल", "BRÜCKE", "МОСТ"],
	"CAUCE SECO": ["DRY RIVERBED", "LIT ASSÉCHÉ", "LETTO ASCIUTTO", "涸れ川", "LEITO SECO", "ALUR KERING", "सूखी नदी", "TROCKENES FLUSSBETT", "СУХОЕ РУСЛО"],
	"PISTA": ["TRACK", "PISTE", "PISTA", "街道", "PISTA", "JALAN TANAH", "कच्चा रास्ता", "PISTE", "ДОРОГА"],
	"Entrada marcada. Ya puedes comenzar.": ["Approach marked. You can start now.", "Accès marqué. Vous pouvez commencer.", "Ingresso segnato. Puoi cominciare.", "進入口を選んだ。開始できます。", "Entrada marcada. Já podes começar.", "Jalur masuk ditandai. Kamu bisa mulai.", "प्रवेश चिह्नित है। अब शुरू कर सकते हैं।", "Zufahrt markiert. Du kannst beginnen.", "Вход отмечен. Можно начинать."],
	"TORRETA · %s · 10× O MÁS": ["TURRET · %s · 10× OR MORE", "TOURELLE · %s · 10× OU PLUS", "TORRETTA · %s · 10× O PIÙ", "砲塔 · %s · 10倍以上", "TORRETA · %s · 10× OU MAIS", "KUBAH · %s · 10× ATAU LEBIH", "बुर्ज · %s · 10× या अधिक", "TURM · %s · 10× ODER MEHR", "БАШНЯ · %s · ОТ 10×"],
	"Localiza {sign} en el mapa. Desde la torreta, encuentra esa misma marca, centra el carro con al menos 10× y pulsa MARCAR antes de 90 segundos.": ["Find {sign} on the map. Find the same marking from the turret, center the tank at 10× or more, and press MARK within 90 seconds.", "Repérez {sign} sur la carte. Retrouvez ce signe depuis la tourelle, cadrez le char à 10× ou plus et appuyez sur MARQUER en moins de 90 secondes.", "Trova {sign} sulla mappa. Dalla torretta cerca lo stesso simbolo, centra il carro con almeno 10× e premi MARCA entro 90 secondi.", "地図で{sign}を探せ。砲塔から同じ印を見つけ、10倍以上で照準を合わせ、90秒以内にマークしよう。", "Localiza {sign} no mapa. Da torreta encontra a mesma marca, centra o tanque a 10× ou mais e toca em MARCAR antes de 90 segundos.", "Temukan {sign} di peta. Dari kubah, cari simbol yang sama, pusatkan tank dengan zoom minimal 10× dan tekan TANDAI dalam 90 detik.", "नक्शे पर {sign} ढूँढें। बुर्ज से वही निशान खोजें, कम से कम 10× पर टैंक को केंद्र में रखें और 90 सेकंड के अंदर चिह्नित करें।", "Finde {sign} auf der Karte. Suche vom Turm aus dasselbe Zeichen, zentriere den Panzer bei mindestens 10× und drücke binnen 90 Sekunden MARKIEREN.", "Найдите {sign} на карте. Из башни отыщите тот же знак, наведитесь с увеличением не менее 10× и нажмите ОТМЕТИТЬ за 90 секунд."],
}

## Jefes de frente y desbloqueo de tanques por anuncio; orden de idiomas LANGUAGES sin el español.
const FRONT_BOSS_TEXT: Dictionary = {
	"EL REY DEL BOCAGE": ["THE KING OF THE BOCAGE", "LE ROI DU BOCAGE", "IL RE DEL BOCAGE", "ボカージュの王", "O REI DO BOCAGE", "RAJA BOCAGE", "बोकाज का राजा", "DER KÖNIG DER BOCAGE", "КОРОЛЬ БОКАЖА"],
	"EL ACORAZADO DE TOBRUK": ["THE TOBRUK BATTLESHIP", "LE CUIRASSÉ DE TOBROUK", "LA CORAZZATA DI TOBRUK", "トブルクの戦艦", "O COURAÇADO DE TOBRUK", "KAPAL PERANG TOBRUK", "टोब्रुक का युद्धपोत", "DAS SCHLACHTSCHIFF VON TOBRUK", "ЛИНКОР ТОБРУКА"],
	"EL TREN BLINDADO DE PONYRI": ["THE PONYRI ARMOURED TRAIN", "LE TRAIN BLINDÉ DE PONYRI", "IL TRENO BLINDATO DI PONYRI", "ポヌィリの装甲列車", "O COMBOIO BLINDADO DE PONYRI", "KERETA LAPIS BAJA PONYRI", "पोनीरी की बख्तरबंद ट्रेन", "DER PANZERZUG VON PONYRI", "БРОНЕПОЕЗД ПОНЫРЕЙ"],
	"CONDECORACIÓN DE NORMANDÍA": ["NORMANDY DECORATION", "DÉCORATION DE NORMANDIE", "DECORAZIONE DI NORMANDIA", "ノルマンディー勲章", "CONDECORAÇÃO DA NORMANDIA", "PENGHARGAAN NORMANDIA", "नॉर्मंडी सम्मान", "NORMANDIE-AUSZEICHNUNG", "НОРМАНДСКИЙ ЗНАК"],
	"CONDECORACIÓN DEL DESIERTO": ["DESERT DECORATION", "DÉCORATION DU DÉSERT", "DECORAZIONE DEL DESERTO", "砂漠勲章", "CONDECORAÇÃO DO DESERTO", "PENGHARGAAN GURUN", "रेगिस्तान सम्मान", "WÜSTEN-AUSZEICHNUNG", "ЗНАК ПУСТЫНИ"],
	"CONDECORACIÓN DE KURSK": ["KURSK DECORATION", "DÉCORATION DE KOURSK", "DECORAZIONE DI KURSK", "クルスク勲章", "CONDECORAÇÃO DE KURSK", "PENGHARGAAN KURSK", "कुर्स्क सम्मान", "KURSK-AUSZEICHNUNG", "КУРСКИЙ ЗНАК"],
	"Misión final de Normandía. Un Tiger II, el Rey del Bocage, cierra el paso entre los setos. Cázalo por los portillos: al perder blindaje se repliega a la siguiente línea y llama refuerzos. Si lo destruyes, el frente será tuyo: condecoración especial, 300 méritos y su tanque desbloqueado.": ["Final Normandy mission. A Tiger II, the King of the Bocage, blocks the hedgerows. Hunt it through the gaps: as it loses armour it falls back to the next line and calls reinforcements. Destroy it and the front is yours: special decoration, 300 merits and its tank unlocked.", "Mission finale de Normandie. Un Tiger II, le Roi du Bocage, barre les haies. Traquez-le par les brèches : en perdant son blindage, il recule sur la ligne suivante et appelle des renforts. Détruisez-le et le front est à vous : décoration spéciale, 300 mérites et son char débloqué.", "Missione finale di Normandia. Un Tiger II, il Re del Bocage, chiude il passaggio tra le siepi. Caccialo dai varchi: perdendo corazzatura ripiega sulla linea successiva e chiama rinforzi. Distruggilo e il fronte sarà tuo: decorazione speciale, 300 meriti e il suo carro sbloccato.", "ノルマンディー最終任務。ボカージュの王タイガーIIが生垣の道を塞ぐ。隙間から狙え。装甲を失うと次の線へ後退し増援を呼ぶ。撃破すれば戦線は君のもの。特別勲章、功績300、その戦車が解放される。", "Missão final da Normandia. Um Tiger II, o Rei do Bocage, fecha a passagem entre as sebes. Caça-o pelas aberturas: ao perder blindagem recua para a linha seguinte e chama reforços. Destrói-o e a frente será tua: condecoração especial, 300 méritos e o seu tanque desbloqueado.", "Misi terakhir Normandia. Tiger II, Raja Bocage, menutup jalan di antara pagar tanaman. Buru lewat celah: saat lapis bajanya berkurang ia mundur ke garis berikutnya dan memanggil bala bantuan. Hancurkan dia dan front jadi milikmu: penghargaan khusus, 300 jasa, dan tanknya terbuka.", "नॉर्मंडी का अंतिम मिशन। टाइगर II, बोकाज का राजा, झाड़ियों के बीच रास्ता रोके है। दरारों से उसका शिकार करो: कवच घटने पर वह अगली पंक्ति में हटकर मदद बुलाता है। उसे नष्ट करो और मोर्चा तुम्हारा: विशेष सम्मान, 300 योग्यता और उसका टैंक अनलॉक।", "Letzte Mission in der Normandie. Ein Tiger II, der König der Bocage, sperrt die Heckenwege. Jage ihn durch die Lücken: Verliert er Panzerung, weicht er auf die nächste Linie zurück und ruft Verstärkung. Zerstöre ihn, und die Front gehört dir: besondere Auszeichnung, 300 Verdienste und sein Panzer freigeschaltet.", "Финальная миссия Нормандии. «Тигр II», Король Бокажа, перекрыл проходы между изгородями. Охоться через проломы: теряя броню, он отходит на следующую линию и зовёт подкрепление. Уничтожь его — и фронт твой: особый знак, 300 заслуг и его танк открыт."],
	"Misión final de Normandía. Un Pershing, el Rey del Bocage, cierra el paso entre los setos. Cázalo por los portillos: al perder blindaje se repliega a la siguiente línea y llama refuerzos. Si lo destruyes, el frente será tuyo: condecoración especial, 300 méritos y su tanque desbloqueado.": ["Final Normandy mission. A Pershing, the King of the Bocage, blocks the hedgerows. Hunt it through the gaps: as it loses armour it falls back to the next line and calls reinforcements. Destroy it and the front is yours: special decoration, 300 merits and its tank unlocked.", "Mission finale de Normandie. Un Pershing, le Roi du Bocage, barre les haies. Traquez-le par les brèches : en perdant son blindage, il recule sur la ligne suivante et appelle des renforts. Détruisez-le et le front est à vous : décoration spéciale, 300 mérites et son char débloqué.", "Missione finale di Normandia. Un Pershing, il Re del Bocage, chiude il passaggio tra le siepi. Caccialo dai varchi: perdendo corazzatura ripiega sulla linea successiva e chiama rinforzi. Distruggilo e il fronte sarà tuo: decorazione speciale, 300 meriti e il suo carro sbloccato.", "ノルマンディー最終任務。ボカージュの王パーシングが生垣の道を塞ぐ。隙間から狙え。装甲を失うと次の線へ後退し増援を呼ぶ。撃破すれば戦線は君のもの。特別勲章、功績300、その戦車が解放される。", "Missão final da Normandia. Um Pershing, o Rei do Bocage, fecha a passagem entre as sebes. Caça-o pelas aberturas: ao perder blindagem recua para a linha seguinte e chama reforços. Destrói-o e a frente será tua: condecoração especial, 300 méritos e o seu tanque desbloqueado.", "Misi terakhir Normandia. Pershing, Raja Bocage, menutup jalan di antara pagar tanaman. Buru lewat celah: saat lapis bajanya berkurang ia mundur ke garis berikutnya dan memanggil bala bantuan. Hancurkan dia dan front jadi milikmu: penghargaan khusus, 300 jasa, dan tanknya terbuka.", "नॉर्मंडी का अंतिम मिशन। पर्शिंग, बोकाज का राजा, झाड़ियों के बीच रास्ता रोके है। दरारों से उसका शिकार करो: कवच घटने पर वह अगली पंक्ति में हटकर मदद बुलाता है। उसे नष्ट करो और मोर्चा तुम्हारा: विशेष सम्मान, 300 योग्यता और उसका टैंक अनलॉक।", "Letzte Mission in der Normandie. Ein Pershing, der König der Bocage, sperrt die Heckenwege. Jage ihn durch die Lücken: Verliert er Panzerung, weicht er auf die nächste Linie zurück und ruft Verstärkung. Zerstöre ihn, und die Front gehört dir: besondere Auszeichnung, 300 Verdienste und sein Panzer freigeschaltet.", "Финальная миссия Нормандии. «Першинг», Король Бокажа, перекрыл проходы между изгородями. Охоться через проломы: теряя броню, он отходит на следующую линию и зовёт подкрепление. Уничтожь его — и фронт твой: особый знак, 300 заслуг и его танк открыт."],
	"DESTRUYE A %s (ROMBO DORADO EN EL RADAR)": ["DESTROY %s (GOLD DIAMOND ON RADAR)", "DÉTRUISEZ %s (LOSANGE DORÉ SUR LE RADAR)", "DISTRUGGI %s (ROMBO DORATO SUL RADAR)", "%sを撃破せよ（レーダーの金色ダイヤ）", "DESTRÓI %s (LOSANGO DOURADO NO RADAR)", "HANCURKAN %s (BELAH KETUPAT EMAS DI RADAR)", "%s को नष्ट करो (रडार पर सुनहरा हीरा)", "ZERSTÖRE %s (GOLDENE RAUTE AUF DEM RADAR)", "УНИЧТОЖЬ %s (ЗОЛОТОЙ РОМБ НА РАДАРЕ)"],
	"FASE": ["PHASE", "PHASE", "FASE", "段階", "FASE", "FASE", "चरण", "PHASE", "ФАЗА"],
	"¡%s SE REPLIEGA! REFUERZOS EN CAMINO · REPARACIÓN +30": ["%s IS FALLING BACK! REINFORCEMENTS COMING · REPAIR +30", "%s RECULE ! RENFORTS EN ROUTE · RÉPARATION +30", "%s RIPIEGA! RINFORZI IN ARRIVO · RIPARAZIONE +30", "%sが後退！増援接近・修理+30", "%s RECUA! REFORÇOS A CAMINHO · REPARAÇÃO +30", "%s MUNDUR! BALA BANTUAN DATANG · PERBAIKAN +30", "%s पीछे हट रहा है! मदद आ रही है · मरम्मत +30", "%s WEICHT ZURÜCK! VERSTÄRKUNG KOMMT · REPARATUR +30", "%s ОТХОДИТ! ПОДКРЕПЛЕНИЕ ИДЁТ · РЕМОНТ +30"],
	"¡%s SE HA REPLEGADO A LA SIGUIENTE LÍNEA!": ["%s HAS FALLEN BACK TO THE NEXT LINE!", "%s A RECULÉ SUR LA LIGNE SUIVANTE !", "%s È RIPIEGATO SULLA LINEA SUCCESSIVA!", "%sは次の線へ後退した！", "%s RECUOU PARA A LINHA SEGUINTE!", "%s MUNDUR KE GARIS BERIKUTNYA!", "%s अगली पंक्ति में हट गया!", "%s IST AUF DIE NÄCHSTE LINIE ZURÜCKGEWICHEN!", "%s ОТОШЁЛ НА СЛЕДУЮЩУЮ ЛИНИЮ!"],
	"¡FRENTE COMPLETADO!": ["FRONT COMPLETED!", "FRONT TERMINÉ !", "FRONTE COMPLETATO!", "戦線制圧！", "FRENTE COMPLETA!", "FRONT SELESAI!", "मोर्चा पूरा!", "FRONT ABGESCHLOSSEN!", "ФРОНТ ЗАВЕРШЁН!"],
	"RECOMPENSA: CONDECORACIÓN ESPECIAL · 300 MÉRITOS · %s DESBLOQUEADO": ["REWARD: SPECIAL DECORATION · 300 MERITS · %s UNLOCKED", "RÉCOMPENSE : DÉCORATION SPÉCIALE · 300 MÉRITES · %s DÉBLOQUÉ", "RICOMPENSA: DECORAZIONE SPECIALE · 300 MERITI · %s SBLOCCATO", "報酬：特別勲章・功績300・%s解放", "RECOMPENSA: CONDECORAÇÃO ESPECIAL · 300 MÉRITOS · %s DESBLOQUEADO", "HADIAH: PENGHARGAAN KHUSUS · 300 JASA · %s TERBUKA", "इनाम: विशेष सम्मान · 300 योग्यता · %s अनलॉक", "BELOHNUNG: BESONDERE AUSZEICHNUNG · 300 VERDIENSTE · %s FREIGESCHALTET", "НАГРАДА: ОСОБЫЙ ЗНАК · 300 ЗАСЛУГ · %s ОТКРЫТ"],
	"VER UN ANUNCIO Y DESBLOQUEAR %s": ["WATCH AN AD AND UNLOCK %s", "VOIR UNE PUB ET DÉBLOQUER %s", "GUARDA UNA PUBBLICITÀ E SBLOCCA %s", "広告を見て%sを解放", "VER UM ANÚNCIO E DESBLOQUEAR %s", "TONTON IKLAN DAN BUKA %s", "विज्ञापन देखें और %s अनलॉक करें", "WERBUNG ANSEHEN UND %s FREISCHALTEN", "СМОТРЕТЬ РЕКЛАМУ И ОТКРЫТЬ %s"],
	"CORONEL: GANA LAS %d MISIONES": ["COLONEL: WIN ALL %d MISSIONS", "COLONEL : GAGNE LES %d MISSIONS", "COLONNELLO: VINCI TUTTE LE %d MISSIONI", "大佐：全%d任務に勝利", "CORONEL: VENCE AS %d MISSÕES", "KOLONEL: MENANGKAN %d MISI", "कर्नल: सभी %d मिशन जीतो", "OBERST: GEWINNE ALLE %d MISSIONEN", "ПОЛКОВНИК: ВЫИГРАЙ ВСЕ %d МИССИЙ"],
	"%d + %d MISIONES": ["%d + %d MISSIONS", "%d + %d MISSIONS", "%d + %d MISSIONI", "%d + %d任務", "%d + %d MISSÕES", "%d + %d MISI", "%d + %d मिशन", "%d + %d MISSIONEN", "%d + %d МИССИЙ"],
}

static var language: String = "es"
static var _registered: bool = false
static var _tight_fonts: Dictionary = {}
## Píxeles que se recortan arriba y abajo de cada línea con las fuentes de respaldo.
const TIGHT_SPACING: int = 5


## Activa un idioma (registra las tablas la primera vez).
static func apply(code: String) -> void:
	language = code if code in LANGUAGES else "es"
	if not _registered:
		_registered = true
		_register("en", EnglishTable.TABLE, EnglishTable.CONTEXT)
		_register("fr", FrenchTable.TABLE, FrenchTable.CONTEXT)
		_register("it", ItalianTable.TABLE, ItalianTable.CONTEXT)
		_register("ja", JapaneseTable.TABLE, JapaneseTable.CONTEXT)
		_register("pt", PortugueseTable.TABLE, PortugueseTable.CONTEXT)
		_register("id", IndonesianTable.TABLE, IndonesianTable.CONTEXT)
		_register("hi", HindiTable.TABLE, HindiTable.CONTEXT)
		_register("de", GermanTable.TABLE, GermanTable.CONTEXT)
		_register("ru", RussianTable.TABLE, RussianTable.CONTEXT)
	_update_font_fallbacks()
	TranslationServer.set_locale(language)


static func _register(locale: String, table: Dictionary, contexts: Dictionary) -> void:
	var catalog := Translation.new()
	catalog.locale = locale
	for key in table:
		catalog.add_message(StringName(key), StringName(table[key]))
	for context in contexts:
		var entries: Dictionary = contexts[context]
		for key in entries:
			catalog.add_message(StringName(key), StringName(entries[key]), StringName(context))
	TranslationServer.add_translation(catalog)


## La fuente por defecto no trae kanji, kana ni devanagari: se le añade la fuente del idioma activo
## como respaldo. Solo en esos idiomas: en los demás, esas fuentes (más altas) cambiarían la
## altura de línea de símbolos como «◀» y «▶» y las páginas de los menús dejarían de caber.
## (El cirílico, el latín ampliado y el resto ya vienen en la fuente por defecto.)
static func _update_font_fallbacks() -> void:
	var wanted_path: String = ""
	if language == "ja":
		wanted_path = JAPANESE_FONT
	elif language == "hi":
		wanted_path = DEVANAGARI_FONT
	var wanted: Font = null
	if wanted_path != "" and ResourceLoader.exists(wanted_path):
		wanted = _tight_font(wanted_path)
	var fonts: Array[Font] = [ThemeDB.fallback_font]
	var default_font: Font = ThemeDB.get_default_theme().default_font
	if default_font != null and default_font != ThemeDB.fallback_font:
		fonts.append(default_font)
	for font in fonts:
		var chain: Array[Font] = []
		for existing in font.fallbacks:
			if not _tight_fonts.values().has(existing):
				chain.append(existing)
		if wanted != null:
			chain.append(wanted)
			if language == "ja":
				chain.append(_tight_font("res://assets/fonts/NotoSansJP-Extra.otf"))
		font.fallbacks = chain


## La fuente de respaldo con el interlineado recortado: las de japonés y hindi son más altas que la
## fuente por defecto y, sin esto, las páginas de los menús dejarían de caber en la pantalla.
static func _tight_font(path: String) -> Font:
	if not _tight_fonts.has(path):
		var variation := FontVariation.new()
		variation.base_font = load(path)
		variation.spacing_top = -TIGHT_SPACING
		variation.spacing_bottom = -TIGHT_SPACING
		_tight_fonts[path] = variation
	return _tight_fonts[path]


## Traduce `message` al idioma activo.
static func t(message: String) -> String:
	if language == "es" or message.is_empty():
		return message
	if MISSION_MAP_TEXT.has(message):
		return str(MISSION_MAP_TEXT[message][LANGUAGES.find(language) - 1])
	if FRONT_BOSS_TEXT.has(message):
		return str(FRONT_BOSS_TEXT[message][LANGUAGES.find(language) - 1])
	if REWARD_TEXT.has(message):
		return str(REWARD_TEXT[message][LANGUAGES.find(language) - 1])
	return String(TranslationServer.translate(StringName(message)))


## Igual, para un texto que en español se repite con otro sentido (ver EnglishTable.CONTEXT).
static func tc(message: String, context: String) -> String:
	if language == "es" or message.is_empty():
		return message
	return String(TranslationServer.translate(StringName(message), StringName(context)))


## Carpeta de las voces del idioma activo (las de español están en assets/voice).
static func voice_dir() -> String:
	return "res://assets/voice" if language == "es" else "res://assets/voice_%s" % language
