// Test für web/online.js, web/konto.js und die Datenbank-Regeln mit zwei nachgestellten Spielern
// (Firebase-Emulator, kein echtes Konto). Das Spiel selbst wird durch ein leeres ersetzt.
// 1. firebase emulators:start --project demo-fal   (Auth 9099, Firestore 8080, Database 9000,
//    Regeln: web/firebase/firestore.rules und web/firebase/database.rules.json)
// 2. node tests/online_test.js [Ordner für Bilder]   (braucht Playwright mit Chromium)
const http=require('http'),fs=require('fs'),path=require('path');
const WEB=path.join(__dirname,'..','web');
const DB='http://127.0.0.1:9000?ns=demo-fal-default-rtdb';
const CONFIG=`window.FIREBASE_CONFIG={apiKey:"fake",authDomain:"demo-fal.firebaseapp.com",projectId:"demo-fal",testAuth:"http://127.0.0.1:9099",testFirestore:"http://127.0.0.1:8080",testDatabase:"${DB}"};`;
const SEITE='<!DOCTYPE html><meta charset=utf-8><canvas id=canvas tabindex=0></canvas><script src="firebase-config.js"></script><script src="konto.js"></script><script>window.gestartet=false;Konto.starten({startGame:async()=>{window.gestartet=true}},{});</script>';
http.createServer((q,a)=>{const n=q.url.split('?')[0].slice(1);
  if(n==='mini.html'){a.setHeader('Content-Type','text/html');return a.end(SEITE)}
  a.setHeader('Content-Type',n.endsWith('.js')?'text/javascript':n.endsWith('.html')?'text/html':'image/jpeg');
  if(n==='firebase-config.js')return a.end(CONFIG);
  fs.readFile(path.join(WEB,path.normalize('/'+n)),(e,d)=>{if(e)a.statusCode=404;a.end(d)})}).listen(8012,'127.0.0.1');
const {chromium}=require('playwright');const B='http://127.0.0.1:8012/mini.html?karte=online-';
let bad=0;const ok=(c,m)=>{console.log((c?'ok   ':'FEHLER ')+m);if(!c)bad++};
(async()=>{const b=await chromium.launch();
// Meldungen sammeln, wie Godot sie abholt
const holer=()=>{window.ev=[];setInterval(()=>{if(!window.Online)return;const t=Online.hole();if(t)ev.push(...JSON.parse(t))},30)};
const dev=async()=>{const c=await b.newContext({viewport:{width:960,height:600}});c.setDefaultTimeout(9000);await c.addInitScript(holer);const p=await c.newPage();
  p.on('console',m=>process.env.V&&console.log('  >',m.text()));p.on('pageerror',e=>{console.log('PAGEERR',e.message);bad++});return p};
const look=(p,n,a='pico')=>p.evaluate(([n,a])=>Online.ich(JSON.stringify({n,a,f:'ff8800',h:3,g:'blue'})),[n,a]);
const bis=(p,f,arg)=>p.waitForFunction(f,arg,{timeout:9000}).then(()=>true,()=>false);
const neu=async(karte,name)=>{const p=await dev();await p.goto(B+karte);await p.locator('.benutzer').fill(name);await p.locator('.passwort').fill('geheim1');await p.locator('.neu').click();
  await p.locator('.wahl button').first().click();await p.waitForFunction('window.gestartet&&window.Online');return p};
const platz=async p=>{await bis(p,()=>ev.some(e=>e[0]==='ich'));return p.evaluate(()=>ev.filter(e=>e[0]==='ich').pop()[1])};
const id=String(Date.now()).slice(-6);
const A=await dev();await A.goto(B+'rennbahn');await A.getByText('Zum Online-Spielen').waitFor();ok(!(await A.evaluate('window.gestartet')),'ohne Konto startet keine Online-Karte');await A.close();
const P=await neu('rennbahn','Anna_'+id);ok(await platz(P)===0,'erster Spieler bekommt Platz 0');
await look(P,'Anna');
const Q=await neu('rennbahn','Ben_'+id);ok(await platz(Q)===1,'zweiter Spieler bekommt Platz 1');
await look(Q,'','ranger_hauler');
ok(await bis(Q,()=>ev.some(e=>e[0]==='da'&&e[1]===0&&e[2].n==='Anna'&&e[2].f==='ff8800')),'zweiter sieht den ersten mit Name und Lack');
ok(await bis(P,id=>ev.some(e=>e[0]==='da'&&e[1]===1&&e[2].n==='Ben_'+id&&e[2].a==='ranger_hauler'),id),'ohne Namen im Profil gilt der Benutzername');
await P.evaluate(()=>Online.sende('0,1.00,2.00'));ok(await bis(Q,()=>ev.some(e=>e[0]==='pos'&&e[1]===0&&e[2]==='0,1.00,2.00')),'Lage kommt an');
// Chat
await P.evaluate(()=>Online.chat());await P.locator('.chat input').fill('Hallo <b>du</b> 😀 Arschloch');await P.locator('.chat .haupt').click();
ok(await bis(Q,()=>ev.some(e=>e[0]==='chat'&&e[1]===0&&e[2]==='Anna'&&e[3]==='Hallo <b>du</b> *********')),'Nachricht kommt an, Schimpfwort und Emoji für das Spiel ersetzt');
await P.waitForTimeout(500);ok(await P.evaluate(()=>ev.filter(e=>e[0]==='chat').length)===1,'eigene Nachricht erscheint einmal');
await Q.evaluate(()=>Online.chat());ok((await Q.locator('.zeilen').innerText()).includes('Anna: Hallo <b>du</b> 😀'),'Chat-Fenster zeigt den Text unverändert als Text');
await Q.locator('.chat input').fill('Hi Anna!');await Q.keyboard.press('Enter');ok(await bis(P,()=>document.querySelector('body > div').shadowRoot.textContent.includes('Hi Anna!')),'Antwort steht im offenen Fenster');
await P.locator('.chat input').fill('zu schnell');await P.locator('.chat .haupt').click();await P.waitForTimeout(1600);await P.locator('.chat input').fill('zweite');await P.locator('.chat .haupt').click();
ok(await bis(Q,()=>ev.some(e=>e[0]==='chat'&&e[3]==='zweite')),'weitere Nachricht nach kurzer Pause');
if(process.argv[2])await Q.screenshot({path:process.argv[2]+'/chat.png'});
await Q.locator('.leute button',{hasText:'Stumm'}).click();await P.waitForTimeout(1600);await P.locator('.chat input').fill('hörst du mich');await P.locator('.chat .haupt').click();await Q.waitForTimeout(700);
ok(!await Q.evaluate(()=>ev.some(e=>e[3]==='hörst du mich'))&&!(await Q.locator('.zeilen').innerText()).includes('Anna:'),'stumm geschaltet: nichts mehr zu lesen');
await Q.locator('.leute button',{hasText:'Melden'}).click();await Q.locator('.wahl button').first().click();await Q.getByText('Gemeldet').waitFor();ok(true,'Melden landet beim Admin');await Q.locator('.wahl button').click();
await Q.locator('.chat .zu').click();await P.keyboard.press('Escape');ok(await P.locator('.chat').count()===0,'Esc schließt den Chat');
// Rennen
const s=await P.evaluate(()=>{const s=Date.now()+2500;Online.rennen(s);Online.mitfahren(s);return s});await Q.waitForTimeout(300);
await Q.evaluate(s=>Online.mitfahren(s),s);
ok(await bis(P,s=>ev.some(e=>e[0]==='rennen'&&e[1]===s&&e[2]===0)&&ev.some(e=>e[0]==='fahrer'&&e[1]===1&&e[2]===s&&e[3]===0),s),'angesagtes Rennen mit zwei Fahrern');
await Q.evaluate(()=>Online.rennen(Date.now()+9000));await Q.waitForTimeout(400);
ok(await P.evaluate(()=>ev.filter(e=>e[0]==='rennen').pop()[1])===s,'angesagtes Rennen kann niemand überschreiben');
await Q.evaluate(()=>Online.ziel(Date.now()));await Q.evaluate(()=>Online.ziel(-1));ok(await bis(P,()=>ev.some(e=>e[0]==='fahrer'&&e[1]===1&&e[3]===-1)),'aufgeben kommt an');
ok(!await P.evaluate(()=>ev.some(e=>e[0]==='fahrer'&&e[1]===1&&e[3]>0)),'Zielzeit gleich nach dem Start wird abgelehnt');
// Regeln: was ein fremdes Programm nicht darf
const darf=(p,pfad,wert)=>p.evaluate(([pfad,wert])=>firebase.app().database(FIREBASE_CONFIG.testDatabase).ref('online/rennbahn/1/'+pfad).set(wert).then(()=>true,()=>false),[pfad,wert]);
ok(!await darf(Q,'spieler/0',{u:'x',k:'k',n:'Dieb',a:'pico',h:0})&&!await darf(Q,'spieler/0',null),'fremder Platz gesperrt');
ok(!await darf(Q,'pos/0','x')&&!await darf(Q,'fahrer/0',null),'fremde Lage und fremdes Rennen gesperrt');
ok(!await darf(Q,'pos/1','x'.repeat(200))&&!await darf(Q,'chat/1',{t:'x',z:1}),'zu lange Lage und falsche Uhrzeit abgelehnt');
ok(!await darf(Q,'spieler/8',{u:await Q.evaluate(()=>firebase.auth().currentUser.uid),k:'k',n:'x',a:'pico',h:0})&&!await darf(Q,'sonst',1),'kein neunter Platz, nichts daneben');
ok((await fetch('http://127.0.0.1:9000/online/rennbahn/1.json?ns=demo-fal-default-rtdb')).status===401,'ohne Anmeldung ist nichts lesbar');
// Leitung weg und wieder da
await Q.evaluate(()=>firebase.app().database(FIREBASE_CONFIG.testDatabase).goOffline());ok(await bis(P,()=>ev.some(e=>e[0]==='weg'&&e[1]===1)),'wer die Verbindung verliert, verschwindet');
await P.evaluate(()=>{ev=[]});await Q.evaluate(()=>firebase.app().database(FIREBASE_CONFIG.testDatabase).goOnline());
ok(await bis(P,()=>ev.some(e=>e[0]==='da'&&e[1]===1))&&await bis(Q,()=>ev.some(e=>e[0]==='status'&&e[1]==='da')),'und ist danach wieder da');
// Andere Karte, voller Raum
const R=await neu('stadt','Cleo_'+id);ok(await platz(R)===0,'andere Karte, eigener Raum');await R.close();
ok(!await P.evaluate(()=>ev.some(e=>e[0]==='da'&&e[2].n.startsWith('Cleo'))),'Spieler anderer Karten tauchen nicht auf');
await fetch('http://127.0.0.1:9000/online/rennbahn/1/spieler.json?ns=demo-fal-default-rtdb',{method:'PATCH',headers:{Authorization:'Bearer owner'},body:JSON.stringify(Object.fromEntries([2,3,4,5,6,7].map(i=>[i,{u:'u'+i,k:'k',n:'Voll'+i,a:'pico',h:0}])))});
const V=await neu('rennbahn','Dora_'+id);await platz(V);ok(await V.evaluate(()=>ev.find(e=>e[0]==='ich').join())==='ich,0,2','Raum voll: weiter im nächsten Raum');
// Zweiter Tab mit demselben Konto
const V2=await V.context().newPage();await V2.goto(B+'rennbahn');ok(await platz(V2)===0&&await bis(V,()=>ev.some(e=>e[0]==='status'&&e[1]==='fehler')),'zweiter Tab übernimmt den Platz');
await V.close();await V2.waitForTimeout(600);
const da=await(await fetch('http://127.0.0.1:9000/online/rennbahn/2/spieler.json?ns=demo-fal-default-rtdb',{headers:{Authorization:'Bearer owner'}})).json();
ok(JSON.stringify(da).includes('Dora'),'geschlossener alter Tab nimmt den Platz nicht mit');
for(const p of [P,Q,V2])await p.close();
await fetch('http://127.0.0.1:9000/online.json?ns=demo-fal-default-rtdb',{method:'DELETE',headers:{Authorization:'Bearer owner'}});
console.log('FEHLER:',bad||'keine');await b.close();process.exit(bad?1:0)})().catch(e=>{console.log('ABBRUCH',e.message);process.exit(1)});
