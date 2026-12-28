// Test für den Admin-Bereich (web/admin.js) mit nachgestellten Google-Konten, kein echtes Konto.
// 1. firebase emulators:start --project demo-fal   (Auth auf 9099, Firestore auf 8080, Regeln: web/firebase/firestore.rules)
// 2. node tests/admin_test.js [ordner für bilder]   (braucht Playwright mit Chromium)
// Das Spiel ist hier nur eine kleine Seite, die Aufträge zählt. Wie sie wirken, prüft tests/admin_test.gd.
const http=require('http'),fs=require('fs'),path=require('path'),{execFileSync}=require('child_process');
const WEB=path.join(__dirname,'..','web'),BILDER=process.argv[2];
const AUTOS=path.join(require('os').tmpdir(),'fal_autos.json');
execFileSync('python3',[path.join(__dirname,'..','tools','build_admin_data.py'),AUTOS]);
const CONFIG='window.FIREBASE_CONFIG={apiKey:"fake",authDomain:"demo-fal.firebaseapp.com",projectId:"demo-fal",testAuth:"http://127.0.0.1:9099",testFirestore:"http://127.0.0.1:8080",testTakt:1500};';
const SPIEL=`<!DOCTYPE html><meta charset=utf-8><canvas id=canvas></canvas><script src="firebase-config.js"></script><script src="konto.js"></script><script>
window.gestartet=false;window.bekommen=[];window.hole=()=>{const a=JSON.parse(Konto.auftraege());if(a.length){bekommen.push(...a);Konto.speichern(Konto.laden().slice(5)+"\\n[test]\\n\\nn"+Date.now()+"=1\\n")}};
Konto.starten({startGame:async()=>{hole();Konto.beiAuftrag(hole);window.gestartet=true}},{});</script>`;
http.createServer((q,a)=>{const n=q.url.split('?')[0].slice(1)||'index.html';
  if(n==='mini.html'){a.setHeader('Content-Type','text/html');return a.end(SPIEL)}
  a.setHeader('Content-Type',n.endsWith('.js')?'text/javascript':n.endsWith('.html')?'text/html':n.endsWith('.jpg')?'image/jpeg':'text/plain');
  if(n==='firebase-config.js')return a.end(CONFIG);
  fs.readFile(n==='autos.json'?AUTOS:path.join(WEB,path.normalize('/'+n)),(e,d)=>{if(e)a.statusCode=404;a.end(d)})}).listen(8012,'127.0.0.1');
const {chromium}=require('playwright');const B='http://127.0.0.1:8012/',FS='http://127.0.0.1:8080/';
let bad=0;const ok=(c,m)=>{console.log((c?'ok   ':'FEHLER ')+m);if(!c)bad++};
// Ein Spielstand, wie Godot ihn schreibt
// Mia hat heute gespielt, die anderen zuletzt an einem früheren Tag
const HEUTE=(d=>[d.getFullYear(),d.getMonth()+1,d.getDate()].map(n=>String(n).padStart(2,"0")).join("-"))(new Date());
const S=(geld,name)=>`[player]\n\nmoney=${geld}\nowned=["pico", "ranger", "vortex_gt"]\ncurrent="ranger"\nraces_won=2\nshirts=[0, 3]\nskills={\n"health": 2\n}\nprofile={\n"bild": "",\n"name": "${name}"\n}\n\n[laps]\n\nbest=-1.0\n\n[cars]\n\ntuning={\n"ranger": {\n"color": Color(0.1, 0.2, 0.3, 1),\n"power": 3,\n"tires": "standard",\n"tires_owned": ["standard"]\n}\n}\ngarage_slots=4\n\n[bank]\n\nsavings=1234.5\n\n[quests]\n\ndata={\n"text": "Er sagt \\"Hallo\\" = [x]\nzweite Zeile",\n"list": Array[int]([1, 2]),\n"leer": null\n}\n\n[stats]\n\ndata={\n"best_lap": 83.456,\n"busts": 17.0,\n"drive_km": 1412.62,\n"last_day": "${name==='Mia'?HEUTE:'2020-01-01'}",\n"since": "2026-12-24",\n"time_today": 4500.5,\n"time": 45296.5\n}\n`;
const stub=(id,name)=>`window.addEventListener('load',()=>{const t=setInterval(()=>{if(window.firebase&&firebase.auth&&firebase.auth.Auth){clearInterval(t);firebase.auth.Auth.prototype.signInWithPopup=function(){return this.signInWithCredential(firebase.auth.GoogleAuthProvider.credential(JSON.stringify({sub:'${id}',email:'${id}@test.de',name:'${name} Test',email_verified:true})))}}},20)})`;
const regeln=async t=>{const r=await fetch('http://127.0.0.1:8080/emulator/v1/projects/demo-fal:securityRules',{method:'PUT',body:JSON.stringify({rules:{files:[{name:'firestore.rules',content:t}]}})});if(!r.ok)throw new Error('Regeln: '+await r.text())};
(async()=>{
await fetch(FS+'emulator/v1/projects/demo-fal/databases/(default)/documents',{method:'DELETE'});
const vorlage=fs.readFileSync(path.join(WEB,'firebase','firestore.rules'),'utf8');await regeln(vorlage);
const b=await chromium.launch(),z=Date.now();
const dev=async(id,name,opt)=>{const c=await b.newContext(opt);c.setDefaultTimeout(9000);await c.addInitScript(stub(id+z,name));const p=await c.newPage();p.on('pageerror',e=>{console.log('PAGEERR',e.message);bad++});if(process.env.V)p.on('console',m=>console.log('  >',m.text()));return p};
const start=async p=>{await p.goto(B+'mini.html');await p.waitForFunction('window.gestartet',null,{timeout:15000})};
const spieler=async(id,name,geld)=>{const p=await dev(id,name);await start(p);await p.evaluate(()=>Konto.oeffnen('{"name":"","bild":""}'));await p.locator('.google').click();await p.locator('.raus').waitFor();await p.locator('.ende .haupt').click();await p.evaluate(t=>Konto.speichern(t),S(geld,name));return p};
const bild=async(p,n)=>{if(BILDER)await p.screenshot({path:path.join(BILDER,n+'.png')})};
const P=await spieler('p','Mia',5000),Q=await spieler('q','Ben',777000);
const lade=p=>p.evaluate(()=>Konto.laden());
await P.waitForTimeout(2500);
// Admin: Startseite, erst ohne Rechte
const A=await dev('admin','Andi',{viewport:{width:1024,height:768},deviceScaleFactor:2});
await A.goto(B);await A.locator('#konto').click();await A.locator('.google').click();await A.locator('.raus').waitFor();await A.locator('.ende .haupt').click();
await A.waitForTimeout(600);ok(await A.locator('#admin').isHidden(),'ohne Regeln kein Admin-Knopf');
await A.goto(B+'?admin');await A.locator('#admin').click();
const text=await A.locator('pre').innerText();await bild(A,'einrichten');
ok(!text.includes('ADMIN_NUTZER_ID'),'Regeln enthalten die Nutzer-ID');
await A.getByRole('button',{name:'Fertig, prüfen'}).click();await A.getByText('Noch nicht freigeschaltet').waitFor();
await regeln(text);
await A.getByRole('button',{name:'Fertig, prüfen'}).click();await A.locator('.spieler').first().waitFor();
await A.goto(B);await A.locator('#admin').waitFor();await bild(A,'startseite');ok(true,'Admin-Knopf auf der Startseite');
await A.locator('#admin').click();await A.locator('.spieler').first().waitFor();
const l=await A.locator('.liste').innerText();await bild(A,'liste');
ok(l.includes('Mia')&&l.includes('777.000 $')&&l.includes('3 Autos')&&l.includes('(du)'),'Liste: '+l.replace(/\n/g,' | '));
ok(l.includes('Spielzeit: 12 Std. 34 Min.'),'Spielzeit in der Liste');
ok(/Mia[^]*Heute gespielt: 1 Std\. 15 Min\./.test(await A.locator('.spieler',{hasText:'Mia'}).innerText())&&(await A.locator('.spieler',{hasText:'Ben'}).innerText()).includes('Heute gespielt: 0 Min.'),'heutige Spielzeit in der Liste, früherer Tag zählt nicht');
await A.locator('.spieler',{hasText:'Mia'}).click();
const st=(await A.locator('.werte').innerText()).replace(/\n+/g,' ');
ok(['Heute gespielt 1 Std. 15 Min.','Gesamtspielzeit 12 Std. 34 Min.','Von der Polizei geschnappt 17','Gefahren 1.412,6 km','Beste Runde 1:23,46','Rennen gewonnen 0'].every(t=>st.includes(t))&&await A.getByText('Gezählt seit dem 24.12.2026').isVisible(),'Statistik: '+st);await bild(A,'statistik');
await A.getByLabel('Geld ($)').fill('abc');await A.getByRole('button',{name:'Werte speichern'}).click();ok(await A.getByText('Geld ($): Erlaubt sind').isVisible(),'falsche Eingabe wird erklärt');
await A.getByLabel('Geld ($)').fill('123.456.789');await A.getByLabel('Gesundheit (Stufe)').fill('4');
await A.getByRole('button',{name:'Werte speichern'}).click();await A.getByText('Gespeichert.').waitFor();
await P.waitForFunction('bekommen.length===2');
ok(JSON.stringify(await P.evaluate('bekommen'))==='[{"art":"wert","feld":"geld","wert":123456789},{"art":"wert","feld":"health","wert":4}]','laufendes Spiel bekommt beide Änderungen in Reihenfolge');
await P.waitForTimeout(3500);ok(await P.evaluate('bekommen.length')===2,'jede nur einmal');
await start(P);ok(await P.evaluate('bekommen.length')===0,'auch nach Neuladen nicht noch einmal');
ok((await lade(P)).includes('[test]'),'Spielstand nach der Änderung liegt im Konto');
// Spieler nicht da: Änderung wartet, Zurücknehmen geht
await P.goto('about:blank');
await A.getByRole('button',{name:'Zurück',exact:true}).click();await A.locator('.spieler',{hasText:'Mia'}).click();
const loesche=async n=>{await A.locator('.zeile',{hasText:n}).getByRole('button',{name:'Löschen'}).click();await A.locator('.wahl button').first().click();await A.getByText(n+' ist gelöscht.').waitFor()};
await bild(A,'spieler');
await loesche('Ranger Tourer');await loesche('Vortex GT');
ok(await A.getByText('Autos (1)').isVisible()&&await A.locator('.zeile',{hasText:'Ranger Tourer löschen'}).isVisible(),'gelöschte Autos weg, Änderung wartet');
await bild(A,'wartet');
await A.locator('.zeile',{hasText:'Vortex GT löschen'}).getByRole('button',{name:'Zurücknehmen'}).click();await A.getByText('Zurückgenommen.').waitFor();
ok(await A.getByText('Autos (2)').isVisible(),'zurückgenommen, Auto wieder da');
// Browser geht direkt nach dem Ausführen zu: trotzdem nur einmal
await P.route('**:commit',r=>r.abort());await P.goto(B+'mini.html');await P.waitForFunction('bekommen.length===1');
ok(await P.evaluate('bekommen[0].art+bekommen[0].auto')==='auto_wegranger','beim nächsten Start ausgeführt');
await P.unroute('**:commit');await start(P);ok(await P.evaluate('bekommen.length')===0,'ohne Netz beim Speichern: nicht doppelt');
// Zurücknehmen kurz nachdem das Spiel den Auftrag schon hat: Speichern darf nicht hängen bleiben
await P.route('**:commit',r=>r.abort());
await A.getByRole('button',{name:'Alle Autos reparieren'}).click();await A.getByText('Autos repariert.').waitFor();
await P.waitForFunction('bekommen.length===1');await A.locator('.zeile',{hasText:'reparieren'}).getByRole('button',{name:'Zurücknehmen'}).click();await A.getByText('Zurückgenommen.').waitFor();
await P.unroute('**:commit');await P.waitForTimeout(2500);
ok(await P.evaluate(()=>!JSON.parse(localStorage.getItem(Object.keys(localStorage).find(k=>k.startsWith('fl_konto_')))).schmutzig),'Speichern geht nach Zurücknehmen weiter');
// An alle
await A.getByRole('button',{name:'Zurück',exact:true}).click();await A.getByLabel('Geld für alle').fill('5000');await A.getByRole('button',{name:'Geld schenken'}).click();await A.locator('.wahl button').first().click();await A.getByText('Alle bekommen 5.000 $.').waitFor();
await Q.waitForFunction('bekommen.length===1');await P.waitForFunction('bekommen.length===2');ok(true,'Geld an alle kommt an');
// Nachrichten an den Admin
const schreibe=async(p,t)=>{await p.evaluate(()=>Konto.schreibeAdmin());await p.locator('textarea').fill(t);await p.getByRole('button',{name:'Senden'}).click()};
await schreibe(P,'   ');ok(await P.getByText('Schreib zuerst').isVisible(),'leere Nachricht geht nicht');await P.getByRole('button',{name:'Abbrechen'}).click();
await P.evaluate(()=>Konto.schreibeAdmin());await P.locator('textarea').fill('Mein Auto <b>klemmt</b>!');await bild(P,'schreiben');await P.getByRole('button',{name:'Senden'}).click();await P.getByText('Deine Nachricht ist beim Admin').waitFor();await P.getByRole('button',{name:'OK'}).click();
for(let i=2;i<=5;i++){await schreibe(P,'Nachricht '+i);await P.getByRole('button',{name:'OK'}).click()}
await schreibe(P,'zu viel');await P.getByText('Du hast schon 5 Nachrichten').waitFor();ok(true,'höchstens 5 ungelöschte Nachrichten');await P.getByRole('button',{name:'Abbrechen'}).click();
await A.goto(B);await A.getByRole('button',{name:'Admin (5)'}).click();await A.getByText('Nachrichten an dich (5)').waitFor();await bild(A,'post');
const brief=A.locator('.zeile',{hasText:'Mein Auto <b>klemmt</b>!'});ok((await brief.innerText()).includes('Mia'),'Nachricht kommt mit Namen an');
await brief.getByRole('button',{name:'Antworten'}).click();await A.keyboard.type('Ist repariert');await A.getByRole('button',{name:'Senden'}).click();await A.getByText('Nachricht ist unterwegs.').waitFor();
await P.waitForFunction('bekommen.some(a=>a.text==="Ist repariert")');ok(true,'Antwort kommt im Spiel an');
await brief.getByRole('button',{name:'Löschen'}).click();await A.getByText('Nachricht gelöscht.').waitFor();
await schreibe(P,'wieder Platz');await P.getByText('Deine Nachricht ist beim Admin').waitFor();ok(true,'nach dem Löschen geht wieder eine');
// Regeln von vorher, ohne Nachrichten: Admin-Bereich geht weiter und bietet die neuen an
await regeln(text.replace('match /post/','match /altepost/'));await A.goto(B);await A.locator('#admin').click();await A.locator('.spieler').first().waitFor();
await schreibe(Q,'Hallo');await Q.getByText('noch nicht freigeschaltet').waitFor();
await A.getByRole('button',{name:'Regeln erneuern'}).click();await bild(A,'erneuern');await A.getByRole('button',{name:'Fertig, prüfen'}).click();await A.getByText('Noch nicht freigeschaltet').waitFor();
await regeln(await A.locator('pre').innerText());await A.getByRole('button',{name:'Fertig, prüfen'}).click();await A.getByText('Nachrichten an dich (5)').waitFor();ok(true,'Regeln erneuern');
const gastSeite=await dev('gast','Gast');await start(gastSeite);await gastSeite.evaluate(()=>Konto.schreibeAdmin());await gastSeite.getByRole('button',{name:'Zur Anmeldung'}).click();ok(await gastSeite.locator('.google').isVisible(),'ohne Konto zur Anmeldung');
// Spielen nur mit Anmeldung
await gastSeite.locator('.ende .haupt').click();
await A.getByRole('button',{name:'Sperren'}).click();await bild(A,'sperren');await A.locator('.wahl button').first().click();await A.getByText('Nur wer angemeldet ist').waitFor();
await gastSeite.getByText('Zum Spielen brauchst du ab jetzt').waitFor({timeout:25000});await gastSeite.getByRole('button',{name:'Zur Anmeldung'}).click();
await gastSeite.getByText('Zum Spielen brauchst du gerade').waitFor();ok(!await gastSeite.evaluate('gestartet'),'gesperrt: ohne Konto startet das Spiel nicht');await bild(gastSeite,'gesperrt');
await gastSeite.keyboard.press('Escape');ok(await gastSeite.locator('.google').isVisible(),'Fenster lässt sich nicht wegklicken');
await gastSeite.locator('.google').click();await gastSeite.waitForFunction('window.gestartet',null,{timeout:9000});ok((await lade(gastSeite)).startsWith('text:'),'nach dem Anmelden startet das Spiel mit Konto');
await start(P);ok(true,'Angemeldete spielen wie immer');
const ohne=await dev('ohne','Ohne');await ohne.goto(B+'mini.html');await ohne.getByText('Zum Spielen brauchst du gerade').waitFor();
await ohne.route('**/einstellungen/**',r=>r.abort());await ohne.reload();await ohne.getByText('Zum Spielen brauchst du gerade').waitFor();ok(true,'ohne Netz gilt die letzte Einstellung');await ohne.unroute('**/einstellungen/**');
await A.getByRole('button',{name:'Wieder erlauben'}).click();await A.getByText('Jeder kann spielen').waitFor();await start(ohne);ok(await lade(ohne)==='datei','wieder erlaubt: ohne Konto geht es');
// Sperren und entsperren
await regeln(text.replace('match /gesperrt/','match /altgesperrt/'));
const sieh=async n=>{await A.goto(B);await A.locator('#admin').click();await A.locator('.spieler',{hasText:n}).click()};
await sieh('Mia');await A.getByRole('button',{name:'Spieler sperren'}).click();await A.getByText('Dafür fehlen noch neue Regeln').waitFor();ok(true,'alte Regeln: Sperren wird erklärt');
await start(P);ok(true,'alte Regeln: Spielen geht normal');await regeln(text);
await sieh('(du)');ok(await A.getByRole('button',{name:'Spieler sperren'}).count()===0,'sich selbst sperren geht nicht');
await sieh('Mia');await P.evaluate(t=>Konto.speichern(t),S(8118,'Mia'));
await A.getByRole('button',{name:'Spieler sperren'}).click();await A.locator('.wahl button').first().click();await A.getByText('Mia ist gesperrt.').waitFor();await A.getByRole('button',{name:'Spieler entsperren'}).scrollIntoViewIfNeeded();await bild(A,'gesperrt_admin');
// Der Spieler merkt nur, dass es nicht fertig lädt: kein Fenster, kein Text
const haengt=async()=>{await P.waitForFunction('!window.gestartet&&!!window.Konto&&!!Konto.angemeldet()');await P.waitForTimeout(3500);return P.evaluate(()=>!gestartet&&!window.Online&&document.body.innerText.trim()===''&&[...document.querySelectorAll('*')].every(e=>!e.shadowRoot))};
ok(await haengt(),'laufendes Spiel endet, ohne Hinweis');
await P.goto(B+'mini.html?karte=online-stadt');ok(await haengt(),'auch online gesperrt');
await P.route('**/gesperrt/**',r=>r.abort());await P.goto(B+'mini.html');ok(await haengt(),'ohne Netz gilt die letzte Sperre');await P.unroute('**/gesperrt/**');
await A.getByRole('button',{name:'Zurück',exact:true}).click();ok((await A.locator('.spieler',{hasText:'Mia'}).innerText()).includes('Gesperrt')&&!(await A.locator('.spieler',{hasText:'Ben'}).innerText()).includes('Gesperrt'),'Liste zeigt die Sperre');
await start(Q);ok(true,'andere spielen weiter');
await A.locator('.spieler',{hasText:'Mia'}).click();ok(await A.locator('.zeile',{hasText:'sperre'}).count()===0,'Sperre steht nicht unter den wartenden Änderungen');
await A.getByRole('button',{name:'Spieler entsperren'}).click();await A.getByText('Mia kann wieder spielen.').waitFor();
await P.waitForFunction('window.gestartet');ok((await lade(P)).includes('money=8118'),'entsperrt: Spiel startet von allein, letzter Fortschritt ist da');
ok(await P.evaluate('bekommen.length')===0,'kein Rest der Sperre im Spiel');
// Konto löschen
await regeln(text.replace('match /geloescht/','match /altgeloescht/'));
const L=await spieler('l','Leo',4242);await L.waitForTimeout(1800);const lUid=await L.evaluate(()=>firebase.auth().currentUser.uid);
await schreibe(L,'Tschüss');await L.getByRole('button',{name:'OK'}).click();
const oeffne=async n=>{await A.goto(B);await A.locator('#admin').click();await A.locator('.spieler',{hasText:n}).click()};
await oeffne('Leo');await A.getByRole('button',{name:'Konto löschen'}).click();await A.getByText('Dafür fehlen noch neue Regeln').waitFor();ok(true,'alte Regeln: Löschen wird erklärt');
await A.getByRole('button',{name:'Zurück',exact:true}).click();ok(await A.getByRole('button',{name:'Regeln erneuern'}).isVisible()&&await A.getByRole('button',{name:'Sperren'}).isVisible(),'alte Regeln: Rest geht weiter');
await regeln(text);await oeffne('(du)');ok(await A.getByRole('button',{name:'Konto löschen'}).count()===0,'eigenes Konto nicht löschbar');
await oeffne('Leo');await A.getByRole('button',{name:'Konto löschen'}).click();await bild(A,'loeschen');await A.getByRole('button',{name:'Abbrechen'}).click();ok(await A.getByText('Autos (3)').isVisible(),'Löschen abgebrochen');
// Zweites Gerät mit altem Stand, ist beim Löschen aus
const lager=await L.context().storageState({indexedDB:true});
const hof=FS+'v1/projects/demo-fal/databases/(default)/documents/fortschritt/'+await L.evaluate(()=>firebase.auth().currentUser.uid)+'/spiele/farm-tycoon',chef={headers:{Authorization:'Bearer owner'}};
await fetch(hof,{method:'PATCH',...chef,body:'{"fields":{"text":{"stringValue":"{}"}}}'});const vorher=(await fetch(hof,chef)).status;
await A.getByRole('button',{name:'Konto löschen'}).click();await A.locator('.wahl button').first().click();await A.getByText('Das Konto von Leo ist gelöscht.').waitFor();
ok(vorher===200&&(await fetch(hof,chef)).status===404,'Fortschritt der anderen Spiele auch gelöscht');
ok(await A.locator('.spieler',{hasText:'Leo'}).count()===0&&await A.getByText('Tschüss').count()===0,'Spieler und Nachricht aus der Liste weg');
await L.evaluate(t=>Konto.speichern(t),S(9999,'Leo'));await L.getByText('Der Admin hat dieses Konto').waitFor();await bild(L,'geloescht');
await L.evaluate('window.alt=1');await L.getByRole('button',{name:'OK'}).click();await L.waitForFunction('!window.alt&&window.gestartet');ok(await lade(L)==='text:'&&!await L.evaluate(()=>Konto.angemeldet()),'laufendes Spiel wird abgemeldet und lädt nichts wieder hoch');
const c2=await b.newContext({storageState:lager});c2.setDefaultTimeout(9000);const L2=await c2.newPage();await L2.goto(B+'mini.html');
const zweit=await Promise.race([L2.getByText('Der Admin hat dieses Konto').waitFor().then(()=>'abgemeldet'),L2.waitForFunction('window.gestartet&&!Konto.angemeldet()').then(()=>'gast')]);ok(!await L2.evaluate(()=>!!firebase.auth().currentUser),'zweites Gerät ist auch abgemeldet: '+zweit);
await oeffne('Ben');await A.getByRole('button',{name:'Zurück',exact:true}).click();ok(await A.locator('.spieler',{hasText:'Leo'}).count()===0,'Konto bleibt gelöscht');
await L.evaluate(()=>Konto.oeffnen('{"name":"","bild":""}'));await L.locator('.google').click();await L.locator('.raus').waitFor();
ok(await L.evaluate(()=>firebase.auth().currentUser.uid)!==lUid&&!(await lade(L)).includes('9999'),'neu anmelden gibt ein neues, leeres Konto');
// Anmeldung zu alt zum Löschen des Zugangs: abgemeldet, beim nächsten Anmelden klappt es
const T=await spieler('t','Tom',3131);await T.waitForTimeout(1800);const tUid=await T.evaluate(()=>firebase.auth().currentUser.uid);
await T.route('**/accounts:delete**',r=>r.fulfill({status:400,contentType:'application/json',body:'{"error":{"code":400,"message":"CREDENTIAL_TOO_OLD_LOGIN_AGAIN"}}'}));
await oeffne('Tom');await A.getByRole('button',{name:'Konto löschen'}).click();await A.locator('.wahl button').first().click();await A.getByText('Das Konto von Tom ist gelöscht.').waitFor();
await start(T).catch(()=>{});await T.getByText('Der Admin hat dieses Konto').waitFor();await T.evaluate('window.alt=1');await T.getByRole('button',{name:'OK'}).click();await T.waitForFunction('!window.alt&&window.gestartet');
await T.unroute('**/accounts:delete**');const an=async()=>{await T.evaluate(()=>Konto.oeffnen('{"name":"","bild":""}'));await T.locator('.google').click()};
await an();await T.getByText('Der Admin hat dieses Konto').waitFor();await T.evaluate('window.alt=1');await T.getByRole('button',{name:'OK'}).click();await T.waitForFunction('!window.alt&&window.gestartet');
await an();await T.locator('.raus').waitFor();ok(await T.evaluate(()=>firebase.auth().currentUser.uid)!==tUid,'alte Anmeldung: Zugang verschwindet beim nächsten Anmelden');
// Andere Spieler haben keine Rechte
const rechte=await Q.evaluate(async([FS,mia])=>{const u=firebase.auth().currentUser,h={Authorization:'Bearer '+await u.getIdToken(),'Content-Type':'application/json'},D='projects/demo-fal/databases/(default)/documents';
  const g=async p=>(await fetch(FS+'v1/'+D+p,{headers:h})).status, c=async w=>(await fetch(FS+'v1/'+D+':commit',{method:'POST',headers:h,body:JSON.stringify({writes:[w]})})).status;
  return {liste:await g('/spielstaende'),auftraege:await g('/auftraege'),post:await g('/post'),fremdePost:await c({update:{name:D+'/post/fremd_0',fields:{uid:{stringValue:u.uid},text:{stringValue:'x'}}}}),falscherName:await c({update:{name:D+'/post/'+u.uid+'_1',fields:{uid:{stringValue:'fremd'},text:{stringValue:'x'}}}}),zuViel:await c({update:{name:D+'/post/'+u.uid+'_5',fields:{uid:{stringValue:u.uid},text:{stringValue:'x'}}}}),admin:await g('/admin/zugang'),
    anlegen:await c({update:{name:D+'/auftraege/x',fields:{uid:{stringValue:u.uid},text:{stringValue:'{"art":"geld_plus","wert":9}'}}}}),
    sperren:await c({update:{name:D+'/gesperrt/'+mia,fields:{}}}),entsperren:await c({delete:D+'/gesperrt/'+u.uid}),sperrliste:await g('/gesperrt'),
    loeschen:await c({update:{name:D+'/geloescht/'+u.uid,fields:{}}}),fremderStand:await c({delete:D+'/spielstaende/'+mia}),
    einstellung:await c({update:{name:D+'/einstellungen/spiel',fields:{nurMitKonto:{booleanValue:true}}}}),rechte:await c({update:{name:D+'/admin/zugang',fields:{}}})}},[FS,await P.evaluate(()=>firebase.auth().currentUser.uid)]);
ok(Object.values(rechte).every(s=>s===403),'Spieler ohne Rechte: '+JSON.stringify(rechte));
await Q.goto(B);await Q.waitForFunction('Konto.angemeldet()');await Q.waitForTimeout(800);ok(await Q.locator('#admin').isHidden(),'anderer Spieler sieht keinen Admin-Knopf');
const gast=(await fetch(FS+'v1/projects/demo-fal/databases/(default)/documents/spielstaende')).status;ok(gast===403,'ohne Anmeldung gesperrt');
const H=await A.context().newPage();await H.setViewportSize({width:390,height:844});await H.goto(B);await H.locator('#admin').click();await H.locator('.spieler',{hasText:'Ben'}).click();
ok(await H.evaluate(()=>document.documentElement.scrollWidth<=390),'passt aufs Handy');await bild(H,'handy');
console.log('FEHLER:',bad||'keine');await b.close();process.exit(bad?1:0)})().catch(e=>{console.log('ABBRUCH',e.message);process.exit(1)});
