// Test für web/konto.js mit nachgestelltem Google-Konto (Firebase-Emulator, kein echtes Konto).
// Das Google-Fenster selbst wird dabei übersprungen.
// 1. firebase emulators:start --project demo-fal   (Auth auf 9099, Firestore auf 8080, Regeln: web/firebase/firestore.rules)
// 2. node tests/konto_test.js   (braucht Playwright mit Chromium)
const http=require('http'),fs=require('fs'),path=require('path');
const WEB=path.join(__dirname,'..','web');
const CONFIG='window.FIREBASE_CONFIG={apiKey:"fake",authDomain:"demo-fal.firebaseapp.com",projectId:"demo-fal",testAuth:"http://127.0.0.1:9099",testFirestore:"http://127.0.0.1:8080"};';
const SEITE='<!DOCTYPE html><meta charset=utf-8><canvas id=canvas></canvas><script src="firebase-config.js"></script><script src="konto.js"></script><script>window.gestartet=false;Konto.starten({startGame:async()=>{window.gestartet=true}},{});</script>';
http.createServer((q,a)=>{const n=q.url.split('?')[0].slice(1);
  if(n==='mini.html'){a.setHeader('Content-Type','text/html');return a.end(SEITE)}
  a.setHeader('Content-Type',n.endsWith('.js')?'text/javascript':n.endsWith('.html')?'text/html':'image/jpeg');
  if(n==='firebase-config.js')return a.end(CONFIG);
  fs.readFile(path.join(WEB,path.normalize('/'+n)),(e,d)=>{if(e)a.statusCode=404;a.end(d)})}).listen(8011,'127.0.0.1');
const {chromium}=require('playwright');const B='http://127.0.0.1:8011/';
let bad=0;const ok=(c,m)=>{console.log((c?'ok   ':'FEHLER ')+m);if(!c)bad++};
const S=(m,a='"pico"')=>`[player]\n\nmoney=${m}\nowned=[${a}]\nraces_won=0\n`;
const stub=id=>`window.addEventListener('load',()=>{const t=setInterval(()=>{if(window.firebase&&firebase.auth&&firebase.auth.Auth){clearInterval(t);firebase.auth.Auth.prototype.signInWithPopup=function(){return this.signInWithCredential(firebase.auth.GoogleAuthProvider.credential(JSON.stringify({sub:'${id}',email:'${id}@test.de',name:'Test ${id}',email_verified:true})))}}},20)})`;
(async()=>{const b=await chromium.launch();
const dev=async id=>{const c=await b.newContext();c.setDefaultTimeout(9000);await c.addInitScript(stub(id));const p=await c.newPage();p.on('console',m=>process.env.V&&console.log('  >',m.text()));p.on('pageerror',e=>{console.log('PAGEERR',e.message);bad++});p.c=c;return p};
const start=async p=>{await p.goto(B+'mini.html');await p.waitForFunction('window.gestartet',null,{timeout:15000})};
const save=(p,t)=>p.evaluate(t=>Konto.speichern(t),t), load=p=>p.evaluate(()=>Konto.laden());
const login=async p=>{await p.evaluate(()=>Konto.oeffnen('{"name":"","bild":""}'));await p.locator('.google').click({timeout:8000})};
const flush=p=>p.evaluate(()=>{Object.defineProperty(document,'visibilityState',{value:'hidden',configurable:true});document.dispatchEvent(new Event('visibilitychange'));}).then(()=>p.waitForTimeout(700));
const wake=p=>p.evaluate(()=>{Object.defineProperty(document,'visibilityState',{value:'visible',configurable:true});document.dispatchEvent(new Event('visibilitychange'));}).then(()=>p.waitForTimeout(700));
const u='u'+Date.now();
const A=await dev(u);await start(A);
ok(await load(A)==='datei','ohne Konto liest Godot die eigene Datei');
ok(await save(A,S(50000,'"pico", "ranger"'))===0,'ohne Konto speichert Godot selbst');
await login(A);await A.locator('.raus').waitFor();
ok(await load(A)==='text:'+S(50000,'"pico", "ranger"'),'Fortschritt beim Anmelden übernommen');
ok(await A.locator('.google').isHidden(),'Google-Knopf nach dem Anmelden weg');
ok(await A.locator('.kopf input').inputValue()==='Test','Name aus Google vorgeschlagen');
ok(await save(A,S(60000,'"pico", "ranger"'))===1,'mit Konto speichert das Konto');await flush(A);
await start(A);ok((await load(A)).includes('60000'),'nach Neuladen derselbe Stand, ohne Frage');
// zweites Geraet leer
const C=await dev(u);await start(C);await login(C);await C.waitForFunction('window.gestartet&&Konto.angemeldet()',null,{timeout:15000});await C.waitForTimeout(800);
await C.waitForFunction('window.gestartet&&Konto.angemeldet()');
ok((await load(C)).includes('60000'),'zweites Gerät bekommt den Stand aus dem Konto');
ok(await save(C,S(70000))===1,'zweites Gerät speichert');await flush(C);
await wake(A);ok(await save(A,S(1))===2,'erstes Gerät merkt, dass woanders gespielt wird');
await start(A);ok((await load(A)).includes('70000'),'erstes Gerät hat nach Neuladen den neuen Stand');
// C offline mit Fortschritt, A spielt weiter
await C.reload();await C.waitForFunction('window.gestartet');await C.waitForTimeout(500);
await C.c.setOffline(true);await save(C,S(80000));await flush(C);
await start(A);await save(A,S(90000));await flush(A);
await C.c.setOffline(false);await C.goto(B+'mini.html');await C.locator('.wahl button').nth(1).waitFor();
const t=await C.locator('.wahl').innerText();ok(t.includes('90.000')&&t.includes('80.000'),'Konflikt fragt nach: '+t.replace(/\n/g,' | '));
await C.locator('.wahl button').nth(1).click();await C.waitForFunction('window.gestartet');await C.waitForTimeout(700);
await start(A);ok((await load(A)).includes('80000'),'gewählter Stand landet im Konto');
// Gast mit Fortschritt + Konto vorhanden
const D=await dev(u);await start(D);await save(D,S(12345,'"pico", "x", "y"'));await login(D);
await D.locator('.wahl button').first().waitFor();ok((await D.locator('.wahl').innerText()).includes('12.345 $ und 3 Autos'),'Anmelden mit zwei Ständen fragt nach');
await D.locator('.wahl button').nth(1).click();await D.locator('.raus').waitFor();
ok((await load(D)).includes('12345'),'Stand vom Gerät behalten');
await D.locator('.raus').click();await D.waitForFunction('window.gestartet&&!Konto.angemeldet()',null,{timeout:15000});await D.waitForTimeout(500);
ok(await load(D)==='text:','nach Abmelden neues Spiel ohne Konto-Fortschritt');
ok(await save(D,S(3000))===0&&await load(D)==='datei','danach speichert wieder der Browser');
// offline beim Start ohne Kopie
// Erst weg vom Spiel: beim Verlassen schreibt es die Kopie sonst noch einmal
await start(A);await A.goto(B+'firebase-config.js');await A.evaluate(()=>{for(const k of Object.keys(localStorage))if(k.startsWith('fl_konto_'))localStorage.removeItem(k)});
await A.route('**/documents**',r=>r.abort());await A.goto(B+'mini.html');await A.locator('.wahl button').first().waitFor();
ok(!(await A.evaluate('window.gestartet')),'ohne Netz und Kopie startet kein leeres Spiel');
await A.unroute('**/documents**');await A.locator('.wahl button').first().click();await A.waitForFunction('window.gestartet');
ok((await load(A)).includes('12345'),'nach erneutem Versuch der Kontostand');
// Verlauf bei weggeklickter Seite: Fortschritt kurz vor dem Schliessen
await save(A,S(22222));await A.close();const A2=await A.c.newPage();A2.c=A.c;await start(A2);ok((await load(A2)).includes('22222'),'Schließen direkt nach dem Speichern verliert nichts');
// Benutzername und Passwort
const name='Turbo_'+String(Date.now()).slice(-6);
const rein=async(p,n,w,neu)=>{if(!await p.locator('.zugang').isVisible())await p.evaluate(()=>Konto.oeffneKonto());await p.locator('.benutzer').fill(n);await p.locator('.passwort').fill(w);await p.locator(neu?'.neu':'.zugang .haupt').click()};
const N=await dev('x'+u);await start(N);await save(N,S(4321,'"pico", "ranger"'));
await rein(N,'Zwei Wörter','geheim1',true);ok(await N.getByText('3 bis 16 Zeichen').isVisible(),'ungültiger Benutzername wird erklärt');
await rein(N,name,'kurz',true);ok(await N.getByText('mindestens 6 Zeichen').isVisible(),'kurzes Passwort wird erklärt');
await rein(N,name,'geheim1',true);await N.locator('.wahl button').first().click();await N.locator('.raus').waitFor();
ok((await N.locator('.status').innerText()).includes('Angemeldet als '+name+'.'),'Konto erstellt, zeigt den Benutzernamen');
ok(await N.evaluate(()=>Konto.angemeldet())===name&&(await load(N)).includes('4321'),'Fortschritt ins neue Konto übernommen');
const M=await dev('y'+u);await start(M);
await rein(M,name,'geheim2',true);await M.locator('.wahl button').first().click();await M.getByText('gibt es schon').waitFor();ok(true,'vergebener Benutzername');
await rein(M,name,'falsch1');await M.getByText('ist falsch').waitFor();ok(await load(M)==='datei','falsches Passwort, weiter ohne Konto');
await rein(M,name.toLowerCase(),'geheim1');await M.waitForFunction('window.gestartet&&Konto.angemeldet()',null,{timeout:15000});await M.waitForTimeout(800);
await M.waitForFunction('window.gestartet&&Konto.angemeldet()');ok((await load(M)).includes('4321'),'zweites Gerät mit Passwort: derselbe Stand');
await save(M,S(5555));await flush(M);await start(M);ok((await load(M)).includes('5555'),'bleibt nach Neuladen angemeldet');
// Karte wählen im Pausemenü: erst hochladen, dann zur Startseite
await save(M,S(6666));await M.evaluate(()=>{Konto.zurKartenwahl('')});await M.waitForURL(B);
await start(N);ok((await load(N)).includes('6666'),'Karte wählen speichert vorher im Konto');
await M.goto(B+'index.html');await M.locator('#abmelden').click();await M.getByRole('button',{name:'Abbrechen'}).click();ok(await M.evaluate(()=>Konto.angemeldet())===name,'Abmelden abgebrochen');
await M.locator('#abmelden').click();await M.locator('.wahl button').first().click();await M.waitForFunction(()=>window.Konto&&!document.getElementById('konto').hidden&&!Konto.angemeldet());ok(await M.locator('#abmelden').isHidden(),'Abmelden auf der Startseite');
await start(N);await save(N,S(7777));await N.evaluate(()=>{Konto.abmelden()});await N.locator('.wahl button').first().click();await N.waitForFunction('window.gestartet&&!Konto.angemeldet()',null,{timeout:15000});await N.waitForTimeout(500);
await rein(N,name,'geheim1');await N.waitForFunction('window.gestartet&&Konto.angemeldet()',null,{timeout:15000});await N.waitForTimeout(800);await N.waitForFunction('window.gestartet&&Konto.angemeldet()');ok((await load(N)).includes('7777'),'Abmelden im Spiel sichert den letzten Fortschritt');
if(process.argv[2]){const h=await b.newContext({viewport:{width:390,height:844},deviceScaleFactor:2});const p=await h.newPage();await start(p);await p.evaluate(()=>Konto.oeffneKonto());await p.waitForTimeout(500);await p.screenshot({path:process.argv[2]+'/anmelden.png'});
  await p.setViewportSize({width:960,height:540});await p.locator('.fenster .ende button').click();await p.evaluate(()=>Konto.oeffnen('{"name":"","bild":""}'));await p.waitForTimeout(500);await p.screenshot({path:process.argv[2]+'/profil.png',fullPage:true})}
// fremder Nutzer
const r=await A2.evaluate(async()=>{const t=await firebase.auth().currentUser.getIdToken();const x=await fetch('http://127.0.0.1:8080/v1/projects/demo-fal/databases/(default)/documents/spielstaende/fremd',{headers:{Authorization:'Bearer '+t}});return x.status});
ok(r===403,'fremder Spielstand gesperrt ('+r+')');
console.log('FEHLER:',bad||'keine');await b.close();process.exit(bad?1:0)})().catch(e=>{console.log('ABBRUCH',e.message);process.exit(1)});
