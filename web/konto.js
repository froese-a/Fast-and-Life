// Anmeldung (Google oder Benutzername und Passwort), Spielstand im Konto und Profil-Fenster.
// Läuft auf der Startseite (index.html) und im Spiel (spiel.html).
//
// Ohne Anmeldung speichert Godot wie immer selbst im Browser ("Gast").
// Mit Anmeldung liegt der Spielstand in Firestore: spielstaende/<Nutzer-ID>. Im Browser bleibt
// eine Kopie (localStorage), damit bei schlechtem Netz oder beim Schließen nichts verloren geht.
// Godot ruft Konto.laden(), Konto.speichern(text) und Konto.oeffnen(profil) auf.
(function () {
  "use strict";
  var HOCHLADEN_ALLE = 30000;      // ms zwischen zwei Uploads
  var NETZ_WARTEN = 10000;         // ms, danach gilt das Netz als weg
  var KEEPALIVE_MAX = 60000;       // Browser senden beim Schließen höchstens 64 KB
  var DATEI = "fast_and_life.cfg"; // Name in scripts/save_game.gd
  var cfg = window.FIREBASE_CONFIG;
  var skript = document.currentScript.src;
  var basis = skript.replace(/[^\/]*$/, "");
  var version = (skript.match(/\?v=.*$/) || [""])[0];
  var imSpiel = false;

  var auth = null, nutzer = null, token = "";
  var modus = "gast";              // "gast" oder "konto"
  var kopie = null;                // {text, stand, schmutzig, seit}: Spielstand des Kontos
  var gastText = "";               // Spielstand ohne Konto
  var abgehaengt = false;          // ein anderes Gerät spielt jetzt mit diesem Konto
  var gesperrt = false;            // Seite lädt gleich neu: nichts mehr speichern
  var laeuft = null;               // laufender Upload
  var zuletzt = 0;                 // Uhrzeit des letzten Uploads
  var profilRueckruf = null;
  var auftraege = [];              // Änderungen vom Admin, die das Spiel noch ausführen muss
  var uebergeben = [];             // davon gerade ans Spiel gegeben, zählen ab dem nächsten Speichern
  var auftragRueckruf = null;
  var auftraegeAus = false;        // Zugriff verweigert (alte Regeln): nicht weiter fragen
  var sitzung = zufall();
  var geraet = lies("fl_geraet") || zufall();
  schreib("fl_geraet", geraet);

  function zufall() { return Math.random().toString(36).slice(2) + Date.now().toString(36); }
  function lies(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function schreib(k, v) { try { localStorage.setItem(k, v); } catch (e) {} }
  function weg(k) { try { localStorage.removeItem(k); } catch (e) {} }

  // ------------------------------------------------------------ Firebase

  function ladeSkript(name) {
    return new Promise(function (ok, fehler) {
      var s = document.createElement("script");
      s.src = basis + "firebase/" + name + version;
      s.onload = ok;
      s.onerror = function () { fehler(new Error("Skript fehlt: " + name)); };
      document.head.appendChild(s);
    });
  }

  function mitFrist(p, ms) {
    return Promise.race([p, new Promise(function (_, nein) {
      setTimeout(function () { nein(new Error("Zeit abgelaufen")); }, ms);
    })]);
  }

  async function starteFirebase() {
    await ladeSkript("firebase-app-compat.js");
    await ladeSkript("firebase-auth-compat.js");
    firebase.initializeApp(cfg);
    var a = firebase.auth();
    a.languageCode = "de";
    if (cfg.testAuth) a.useEmulator(cfg.testAuth, { disableWarnings: true });
    await new Promise(function (ok) {
      var ab = a.onAuthStateChanged(function (u) { ab(); nutzer = u; ok(); });
    });
    auth = a;
  }

  function server() { return (cfg.testFirestore || "https://firestore.googleapis.com") + "/v1/"; }
  function dokumente() { return "projects/" + cfg.projectId + "/databases/(default)/documents"; }
  function dokument() { return dokumente() + "/spielstaende/" + nutzer.uid; }

  // Spielstand aus dem Konto: null, wenn es noch keinen gibt. Wirft bei Netzfehlern.
  async function hole() {
    token = await mitFrist(nutzer.getIdToken(), NETZ_WARTEN);
    var r = await mitFrist(fetch(server() + dokument(), { headers: { Authorization: "Bearer " + token }, cache: "no-store" }), NETZ_WARTEN);
    if (r.status === 404) { await pruefeGeloescht(); return null; }
    if (!r.ok) throw new Error("Laden: " + r.status);
    var d = await r.json(), f = d.fields || {};
    return {
      text: (f.text || {}).stringValue || "", stand: d.updateTime,
      geraet: (f.geraet || {}).stringValue, sitzung: (f.sitzung || {}).stringValue
    };
  }

  // Anfrage an Firestore. Wirft bei Fehlern, mit .status
  async function anfrage(pfad, inhalt) {
    var kopf = { "Content-Type": "application/json" };
    if (nutzer) kopf.Authorization = "Bearer " + await mitFrist(nutzer.getIdToken(), NETZ_WARTEN);
    var r = await mitFrist(fetch(server() + dokumente() + pfad, {
      method: inhalt ? "POST" : "GET", cache: "no-store", headers: kopf,
      body: inhalt ? JSON.stringify(inhalt) : undefined
    }), NETZ_WARTEN);
    if (!r.ok) {
      var f = new Error("Anfrage: " + r.status);
      f.status = r.status;
      throw f;
    }
    return r.json();
  }

  // Schreibt nur, wenn im Konto noch der Stand liegt, den wir kennen. Sonst false.
  // erledigt: ausgeführte Änderungen vom Admin, sie verschwinden im selben Schritt.
  async function sende(text, stand, keepalive, erledigt) {
    if (!keepalive) token = await mitFrist(nutzer.getIdToken(), NETZ_WARTEN);
    var r = await mitFrist(fetch(server() + dokumente() + ":commit", {
      method: "POST", keepalive: !!keepalive,
      headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" },
      body: JSON.stringify({ writes: [{
        update: { name: dokument(), fields: {
          text: { stringValue: text }, geraet: { stringValue: geraet }, sitzung: { stringValue: sitzung },
          name: { stringValue: (nutzer.displayName || "").split(" ")[0].slice(0, 40) }
        } },
        currentDocument: stand ? { updateTime: stand } : { exists: false }
      }].concat((erledigt || []).map(function (id) { return { delete: dokumente() + "/auftraege/" + id }; })) })
    }), NETZ_WARTEN);
    if (r.ok) return (await r.json()).writeResults[0].updateTime;
    if (r.status === 409 || r.status === 404) return false;
    if (r.status === 400 && (await r.text()).indexOf("FAILED_PRECONDITION") >= 0) return false;
    if (r.status === 403 && !keepalive) await pruefeGeloescht();
    throw new Error("Speichern: " + r.status);
  }

  // Hat der Admin dieses Konto gelöscht (geloescht/<Nutzer-ID>)? Dann hier abmelden und neu laden,
  // das Versprechen endet in dem Fall nie.
  async function pruefeGeloescht() {
    try { await anfrage("/geloescht/" + nutzer.uid); }
    catch (e) {
      if (e.status === 404 || e.status === 403) return;   // nicht gelöscht oder alte Regeln
      throw e;
    }
    gesperrt = true;
    vergissKonto();
    // Den Zugang selbst kann nur der Spieler löschen, und nur kurz nach dem Anmelden. Klappt es jetzt
    // nicht, dann beim nächsten Anmelden: Auch das landet wieder hier.
    await mitFrist(nutzer.delete(), NETZ_WARTEN).catch(function (e) { console.warn("Konto:", e.message); });
    await auth.signOut();
    await frage("Dein Konto wurde gelöscht", "Der Admin hat dieses Konto mit dem ganzen Spielstand gelöscht. Wenn du magst, kannst du ein neues erstellen.", ["OK"]);
    location.reload();
    await new Promise(function () {});
  }

  function vergissKonto() {
    weg("fl_konto_" + nutzer.uid);
    weg("fl_angemeldet");
    weg("fl_admin");
  }

  // ------------------------------------------------------------ Kopie und Upload

  function merkeKopie() { schreib("fl_konto_" + nutzer.uid, JSON.stringify(kopie)); }

  function setzeKopie(text, stand, schmutzig, erledigt) {
    kopie = { text: text, stand: stand, schmutzig: schmutzig, seit: Date.now(), erledigt: erledigt || [] };
    modus = "konto";
    schreib("fl_angemeldet", "1");
    merkeKopie();
  }

  // Lädt den Stand hoch. erzwingen: auch ohne Änderung, damit andere Geräte merken, dass jetzt hier gespielt wird.
  function hochladen(erzwingen, keepalive) {
    if (modus !== "konto" || abgehaengt || !kopie || (!kopie.schmutzig && !erzwingen)) return Promise.resolve();
    if (laeuft && !keepalive) return laeuft;
    var dieser = (async function () {
      var text = kopie.text, erledigt = kopie.erledigt || [];
      var neu = await sende(text, kopie.stand, keepalive, erledigt);
      if (neu === false) {
        // Jemand hat inzwischen gespeichert: wir selbst (Antwort verpasst) oder ein anderes Gerät?
        var c = await hole();
        if (c && c.sitzung !== sitzung) { haengeAb(); return; }
        neu = await sende(text, c ? c.stand : null, false, erledigt);
        if (neu === false) throw new Error("Speichern: zu viele Änderungen");
      }
      kopie.stand = neu;
      if (kopie.text === text) kopie.schmutzig = false;
      kopie.erledigt = (kopie.erledigt || []).filter(function (id) { return erledigt.indexOf(id) < 0; });
      zuletzt = Date.now();
      merkeKopie();
      zeigeStatus();
    })();
    laeuft = dieser;
    var fertig = function () { if (laeuft === dieser) laeuft = null; };
    dieser.then(fertig, fertig);
    return dieser;
  }

  function haengeAb() {
    abgehaengt = true;
    // Nur ein paar Sekunden Leerlauf nach dem Aufwachen: nicht als eigener Fortschritt werten
    if (kopie.schmutzig && Date.now() - kopie.seit < 60000) { kopie.schmutzig = false; merkeKopie(); }
    zeigeStatus();
  }

  function still(p) { p.catch(function (e) { console.warn("Konto:", e.message); zeigeStatus(); }); }

  var takte = 0;
  setInterval(function () {
    if (imSpiel && modus !== "konto" && ++takte % 10 === 0) { still(pruefeSperre()); pruefePflicht(); }
    if (haeltAn) { still(pruefeSperre()); return; }
    if (imSpiel) still(holeAuftraege().then(function () { return hochladen(); }));
  }, cfg && cfg.testTakt || HOCHLADEN_ALLE);
  document.addEventListener("visibilitychange", function () {
    if (!imSpiel || modus !== "konto" || gesperrt) return;
    if (document.visibilityState === "hidden") {
      if (token && kopie) still(hochladen(false, new Blob([kopie.text]).size < KEEPALIVE_MAX));
    } else if (!abgehaengt) {
      still(hole().then(function (c) { if (c && c.sitzung !== sitzung) haengeAb(); }));
    }
  });

  // ------------------------------------------------------------ Änderungen vom Admin

  // Der Admin ändert Spielstände nie direkt, sonst würde ein laufendes Spiel sie überschreiben.
  // Er legt Aufträge ab (auftraege/<id>), das Spiel führt sie aus (SaveGame.take_admin_changes)
  // und löscht sie zusammen mit dem nächsten Speichern. So gilt jeder genau einmal.
  async function holeAuftraege() {
    if (modus !== "konto" || abgehaengt || gesperrt || auftraegeAus || document.visibilityState === "hidden") return;
    try {
      var d = await anfrage(":runQuery", { structuredQuery: {
        from: [{ collectionId: "auftraege" }],
        where: { fieldFilter: { field: { fieldPath: "uid" }, op: "EQUAL", value: { stringValue: nutzer.uid } } }
      } });
    } catch (e) {
      if (e.status === 403) auftraegeAus = true;
      console.warn("Konto:", e.message);
      return;
    }
    if (abgehaengt || gesperrt) return;
    // Beim Sperren legt der Admin auch einen Auftrag ab. So merkt es ein laufendes Spiel ohne eigene Abfrage.
    if (d.some(function (z) { return z.document && z.document.fields.text.stringValue === '{"art":"sperre"}'; })) await pruefeSperre();
    auftraege = d.filter(function (z) { return z.document; }).map(function (z) {
      return { id: z.document.name.split("/").pop(), text: z.document.fields.text.stringValue };
    }).filter(function (a) { return (kopie.erledigt || []).indexOf(a.id) < 0; });
    if (auftraege.length && auftragRueckruf) auftragRueckruf();
  }

  // Den Admin erkennen die Firestore-Regeln, nicht diese Seite: nur er darf admin/... lesen.
  var admin = false;
  var neuePost = 0;                // Nachrichten von Spielern, die im Admin-Bereich liegen
  async function pruefeAdmin() {
    admin = lies("fl_admin") === nutzer.uid;
    melde();
    try {
      await anfrage("/admin/zugang");
      admin = true;
    } catch (e) {
      if (e.status === 404) admin = true;         // darf lesen, nur steht dort nichts
      else if (e.status === 403) admin = false;
      else return admin;                          // Netz weg: beim letzten Ergebnis bleiben
    }
    if (admin) schreib("fl_admin", nutzer.uid); else weg("fl_admin");
    melde();
    if (admin) {
      anfrage("/post?pageSize=300").then(function (d) { neuePost = (d.documents || []).length; melde(); },
        function (e) { console.warn("Konto:", e.message); });
    }
    return admin;
  }

  var adminSkript = null;
  var adminOffen = false;
  function oeffneAdmin() {
    if (offen || adminOffen || !nutzer) return;
    adminOffen = true;
    adminSkript = adminSkript || ladeSkript("../admin.js");
    adminSkript.then(function () {
      window.AdminBereich({
        geschlossen: function () { adminOffen = false; },
        post: function (n) { neuePost = n; melde(); },
        fenster: fenster, frage: frage, anfrage: anfrage, pruefeAdmin: pruefeAdmin, istAdmin: function () { return admin; },
        uid: nutzer.uid, projekt: cfg.projectId, dokumente: dokumente(), basis: basis, version: version
      });
    }, function (e) { adminSkript = null; adminOffen = false; console.warn("Konto:", e.message); });
  }

  // ------------------------------------------------------------ Spielen nur mit Anmeldung

  // Schalter im Admin-Bereich (einstellungen/spiel). Ohne Netz gilt, was zuletzt bekannt war.
  async function anmeldungPflicht() {
    if (!cfg) return false;
    try {
      var r = await mitFrist(fetch(server() + dokumente() + "/einstellungen/spiel", { cache: "no-store" }), NETZ_WARTEN);
      if (r.ok) {
        var an = (((await r.json()).fields || {}).nurMitKonto || {}).booleanValue === true;
        if (an) schreib("fl_pflicht", "1"); else weg("fl_pflicht");
        return an;
      }
      if (r.status === 404 || r.status === 403) { weg("fl_pflicht"); return false; }   // nie eingestellt oder alte Regeln
    } catch (e) { console.warn("Konto:", e.message); }
    return !!lies("fl_pflicht");
  }

  // Vor dem Spielstart: hält an, bis man angemeldet ist
  async function sperreOhneKonto() {
    var online = !!onlineKarte();
    if (modus === "konto" || !online && !await anmeldungPflicht()) return;
    await new Promise(function (weiter) {
      var w = offen = fenster('<h2>Bitte melde dich an</h2><p>' + (online ? "Zum Online-Spielen" : "Zum Spielen") + ' brauchst du ' + (online ? "" : "gerade ") + 'ein Games-Konto. Es gilt für alle Spiele, ist kostenlos und schnell erstellt.</p>' + kontoHtml() +
        '<div class="ende"><button class="knopf start">Zur Startseite</button></div>', "Bitte melde dich an");
      w.querySelector(".start").onclick = function () { location.href = basis || "./"; };
      verbindeKonto(w, function () { offen = null; w.host.remove(); weiter(); });
      zeigeStatus();
    });
    await holeAuftraege();
  }

  // Der Schalter kann auch umgelegt werden, während jemand ohne Konto spielt
  var gemeldet = false;
  async function pruefePflicht() {
    if (gemeldet || offen || !await anmeldungPflicht() || modus === "konto" || gemeldet || offen) return;
    gemeldet = true;
    await frage("Bitte melde dich an", "Zum Spielen brauchst du ab jetzt ein Konto. Dein Fortschritt bleibt erhalten und kommt beim Anmelden mit.", ["Zur Anmeldung"]);
    location.reload();
  }

  // ------------------------------------------------------------ Vom Admin gesperrt

  var gestartet = false;           // das Spiel läuft
  var haeltAn = false;             // der Start wartet, bis die Sperre weg ist

  // Steht das Konto in gesperrt/<Nutzer-ID>? Ohne Netz gilt, was zuletzt bekannt war.
  // Abgemeldet, und wenn Firebase nicht rechtzeitig lädt, zählt das Konto, das in diesem Browser zuletzt
  // gesperrt oder angemeldet war. Die Einträge fl_gesperrt und games_zuletzt teilt sich das Spiel mit der
  // Games-Seite (konto/konto.js im Repository Games).
  async function istGesperrt() {
    var uid = nutzer ? nutzer.uid
      : auth ? lies("fl_gesperrt") || lies("games_zuletzt") : lies("games_zuletzt") || lies("fl_gesperrt");
    if (nutzer) schreib("games_zuletzt", uid);
    if (!uid) return false;
    try {
      await anfrage("/gesperrt/" + uid);
      schreib("fl_gesperrt", uid);
      return true;
    } catch (e) {
      if (e.status === 404 || e.status === 403) {        // nicht gesperrt oder alte Regeln
        if (lies("fl_gesperrt") === uid) weg("fl_gesperrt");
        return false;
      }
      console.warn("Konto:", e.message);
      return lies("fl_gesperrt") === uid;
    }
  }

  // Gesperrt: Ein laufendes Spiel speichert und lädt neu, danach lädt es nie fertig (das Versprechen
  // endet nicht). Absichtlich ohne Hinweis: Der Spieler soll den Grund nicht erkennen.
  // Ist die Sperre wieder weg, geht es von allein weiter.
  async function pruefeSperre() {
    if (!cfg) return;
    if (!await istGesperrt()) {
      if (haeltAn) location.reload();
      return;
    }
    if (haeltAn) return;
    if (gestartet) {
      gesperrt = true;
      if (!abgehaengt) await hochladen().catch(function (e) { console.warn("Konto:", e.message); });
      location.reload();
    } else {
      haeltAn = true;
    }
    await new Promise(function () {});
  }

  // ------------------------------------------------------------ Online spielen

  // "rennbahn", "stunt", "stadt" oder "" (siehe scripts/online_map.gd)
  function onlineKarte() {
    var m = (new URLSearchParams(location.search).get("karte") || "").match(/^online-(\w+)$/);
    return m && cfg ? m[1] : "";
  }

  // Läuft neben dem Spielstart her, das Spiel wartet nicht auf die Verbindung
  function starteOnline() {
    // Andere sehen nur den Benutzernamen, nie die E-Mail oder den Namen aus dem Google-Konto
    var mail = nutzer.email || "", ende = adresse("");
    var name = mail.slice(-ende.length) === ende ? nutzer.displayName || mail.slice(0, -ende.length) : "";
    return Online.starte({
      lade: function () { return ladeSkript("firebase-database-compat.js"); },
      karte: onlineKarte(), uid: nutzer.uid, name: name, fenster: fenster, frage: frage, sendePost: sendePost,
      adressen: cfg.testDatabase || [cfg.databaseURL, "https://" + cfg.projectId + "-default-rtdb.firebaseio.com"]
    });
  }

  // ------------------------------------------------------------ Nachricht an den Admin

  var MAX_POST = 5;                // ungelöschte Nachrichten je Spieler, siehe firestore.rules

  async function sendePost(text) {
    var d = await anfrage(":runQuery", { structuredQuery: {
      from: [{ collectionId: "post" }],
      where: { fieldFilter: { field: { fieldPath: "uid" }, op: "EQUAL", value: { stringValue: nutzer.uid } } }
    } });
    var belegt = d.filter(function (z) { return z.document; }).map(function (z) { return z.document.name.slice(-1); });
    for (var i = 0; i < MAX_POST && belegt.indexOf(String(i)) >= 0;) i++;
    if (i === MAX_POST) return false;
    await anfrage(":commit", { writes: [{
      update: { name: dokumente() + "/post/" + nutzer.uid + "_" + i, fields: { uid: { stringValue: nutzer.uid }, text: { stringValue: text } } },
      currentDocument: { exists: false }
    }] });
    return true;
  }

  var postOffen = false;
  function schreibeAdmin() {
    if (offen || postOffen || adminOffen) return;
    if (modus !== "konto") {
      frage("Nachricht an den Admin", "Dafür musst du angemeldet sein, damit der Admin dir antworten kann.", ["Zur Anmeldung", "Abbrechen"])
        .then(function (n) { if (n === 0) oeffneKonto(); });
      return;
    }
    postOffen = true;
    var w = fenster('<h2>Nachricht an den Admin</h2><p>Schreib, was du möchtest oder was nicht klappt. Die Antwort kommt hier im Spiel.</p>' +
      '<textarea rows="4" maxlength="500" aria-label="Deine Nachricht"></textarea><p class="fehler" role="alert"></p>' +
      '<div class="ende"><button class="knopf zu">Abbrechen</button><button class="knopf haupt">Senden</button></div>', "Nachricht an den Admin");
    var feld = w.querySelector("textarea"), fehler = w.querySelector(".fehler"), senden = w.querySelector(".haupt");
    function zu() {
      postOffen = false;
      w.host.remove();
      var canvas = document.getElementById("canvas");
      if (canvas) canvas.focus();
    }
    w.querySelector(".zu").onclick = zu;
    w.addEventListener("keydown", function (e) { if (e.key === "Escape") zu(); });
    senden.onclick = function () {
      var text = feld.value.trim();
      fehler.textContent = text ? "" : "Schreib zuerst eine Nachricht.";
      if (!text) return;
      senden.disabled = true;
      sendePost(text).then(function (ok) {
        senden.disabled = false;
        if (!ok) { fehler.textContent = "Du hast schon " + MAX_POST + " Nachrichten geschickt, die der Admin noch nicht bearbeitet hat. Warte, bis er sie gelesen hat."; return; }
        if (postOffen) zu();
        frage("Gesendet", "Deine Nachricht ist beim Admin.", ["OK"]);
      }, function (e) {
        console.warn("Konto:", e.message);
        senden.disabled = false;
        fehler.textContent = e.status === 403 ? "Nachrichten an den Admin sind noch nicht freigeschaltet." :
          "Das hat nicht geklappt. Prüf die Verbindung und versuch es noch mal.";
      });
    };
    feld.focus();
  }

  // ------------------------------------------------------------ Spielstand ohne Konto

  // Godot legt Dateien in der IndexedDB "/userfs" ab. Nur lesen, nie anlegen.
  function liesGastDatei() {
    if (lies("fl_gast_uebernommen")) return Promise.resolve("");
    return new Promise(function (ok) {
      var r;
      try { r = indexedDB.open("/userfs"); } catch (e) { return ok(""); }
      r.onupgradeneeded = function () { r.transaction.abort(); };
      r.onerror = function (e) { e.preventDefault(); ok(""); };
      r.onsuccess = function () {
        var db = r.result, text = "";
        try {
          var t = db.transaction("FILE_DATA", "readonly");
          t.objectStore("FILE_DATA").openCursor().onsuccess = function (e) {
            var c = e.target.result;
            if (!c) return;
            if (String(c.key).endsWith("/" + DATEI) && c.value.contents) text = new TextDecoder().decode(c.value.contents);
            c.continue();
          };
          t.oncomplete = t.onabort = function () { db.close(); ok(text); };
        } catch (e) { db.close(); ok(""); }
      };
    });
  }

  function info(text) {
    var geld = text.match(/^money=(-?\d+)/m), autos = text.match(/^owned=\[([^\]]*)\]/m);
    return {
      geld: geld ? +geld[1] : 3000,
      autos: autos ? autos[1].split(",").filter(function (s) { return s.trim(); }).length : 1
    };
  }

  function lohnt(text) {
    if (!text) return false;
    var i = info(text);
    return i.geld !== 3000 || i.autos > 1 || !/^races_won=0$/m.test(text);
  }

  function beschreibe(text) {
    var i = info(text);
    return i.geld.toLocaleString("de-DE") + " $ und " + (i.autos === 1 ? "1 Auto" : i.autos + " Autos");
  }

  // Bisherigen Fortschritt ins Konto legen
  async function uebernimm(text, stand) {
    var neu = await sende(text, stand);
    if (neu === false) throw new Error("Im Konto hat sich gerade etwas geändert");
    setzeKopie(text, neu, false);
    zuletzt = Date.now();
    schreib("fl_gast_uebernommen", "1");
  }

  // ------------------------------------------------------------ Start

  async function bestimmeStand() {
    gastText = await liesGastDatei();
    if (!cfg) return;
    try {
      await mitFrist(starteFirebase(), NETZ_WARTEN);
    } catch (e) {
      console.warn("Konto:", e.message);
      if (imSpiel && lies("fl_angemeldet") && await frageOhneNetz() === 0) { gesperrt = true; location.reload(); await new Promise(function () {}); }
    }
    if (!nutzer) return;
    pruefeAdmin();
    await waehleStand();
    if (imSpiel && modus === "konto") await holeAuftraege();
  }

  // Angemeldet: Stand aus dem Konto oder die Kopie auf diesem Gerät?
  async function waehleStand() {
    var alt = null;
    try { alt = JSON.parse(lies("fl_konto_" + nutzer.uid)); } catch (e) {}
    for (;;) {
      try {
        var c = await hole();
        if (!c) {
          if (alt) { alt.stand = null; kopie = alt; kopie.schmutzig = true; modus = "konto"; merkeKopie(); }
          else await uebernimm(gastText, null);
        } else if (!alt || !alt.text) {
          // Auf der Games-Seite oder in einem anderen Spiel angemeldet, hier liegt noch Fortschritt ohne Konto
          if (lohnt(gastText) && gastText !== c.text && await frageFortschritt(c.text) === 1) await uebernimm(gastText, c.stand);
          else setzeKopie(c.text, c.stand, false);
        } else if (c.stand === alt.stand || c.geraet === geraet) {
          setzeKopie(alt.text, c.stand, alt.schmutzig, alt.erledigt);
        } else if (!alt.schmutzig || c.text === alt.text) {
          setzeKopie(c.text, c.stand, false);
        } else {
          var w = await frage("Zwei verschiedene Spielstände",
            "Auf diesem Gerät liegt Fortschritt, der noch nicht im Konto ist. Inzwischen hast du auf einem anderen Gerät gespielt. Mit welchem Stand geht es weiter? Der andere wird ersetzt.",
            ["Konto: " + beschreibe(c.text), "Dieses Gerät: " + beschreibe(alt.text)]);
          if (w === 0) setzeKopie(c.text, c.stand, false); else setzeKopie(alt.text, c.stand, true, alt.erledigt);
        }
        return;
      } catch (e) {
        console.warn("Konto:", e.message);
        if (alt) { kopie = alt; modus = "konto"; return; }   // ohne Netz mit der Kopie weiter
        if (!imSpiel) return;
        // Nie mit leerem Stand starten, der danach den im Konto überschreibt
        if (await frageOhneNetz() === 1) { nutzer = null; return; }
      }
    }
  }

  // Im Konto und ohne Konto liegt Fortschritt. 0 = der aus dem Konto, 1 = der von diesem Gerät
  function frageFortschritt(imKonto) {
    return frage("Welchen Fortschritt behalten?",
      "In deinem Konto gibt es schon einen Spielstand. Der auf diesem Gerät ist ein anderer.",
      ["Aus dem Konto: " + beschreibe(imKonto), "Von diesem Gerät: " + beschreibe(gastText) + " (ersetzt den im Konto)"]);
  }

  function frageOhneNetz() {
    return frage("Dein Spielstand lädt nicht", "Prüf deine Internetverbindung. Ohne Konto spielst du mit dem Spielstand, der nur auf diesem Gerät liegt.",
      ["Noch mal versuchen", "Ohne Konto spielen"]);
  }

  var bereit = null;
  function vorbereiten() { return bereit || (bereit = bestimmeStand()); }

  // ------------------------------------------------------------ Anmelden und Abmelden

  // Firebase kennt nur E-Mail und Passwort. Aus dem Benutzernamen wird deshalb eine Adresse unter der
  // eigenen Domain des Projekts. Post kommt dort nie an, "Passwort vergessen" per E-Mail gibt es also nicht.
  function adresse(name) { return name.toLowerCase() + "@" + cfg.projectId + ".firebaseapp.com"; }

  function mitGoogle() {
    return auth.signInWithPopup(new firebase.auth.GoogleAuthProvider()).then(function (e) { return e.user; });
  }

  async function mitPasswort(name, passwort, neu) {
    if (!neu) return (await mitFrist(auth.signInWithEmailAndPassword(adresse(name), passwort), NETZ_WARTEN)).user;
    var u = (await mitFrist(auth.createUserWithEmailAndPassword(adresse(name), passwort), NETZ_WARTEN)).user;
    // Nur für die Schreibweise mit Großbuchstaben, darf fehlschlagen
    await mitFrist(u.updateProfile({ displayName: name }), NETZ_WARTEN).catch(function (e) { console.warn("Konto:", e.message); });
    return u;
  }

  // Wie das Konto heißt: E-Mail bei Google, sonst der Benutzername
  function kontoName() {
    var mail = nutzer.email || "", ende = adresse("");
    if (mail.slice(-ende.length) === ende) return nutzer.displayName || mail.slice(0, -ende.length);
    return mail || nutzer.displayName || "Konto";
  }

  // zugang: Versprechen auf den angemeldeten Nutzer, von mitGoogle() oder mitPasswort()
  async function anmelden(zugang) {
    nutzer = await zugang;
    try {
      var c = await hole();
      if (!c) {
        await uebernimm(gastText, null);
      } else {
        var w = 0;
        if (lohnt(gastText) && gastText !== c.text) {
          w = await frageFortschritt(c.text);
        }
        if (w === 1) {
          await uebernimm(gastText, c.stand);
        } else {
          gesperrt = imSpiel;
          setzeKopie(c.text, c.stand, false);
          if (imSpiel) location.reload();
        }
      }
    } catch (e) {
      nutzer = null; modus = "gast";
      await auth.signOut();
      throw e;
    }
    pruefeAdmin();
  }

  async function abmelden() {
    if (!abgehaengt) {
      if (laeuft) await laeuft;
      await hochladen();
    }
    gesperrt = true;
    vergissKonto();
    await auth.signOut();
    location.reload();
  }

  // Knopf auf der Startseite und im Startmenü
  async function abmeldenMitFrage() {
    if (offen || adminOffen || postOffen || modus !== "konto") return;
    if (await frage("Abmelden?", "Du bist angemeldet als " + kontoName() + ". Das gilt für alle Spiele auf diesem Gerät. Dein Fortschritt bleibt im Konto, melde dich zum Weiterspielen einfach wieder an.", ["Abmelden", "Abbrechen"]) !== 0) return;
    try {
      await abmelden();
    } catch (e) {
      console.warn("Konto:", e.message);
      await frage("Abmelden hat nicht geklappt", "Dein letzter Fortschritt ist noch nicht im Konto. Prüf die Verbindung und melde dich dann ab.", ["OK"]);
    }
  }

  // ------------------------------------------------------------ Fenster

  var STIL = "" +
    ":host{all:initial}*{box-sizing:border-box}[hidden]{display:none!important}" +
    ".grund{position:fixed;inset:0;z-index:1000;display:flex;overflow:auto;padding:16px;background:rgba(6,4,14,.78);" +
    "font:17px/1.45 system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;color:#f3effb;-webkit-text-size-adjust:100%}" +
    ".fenster{margin:auto;width:100%;max-width:560px;padding:20px 22px;background:#1a1529;border:2px solid #3b3158;border-radius:14px}" +
    "h2{margin:0 0 12px;font-size:24px;line-height:1.2}p{margin:0 0 14px;color:#b9b0cf}" +
    "button{font:inherit;color:inherit;cursor:pointer;-webkit-tap-highlight-color:transparent}" +
    "button:focus-visible,input:focus-visible{outline:3px solid #ffcc4d;outline-offset:2px}button:disabled{opacity:.55;cursor:default}" +
    ".knopf{min-height:48px;padding:10px 18px;background:#2b2342;border:2px solid #4a3f6e;border-radius:10px;font-weight:600}" +
    ".haupt{background:#ff59cc;border-color:#ff59cc;color:#1c0716}" +
    ".wahl .knopf{display:block;width:100%;margin-top:10px;text-align:left}" +
    ".kopf{display:flex;gap:16px;align-items:center;margin-bottom:16px}.kopf img{width:84px;height:84px;border-radius:50%;border:3px solid #ff59cc;object-fit:cover}" +
    ".kopf label{flex:1;min-width:0;color:#b9b0cf;font-size:15px}" +
    ".zugang{margin-top:16px}.zugang label{display:block;margin-bottom:10px;color:#b9b0cf;font-size:15px}.zugang .haken{display:flex;gap:10px;align-items:center;min-height:44px}.haken input{width:22px;height:22px;margin:0}" +
    ".reihe{display:flex;flex-wrap:wrap;gap:10px}" +
    "input[type=text],input[type=password]{display:block;width:100%;margin-top:4px;padding:10px 12px;font:inherit;font-size:18px;color:#f3effb;background:#0d0a18;border:2px solid #4a3f6e;border-radius:10px}" +
    ".bilder{display:grid;grid-template-columns:repeat(auto-fill,minmax(52px,1fr));gap:10px;margin-bottom:12px}" +
    ".bilder button{padding:0;aspect-ratio:1;background:none;border:3px solid transparent;border-radius:50%;overflow:hidden}.bilder button[aria-pressed=true]{border-color:#ffcc4d}" +
    ".bilder img{display:block;width:100%;height:100%;border-radius:50%}" +
    "textarea{display:block;width:100%;margin-bottom:10px;padding:10px 12px;font:inherit;font-size:18px;color:#f3effb;background:#0d0a18;border:2px solid #4a3f6e;border-radius:10px;resize:vertical}textarea:focus-visible{outline:3px solid #ffcc4d;outline-offset:2px}" +
    ".konto{margin:18px 0;padding-top:16px;border-top:1px solid #3b3158}.konto p{margin-bottom:10px}.fehler{color:#ff9d8a}.fehler:empty{display:none}" +
    ".google{display:inline-flex;align-items:center;gap:12px;min-height:48px;padding:0 18px 0 14px;background:#fff;color:#1f1f1f;border:1px solid #747775;border-radius:10px;font-weight:600}" +
    ".google svg{width:22px;height:22px}.ende{display:flex;gap:10px;justify-content:flex-end}";

  var G = '<svg viewBox="0 0 48 48" aria-hidden="true"><path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/><path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/><path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/><path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/></svg>';

  function fenster(html, titel) {
    var halter = document.createElement("div");
    var wurzel = halter.attachShadow({ mode: "open" });
    wurzel.innerHTML = "<style>" + STIL + '</style><div class="grund"><div class="fenster" role="dialog" aria-modal="true" aria-label="' + titel + '">' + html + "</div></div>";
    // Tasten gehören dem Fenster, nicht dem Spiel dahinter
    ["keydown", "keyup", "keypress"].forEach(function (n) { halter.addEventListener(n, function (e) { e.stopPropagation(); }); });
    document.body.appendChild(halter);
    return wurzel;
  }

  // Auswahl mit Knöpfen, liefert die Nummer
  function frage(titel, text, knoepfe) {
    return new Promise(function (ok) {
      var w = fenster("<h2></h2><p></p><div class=wahl></div>", titel);
      w.querySelector("h2").textContent = titel;
      w.querySelector("p").textContent = text;
      knoepfe.forEach(function (k, i) {
        var b = document.createElement("button");
        b.className = "knopf";
        b.textContent = k;
        b.onclick = function () { w.host.remove(); ok(i); };
        w.querySelector(".wahl").appendChild(b);
      });
      w.querySelector(".wahl button").focus();
    });
  }

  var offen = null;   // Wurzel des offenen Konto-Fensters

  function kontoHtml() {
    return '<div class="konto"' + (cfg ? "" : " hidden") + '><p class="status" role="status"></p>' +
      '<p class="fehler" role="alert"></p><button class="google" hidden>' + G + "<span>Mit Google anmelden</span></button>" +
      '<form class="zugang" hidden><p>Oder mit Benutzername und Passwort:</p>' +
      '<label>Benutzername<input class="benutzer" type="text" name="username" maxlength="16" autocomplete="username" autocapitalize="none" autocorrect="off" spellcheck="false"></label>' +
      '<label>Passwort<input class="passwort" type="password" name="password" autocomplete="current-password"></label>' +
      '<label class="haken"><input type="checkbox">Passwort zeigen</label>' +
      '<p class="fehler" role="alert"></p><div class="reihe"><button class="knopf haupt" type="submit">Anmelden</button>' +
      '<button class="knopf neu" type="button">Neues Konto erstellen</button></div></form>' +
      '<button class="knopf raus" hidden>Abmelden</button></div>';
  }

  function zeigeStatus() {
    melde();
    if (!offen) return;
    var drin = modus === "konto", t;
    if (!drin) t = "Melde dich mit deinem Games-Konto an. Es gilt für alle Spiele, dein Fortschritt liegt darin und du kannst auf jedem Gerät weiterspielen. Was du bisher erreicht hast, bleibt erhalten.";
    else {
      t = "Angemeldet als " + kontoName() + ". ";
      if (abgehaengt) t += "Du spielst gerade auf einem anderen Gerät, hier wird nicht mehr gespeichert.";
      else if (kopie.schmutzig) t += "Der letzte Fortschritt ist noch nicht im Konto, er wird gleich hochgeladen.";
      else t += "Dein Fortschritt ist im Konto gespeichert" + (zuletzt ? " (" + new Date(zuletzt).toLocaleTimeString("de-DE", { hour: "2-digit", minute: "2-digit" }) + " Uhr)." : ".");
    }
    offen.querySelector(".status").textContent = t;
    offen.querySelector(".google").hidden = drin;
    offen.querySelector(".google").disabled = !auth;
    offen.querySelector(".zugang").hidden = drin;
    offen.querySelector(".raus").hidden = !drin;
  }

  // Benutzername und Passwort
  function verbindeZugang(w, danach) {
    var form = w.querySelector(".zugang"), fehler = form.querySelector(".fehler");
    var name = form.querySelector(".benutzer"), passwort = form.querySelector(".passwort"), knoepfe = form.querySelectorAll("button");
    form.querySelector("input[type=checkbox]").onchange = function () { passwort.type = this.checked ? "text" : "password"; };
    function los(neu) {
      var n = name.value.trim(), p = passwort.value;
      fehler.textContent = !/^[A-Za-z0-9_-]{3,16}$/.test(n) ? "Der Benutzername braucht 3 bis 16 Zeichen: Buchstaben ohne Umlaute, Zahlen, - und _, keine Leerzeichen." :
        !p ? "Gib ein Passwort ein." : neu && p.length < 6 ? "Das Passwort braucht mindestens 6 Zeichen." :
        !auth ? "Die Anmeldung ist gerade nicht erreichbar. Prüf die Verbindung und lade die Seite neu." : "";
      if (fehler.textContent) return;
      knoepfe.forEach(function (b) { b.disabled = true; });
      anmelden(mitPasswort(n, p, neu)).then(function () {
        passwort.value = "";
        zeigeStatus();
        if (!gesperrt && danach) danach();
      }, function (e) {
        console.warn("Konto:", e.code || e.message);
        fehler.textContent = {
          "auth/email-already-in-use": "Diesen Benutzernamen gibt es schon. Nimm einen anderen, oder tippe auf „Anmelden“, wenn es dein Konto ist.",
          "auth/invalid-credential": "Benutzername oder Passwort ist falsch.",
          "auth/invalid-login-credentials": "Benutzername oder Passwort ist falsch.",
          "auth/wrong-password": "Benutzername oder Passwort ist falsch.",
          "auth/user-not-found": "Benutzername oder Passwort ist falsch.",
          "auth/user-disabled": "Dieses Konto ist gesperrt.",
          "auth/weak-password": "Dieses Passwort ist zu einfach. Nimm ein längeres.",
          "auth/password-does-not-meet-requirements": "Dieses Passwort ist zu einfach. Nimm ein längeres.",
          "auth/too-many-requests": "Zu viele Versuche. Warte ein paar Minuten und versuch es dann noch mal.",
          "auth/operation-not-allowed": "Die Anmeldung mit Passwort ist noch nicht freigeschaltet."
        }[e.code] || "Das hat nicht geklappt. Dein Fortschritt auf diesem Gerät ist unverändert. Prüf die Verbindung und tippe auf „Anmelden“.";
      }).then(function () { knoepfe.forEach(function (b) { b.disabled = false; }); });
    }
    form.onsubmit = function (e) { e.preventDefault(); los(false); };
    // Es gibt kein "Passwort vergessen", deshalb vor dem Anlegen einmal darauf hinweisen
    form.querySelector(".neu").onclick = async function () {
      if (/^[A-Za-z0-9_-]{3,16}$/.test(name.value.trim()) && passwort.value.length >= 6 && auth) {
        if (await frage("Passwort gemerkt?", "Vergisst du dein Passwort, kommst du nicht mehr an deinen Spielstand. Schreib es dir auf oder speichere es auf deinem Gerät.", ["Konto erstellen", "Zurück"]) !== 0) return;
      }
      los(true);
    };
  }

  function verbindeKonto(w, danach) {
    var fehler = w.querySelector(".konto > .fehler");
    verbindeZugang(w, danach);
    w.querySelector(".google").onclick = function () {
      var b = this;
      fehler.textContent = "";
      b.disabled = true;
      anmelden(mitGoogle()).then(function () { zeigeStatus(); if (!gesperrt && danach) danach(); }, function (e) {
        b.disabled = false;
        console.warn("Konto:", e.code || e.message);
        if (e.code === "auth/popup-closed-by-user" || e.code === "auth/cancelled-popup-request") return;
        fehler.textContent = e.code === "auth/popup-blocked" ? "Der Browser hat das Google-Fenster blockiert. Erlaube Pop-ups für diese Seite und versuch es noch mal." :
          e.code === "auth/unauthorized-domain" ? "Diese Internetadresse ist in Firebase noch nicht freigegeben." :
          "Die Anmeldung hat nicht geklappt. Dein Fortschritt auf diesem Gerät ist unverändert. Prüf die Verbindung und versuch es noch mal.";
      });
    };
    w.querySelector(".raus").onclick = function () {
      var b = this;
      b.disabled = true;
      fehler.textContent = "";
      abmelden().catch(function (e) {
        console.warn("Konto:", e.message);
        b.disabled = false;
        fehler.textContent = "Dein letzter Fortschritt ist noch nicht im Konto. Prüf die Verbindung und melde dich dann ab.";
      });
    };
  }

  // Bild auf 128 x 128 verkleinern (Mitte), als JPEG in Base64
  function verkleinere(quelle) {
    return new Promise(function (ok, nein) {
      var b = new Image();
      b.onload = function () {
        var s = Math.min(b.naturalWidth, b.naturalHeight), c = document.createElement("canvas");
        c.width = c.height = 128;
        c.getContext("2d").drawImage(b, (b.naturalWidth - s) / 2, (b.naturalHeight - s) / 2, s, s, 0, 0, 128, 128);
        ok(c.toDataURL("image/jpeg", 0.85).split(",")[1]);
      };
      b.onerror = function () { nein(new Error("Bild nicht lesbar")); };
      b.src = quelle;
    });
  }

  var AVATARE = ["fahrerin", "fahrer", "pilot", "biker", "coupe", "limousine", "jeep", "superbike"];
  var AVATAR_NAMEN = ["Fahrerin", "Fahrer", "Fahrer im Kapuzenpulli", "Fahrer im schwarzen Shirt", "Sportwagen", "Limousine", "Geländewagen", "Motorrad"];

  // Profil im Spiel: profil = {"name": ..., "bild": Base64-JPEG}
  function oeffneProfil(profilJson) {
    if (offen) return;
    var p = JSON.parse(profilJson);
    var w = offen = fenster('<h2>Dein Profil</h2><div class="kopf"><img alt="Dein Profilbild"><label>Name im Spiel<input type="text" maxlength="16" autocomplete="off" spellcheck="false"></label></div>' +
      '<div class="bilder"></div><button class="knopf foto">Eigenes Foto wählen</button><input type="file" accept="image/*" hidden><p class="fehler bildfehler" role="alert"></p>' +
      kontoHtml() + '<div class="ende"><button class="knopf haupt">Fertig</button></div>', "Dein Profil");
    var gross = w.querySelector(".kopf img"), name = w.querySelector("input[type=text]"), datei = w.querySelector("input[type=file]");
    var knoepfe = [];
    function zeig() { gross.src = p.bild ? "data:image/jpeg;base64," + p.bild : basis + "avatare/fahrer.jpg" + version; }
    function nimm(quelle, knopf) {
      w.querySelector(".bildfehler").textContent = "";
      return verkleinere(quelle).then(function (b) {
        p.bild = b;
        knoepfe.forEach(function (k) { k.setAttribute("aria-pressed", k === knopf); });
        zeig();
      }, function () { w.querySelector(".bildfehler").textContent = "Dieses Bild lässt sich nicht öffnen. Nimm ein anderes."; });
    }
    AVATARE.forEach(function (a, i) {
      var b = document.createElement("button"), url = basis + "avatare/" + a + ".jpg" + version;
      b.setAttribute("aria-label", AVATAR_NAMEN[i]);
      b.setAttribute("aria-pressed", "false");
      b.innerHTML = '<img alt="" src="' + url + '">';
      b.onclick = function () { nimm(url, b); };
      knoepfe.push(b);
      w.querySelector(".bilder").appendChild(b);
    });
    name.value = p.name;
    zeig();
    w.querySelector(".foto").onclick = function () { datei.click(); };
    datei.onchange = function () {
      if (!datei.files[0]) return;
      var url = URL.createObjectURL(datei.files[0]);
      nimm(url, null).then(function () { URL.revokeObjectURL(url); });
      datei.value = "";
    };
    function fertig() {
      p.name = name.value.trim();
      offen = null;
      w.host.remove();
      var canvas = document.getElementById("canvas");
      if (canvas) canvas.focus();
      if (profilRueckruf && !gesperrt) profilRueckruf(JSON.stringify(p));
    }
    w.querySelector(".ende .haupt").onclick = fertig;
    w.addEventListener("keydown", function (e) { if (e.key === "Escape" || (e.key === "Enter" && e.target === name)) fertig(); });
    verbindeKonto(w, function () {
      if (!name.value.trim() && nutzer.displayName) name.value = nutzer.displayName.split(" ")[0].slice(0, 16);
    });
    zeigeStatus();
  }

  // Startseite: nur Anmelden und Abmelden
  function oeffneKonto() {
    if (offen) return;
    var w = offen = fenster("<h2>Dein Games-Konto</h2>" + kontoHtml() + '<div class="ende"><button class="knopf haupt">Fertig</button></div>', "Dein Konto");
    var zu = function () { offen = null; w.host.remove(); };
    w.querySelector(".ende .haupt").onclick = zu;
    w.addEventListener("keydown", function (e) { if (e.key === "Escape") zu(); });
    verbindeKonto(w);
    zeigeStatus();
  }

  var hoerer = [];
  function melde() { hoerer.forEach(function (f) { f(); }); }

  // ------------------------------------------------------------ Kartenauswahl

  // Zurück zur Startseite. verlust: was dabei verloren geht, dann wird vorher gefragt.
  var wechselt = false;
  async function zurKartenwahl(verlust) {
    if (wechselt) return;
    wechselt = true;
    if (verlust && await frage("Andere Karte wählen?", verlust, ["Karte wählen", "Zurück"]) !== 0) { wechselt = false; return; }
    try { await mitFrist(allesGespeichert(), 3000); } catch (e) { console.warn("Konto:", e.message); }
    wechselt = false;     // Zurück-Taste im Browser kann diese Seite unverändert wieder zeigen
    location.href = basis || "./";
  }

  // Wartet, bis der letzte Spielstand wirklich im Konto oder im Browser liegt
  async function allesGespeichert() {
    if (modus === "konto") {
      await hochladen();      // vielleicht noch ein älterer Upload
      return hochladen();
    }
    // Godot schreibt erst kurz nach dem Speichern in die IndexedDB
    for (var i = 0; gastText && i < 30 && await liesGastDatei() !== gastText; i++)
      await new Promise(function (ok) { setTimeout(ok, 100); });
  }

  // ------------------------------------------------------------ Schnittstelle

  window.Konto = {
    /// Startseite
    startseite: function (beiAenderung) {
      hoerer.push(beiAenderung);
      return vorbereiten().then(melde);
    },
    verfuegbar: !!cfg,
    angemeldet: function () { return modus === "konto" ? (nutzer.displayName || kontoName()) : ""; },
    oeffneKonto: oeffneKonto,
    istAdmin: function () { return modus === "konto" && admin; },
    oeffneAdmin: oeffneAdmin,
    adminText: function () { return neuePost ? "Admin (" + neuePost + ")" : "Admin"; },
    schreibeAdmin: schreibeAdmin,
    abmelden: abmeldenMitFrage,

    /// Spiel starten, sobald feststeht, welcher Spielstand gilt
    starten: function (engine, optionen) {
      imSpiel = true;
      return vorbereiten().then(sperreOhneKonto).then(pruefeSperre).then(function () {
        if (modus === "konto") still(hochladen(true));
        // Vor dem Spiel, denn das sucht gleich beim Start nach window.Online
        if (modus === "konto" && onlineKarte()) return ladeSkript("../online.js").then(function () { still(starteOnline()); }).catch(function (e) { console.warn("Konto:", e.message); });
      }).then(function () {
        gestartet = true;
        return engine.startGame(optionen);
      });
    },

    /// Aufrufe aus Godot. laden: "datei" = Godot liest seine eigene Datei, sonst "text:" + Spielstand
    laden: function () {
      if (modus === "konto") return "text:" + kopie.text;
      return lies("fl_gast_uebernommen") ? "text:" : "datei";
    },
    /// 0 = Godot speichert selbst im Browser, 1 = im Konto, 2 = ein anderes Gerät hat übernommen
    speichern: function (text) {
      if (gesperrt) return 1;
      if (modus !== "konto") {
        gastText = text;
        weg("fl_gast_uebernommen");
        return 0;
      }
      if (abgehaengt) return 2;
      if (text !== kopie.text || uebergeben.length) {
        kopie.text = text;
        if (!kopie.schmutzig) { kopie.schmutzig = true; kopie.seit = Date.now(); }
        var eilig = uebergeben.length > 0;
        kopie.erledigt = (kopie.erledigt || []).concat(uebergeben);
        uebergeben = [];
        merkeKopie();
        if (eilig) still(hochladen());
      }
      return 1;
    },
    /// Änderungen vom Admin als JSON-Liste. Das Spiel führt sie aus und speichert sofort danach.
    auftraege: function () {
      var a = auftraege;
      auftraege = [];
      if (abgehaengt || gesperrt) a = [];
      uebergeben = a.map(function (x) { return x.id; });
      return "[" + a.map(function (x) { return x.text; }).join(",") + "]";
    },
    beiAuftrag: function (f) {
      auftragRueckruf = f;
      if (auftraege.length) f();
    },
    hinweis: function (titel, text) { frage(titel, text, ["OK"]); },
    /// Das Spiel muss neu laden, z. B. weil das aktuelle Auto weg ist
    neuStarten: function (titel, text) {
      gesperrt = true;
      frage(titel, text, ["Weiter"]).then(function () { return hochladen(); }).catch(function () {}).then(function () { location.reload(); });
    },
    zurKartenwahl: zurKartenwahl,
    oeffnen: oeffneProfil,
    beiProfil: function (f) { profilRueckruf = f; }
  };
})();
