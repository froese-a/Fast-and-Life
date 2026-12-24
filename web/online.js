// Online spielen: Verbindung zu den anderen Spielern auf derselben Karte und das Chat-Fenster.
// Läuft nur auf den Online-Karten (spiel.html?karte=online-...), konto.js lädt die Datei nach der
// Anmeldung. Alles liegt in der Realtime Database des Firebase-Projekts (kostenloser Spark-Tarif),
// wer was schreiben darf, regeln web/firebase/database.rules.json.
//
//   online/<karte>/<raum>/spieler/<platz>  wer da ist: Name, Auto, Lack
//                        /pos/<platz>      seine Lage, etwa achtmal in der Sekunde überschrieben
//                        /chat/<platz>     seine letzte Nachricht (es gibt keinen Verlauf)
//                        /rennen           Startzeit des angesagten Rennens
//                        /fahrer/<platz>   wer mitfährt und wann er im Ziel war
//
// Ein Raum hat acht Plätze. Man kommt immer in den ersten Raum, in dem noch einer frei ist.
// Godot (scripts/online_play.gd) holt sich mit Online.hole() jedes Bild die Neuigkeiten ab.
(function () {
  "use strict";
  var PLAETZE = 8, RAEUME = 12;
  var VERBINDEN = 12000;           // ms, dann gilt die Datenbank als nicht erreichbar
  var PAUSE = 5 * 60000;           // ms im Hintergrund, dann macht man seinen Platz frei
  var CHAT_ALT = 2 * 60000;        // ältere Nachrichten zeigt man beim Dazukommen nicht mehr
  var CHAT_PAUSE = 1500;           // ms zwischen zwei eigenen Nachrichten
  var SCHLIMM = /(arschl\w*|fick\w*|fuck\w*|hurens\w*|nutte\w*|schlampe\w*|wichs\w*|missgeburt\w*|spast\w*|nigg\w*|neger\w*|fotze\w*|bitch\w*|cunt\w*|schwuchtel\w*|vergas\w*|heil hitler|sieg heil|porno\w*)/gi;

  var k = null;                    // Zugang zu konto.js: {karte, uid, name, adressen, lade, fenster, frage, sendePost}
  var karte = "", db = null, raum = 0, platz = -1, ort = null;
  var schluessel = Math.random().toString(36).slice(2, 10);   // unterscheidet zwei Tabs mit demselben Konto
  var post = [];                   // Neuigkeiten für Godot
  var aussehen = null;             // zuletzt von Godot gemeldet: {n, a, f, h, g}
  var leute = {};                  // Platz -> Eintrag unter spieler/
  var verlauf = [];                // Chat seit dem Laden: {n, t, uid, ich}
  var gesehen = {};                // Platz -> Zeit der letzten Nachricht
  var fahrt = null;                // eigener Eintrag unter fahrer/
  var ende = [];                   // Abmelden von den Datenbank-Ereignissen
  var sucht = false, vorbei = false, uhr = 0, letzter = 0;
  var stumm = {};
  try { stumm = JSON.parse(localStorage.getItem("fl_stumm")) || {}; } catch (e) {}

  function melde() { post.push([].slice.call(arguments)); }
  function jetzt() { return Date.now() + uhr; }
  function warte(ms) { return new Promise(function (ok) { setTimeout(ok, ms); }); }

  // Texte von anderen Spielern: keine Steuerzeichen, begrenzte Länge, grobe Wörter durch Sterne ersetzt
  function sauber(text, laenge) {
    return Array.from(String(text == null ? "" : text).replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]/g, " "))
      .slice(0, laenge).join("").replace(SCHLIMM, function (w) { return "*".repeat(w.length); }).replace(/\s+/g, " ").trim();
  }
  // Die Schrift im Spiel kennt keine Emojis, im Chat-Fenster stehen sie richtig da
  function ohneEmoji(text) {
    return text.replace(/[\p{Extended_Pictographic}\u{1F1E6}-\u{1F1FF}\u{1F3FB}-\u{1F3FF}\u200d\ufe0f\u20e3]/gu, "").replace(/\s+/g, " ").trim() || "(Emoji)";
  }

  // ------------------------------------------------------------ Verbinden

  // Welche Adresse die Datenbank hat, hängt vom Standort ab, der beim Anlegen gewählt wurde
  async function verbinde() {
    var adressen = [].concat(k.adressen);
    for (var i = 0; i < adressen.length; i++) {
      var d = firebase.app().database(adressen[i]);
      if (await erreichbar(d)) return d;
      d.goOffline();
    }
    return null;
  }

  function erreichbar(d) {
    return new Promise(function (ok) {
      var r = d.ref(".info/connected");
      var frist = setTimeout(function () { r.off(); ok(false); }, VERBINDEN);
      r.on("value", function (s) {
        if (!s.val()) return;
        clearTimeout(frist);
        r.off();
        ok(true);
      });
    });
  }

  async function starte(zugang) {
    k = zugang;
    karte = k.karte;
    try {
      await k.lade();
      db = await verbinde();
    } catch (e) { console.warn("Online:", e.message); }
    if (!db) return aus("Online spielen ist noch nicht eingerichtet oder gerade nicht erreichbar.");
    db.ref(".info/serverTimeOffset").on("value", function (s) {
      uhr = s.val() || 0;
      melde("uhr", jetzt());
    });
    var warDa = false;
    db.ref(".info/connected").on("value", function (s) {
      if (s.val()) {
        if (warDa) zurueck();
        warDa = true;
      } else if (warDa && platz >= 0) melde("status", "weg");
    });
    await suchePlatz();
  }

  function aus(text) {
    vorbei = true;
    raeume();
    melde("status", "fehler", text);
  }

  function eintrag() {
    var a = aussehen || {};
    var e = { u: k.uid, k: schluessel, n: sauber(a.n, 16) || sauber(k.name, 16) || "Fahrer " + (100 + k.uid.split("").reduce(function (s, c) { return (s * 31 + c.charCodeAt(0)) % 900; }, 7)), a: String(a.a || "pico").slice(0, 40), h: a.h | 0 };
    if (/^[0-9a-f]{6}$/.test(a.f || "")) e.f = a.f;
    if (/^[a-z]{1,12}$/.test(a.g || "")) e.g = a.g;
    return e;
  }

  // Ersten freien Platz nehmen. Die Regeln lassen jeden Platz nur einmal vergeben: Kommen zwei
  // gleichzeitig, bekommt ihn einer, und der andere versucht den nächsten.
  async function suchePlatz() {
    if (sucht || vorbei) return;
    sucht = true;
    try {
      for (var r = 1; r <= RAEUME; r++) {
        for (var versuch = 0; versuch < 4; versuch++) {
          var hier = db.ref("online/" + karte + "/" + r);
          var belegt = {}, meiner = -1;
          (await frist(hier.child("spieler").get())).forEach(function (s) {
            belegt[s.key] = true;
            if (s.val().u === k.uid) meiner = +s.key;
          });
          var p = meiner;
          for (var i = 0; p < 0 && i < PLAETZE; i++) if (!belegt[i]) p = i;
          if (p < 0) break;                       // voll, nächster Raum
          try {
            await abmeldung(hier, p);
            await frist(hier.child("spieler/" + p).set(eintrag()));
          } catch (e) {
            if (!verboten(e)) throw e;
            await hier.onDisconnect().cancel().catch(function () {});
            if (versuch === 3 && !Object.keys(belegt).length) throw e;    // leer und trotzdem verboten
            continue;
          }
          raum = r; platz = p; ort = hier;
          setzeEin();
          return;
        }
      }
      aus("Gerade sind alle Räume voll. Versuch es später noch mal.");
    } catch (e) {
      console.warn("Online:", e.message);
      if (verboten(e)) aus("Online spielen ist noch nicht freigeschaltet (Regeln der Datenbank fehlen).");
      else setTimeout(suchePlatz, 5000);
    } finally { sucht = false; }
  }

  function verboten(e) { return /permission.denied/i.test((e.code || "") + " " + e.message); }
  function frist(p) { return Promise.race([p, warte(VERBINDEN).then(function () { throw new Error("Zeit abgelaufen"); })]); }

  // Beim Abbruch der Verbindung räumt der Server den Platz selbst auf
  function abmeldung(hier, p) {
    var w = {};
    ["spieler", "pos", "chat", "fahrer"].forEach(function (n) { w[n + "/" + p] = null; });
    return frist(hier.onDisconnect().update(w));
  }

  function hoere(ref, ereignis, f) {
    ref.on(ereignis, f, function (e) { console.warn("Online:", e.message); });
    ende.push(function () { ref.off(ereignis, f); });
  }

  function setzeEin() {
    leute = {}; gesehen = {}; fahrt = null;
    melde("ich", platz, raum);
    melde("uhr", jetzt());
    var spieler = ort.child("spieler");
    function da(s) {
      if (+s.key === platz) {
        if (s.val().k !== schluessel) { aus("Du spielst jetzt auf einem anderen Gerät oder in einem anderen Tab online."); }
        return;
      }
      var v = s.val();
      leute[s.key] = v;
      melde("da", +s.key, { n: sauber(v.n, 16) || "Fahrer", a: v.a, f: v.f || "", h: v.h | 0, g: v.g || "" });
      zeigeLeute();
    }
    hoere(spieler, "child_added", da);
    hoere(spieler, "child_changed", da);
    hoere(spieler, "child_removed", function (s) {
      if (+s.key === platz) {
        // Eine alte Verbindung von uns ist erst jetzt abgelaufen und hat den Platz mitgenommen
        if (!vorbei) nimmPlatzWieder();
        return;
      }
      delete leute[s.key];
      melde("weg", +s.key);
      zeigeLeute();
    });
    function lage(s) { if (+s.key !== platz && leute[s.key]) melde("pos", +s.key, String(s.val())); }
    hoere(ort.child("pos"), "child_added", lage);
    hoere(ort.child("pos"), "child_changed", lage);
    function wort(s) {
      var v = s.val(), p = +s.key, ich = p === platz;
      if (gesehen[p] === v.z || v.z < jetzt() - CHAT_ALT) return;
      // Eigene Nachrichten kommen zweimal: erst mit geschätzter, dann mit der Zeit vom Server
      var doppelt = ich && gesehen[p] && letzterText === v.t && Math.abs(v.z - gesehen[p]) < 5000;
      gesehen[p] = v.z;
      if (ich) letzterText = v.t;
      var wer = ich ? { n: "Du", u: k.uid } : leute[p];
      if (doppelt || !wer || stumm[wer.u]) return;
      var text = sauber(v.t, 120);
      if (!text) return;
      var name = ich ? "Du" : sauber(wer.n, 16) || "Fahrer";
      verlauf.push({ n: name, t: text, uid: wer.u, ich: ich });
      if (verlauf.length > 60) verlauf.shift();
      melde("chat", p, ohneEmoji(name), ohneEmoji(text));
      zeigeVerlauf();
    }
    hoere(ort.child("chat"), "child_added", wort);
    hoere(ort.child("chat"), "child_changed", wort);
    hoere(ort.child("rennen"), "value", function (s) { if (s.val()) melde("rennen", s.val().s, s.val().p); });
    function faehrt(s) { melde("fahrer", +s.key, s.val().r, s.val().z); }
    hoere(ort.child("fahrer"), "child_added", faehrt);
    hoere(ort.child("fahrer"), "child_changed", faehrt);
    zeigeLeute();
  }
  var letzterText = "";

  function raeume() {
    ende.forEach(function (f) { f(); });
    ende = [];
    leute = {};
    platz = -1;
    zeigeLeute();
  }

  function schreibe(pfad, wert) {
    return ort.child(pfad).set(wert).catch(function (e) { console.warn("Online:", pfad, e.message); });
  }

  // Leitung war kurz weg: Der Server hat den Platz freigegeben, also neu belegen
  function zurueck() {
    if (vorbei || platz < 0) return;
    nimmPlatzWieder();
  }

  async function nimmPlatzWieder() {
    if (nimmt) return;
    nimmt = true;
    var hier = ort, p = platz;
    try {
      await abmeldung(hier, p);
      await frist(hier.child("spieler/" + p).set(eintrag()));
      if (fahrt) schreibe("fahrer/" + p, fahrt);
      melde("status", "da");
    } catch (e) {
      console.warn("Online:", e.message);
      if (verboten(e)) {                           // inzwischen vergeben: neuen suchen
        raeume();
        melde("status", "");
        nimmt = false;
        suchePlatz();
      }
    } finally { nimmt = false; }
  }
  var nimmt = false;

  // ------------------------------------------------------------ Im Hintergrund

  var ruhe = 0;
  document.addEventListener("visibilitychange", function () {
    clearTimeout(ruhe);
    if (!db || vorbei) return;
    if (document.visibilityState === "hidden") {
      ruhe = setTimeout(function () {
        if (platz < 0) return;
        raeume();
        db.goOffline();
        melde("status", "");
      }, PAUSE);
    } else {
      db.goOnline();
      if (platz < 0) suchePlatz();
    }
  });

  // ------------------------------------------------------------ Chat-Fenster

  var w = null;                    // offenes Fenster
  var STIL = "<style>.chat{display:flex;flex-direction:column;gap:12px;max-height:min(560px,calc(100dvh - 90px));overflow:auto}" +
    ".zeilen{flex:1;min-height:90px;overflow:auto;padding:10px 12px;background:#0d0a18;border:2px solid #3b3158;border-radius:10px}" +
    ".zeilen p{margin:0 0 6px;color:#f3effb;overflow-wrap:anywhere}.zeilen b{color:#8fd0ff}.zeilen .ich b{color:#ffcc4d}.zeilen .leer{color:#b9b0cf}" +
    ".chat form{display:flex;gap:10px}.chat form input{flex:1;min-width:0;margin:0}" +
    ".leute{flex:none;max-height:132px;overflow:auto}.leute div{display:flex;gap:8px;align-items:center;padding:3px 0}.leute span{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}" +
    ".leute button{min-height:44px;padding:0 12px;background:#2b2342;border:2px solid #4a3f6e;border-radius:10px;font-size:15px}" +
    ".chat .klein{margin:0;font-size:14px}.chat h2{margin:0}.chat .kopfzeile{display:flex;justify-content:space-between;align-items:center;gap:10px}</style>";

  function oeffne() {
    if (w || platz < 0) return;
    w = k.fenster(STIL + '<div class="chat"><div class="kopfzeile"><h2>Chat</h2><button class="knopf zu">Schließen</button></div>' +
      '<div class="zeilen" aria-live="polite"></div>' +
      '<form><input type="text" maxlength="120" autocomplete="off" enterkeyhint="send" aria-label="Deine Nachricht" placeholder="Nachricht an alle hier"><button class="knopf haupt">Senden</button></form>' +
      '<p class="fehler" role="alert"></p><div class="leute"></div>' +
      '<p class="klein">Schreib nichts Persönliches wie Adresse oder Telefonnummer. „Melden“ schickt dem Admin die letzten Nachrichten dieses Spielers.</p></div>', "Chat");
    var feld = w.querySelector("input"), fehler = w.querySelector(".fehler");
    w.querySelector(".zu").onclick = schliesse;
    w.addEventListener("keydown", function (e) { if (e.key === "Escape") schliesse(); });
    w.querySelector("form").onsubmit = function (e) {
      e.preventDefault();
      var text = sauber(feld.value, 120);
      if (!text) { schliesse(); return; }
      if (Date.now() - letzter < CHAT_PAUSE) { fehler.textContent = "Nicht so schnell, warte einen Moment."; return; }
      if (platz < 0) { fehler.textContent = "Gerade besteht keine Verbindung."; return; }
      letzter = Date.now();
      fehler.textContent = "";
      feld.value = "";
      ort.child("chat/" + platz).set({ t: text, z: firebase.database.ServerValue.TIMESTAMP }).catch(function (x) {
        console.warn("Online:", x.message);
        if (w) fehler.textContent = "Das hat nicht geklappt, versuch es noch mal.";
      });
    };
    zeigeVerlauf();
    zeigeLeute();
    feld.focus();
  }

  function schliesse() {
    if (!w) return;
    w.host.remove();
    w = null;
    var canvas = document.getElementById("canvas");
    if (canvas) canvas.focus();
  }

  function zeigeVerlauf() {
    if (!w) return;
    var z = w.querySelector(".zeilen");
    z.textContent = "";
    var sichtbar = verlauf.filter(function (v) { return !stumm[v.uid]; });
    sichtbar.forEach(function (v) {
      var p = document.createElement("p"), b = document.createElement("b");
      b.textContent = v.n + ": ";
      p.className = v.ich ? "ich" : "";
      p.appendChild(b);
      p.appendChild(document.createTextNode(v.t));
      z.appendChild(p);
    });
    if (!sichtbar.length) {
      var leer = document.createElement("p");
      leer.className = "leer";
      leer.textContent = "Noch keine Nachrichten.";
      z.appendChild(leer);
    }
    z.scrollTop = z.scrollHeight;
  }

  function zeigeLeute() {
    if (!w) return;
    var l = w.querySelector(".leute");
    l.textContent = "";
    Object.keys(leute).forEach(function (p) {
      var v = leute[p], d = document.createElement("div"), s = document.createElement("span");
      s.textContent = sauber(v.n, 16) || "Fahrer";
      d.appendChild(s);
      d.appendChild(knopf(stumm[v.u] ? "Wieder hören" : "Stumm", function () {
        if (stumm[v.u]) delete stumm[v.u]; else stumm[v.u] = 1;
        try { localStorage.setItem("fl_stumm", JSON.stringify(stumm)); } catch (e) {}
        zeigeVerlauf();
        zeigeLeute();
      }));
      d.appendChild(knopf("Melden", function () { meldeSpieler(v); }));
      l.appendChild(d);
    });
  }

  function knopf(text, f) {
    var b = document.createElement("button");
    b.type = "button";
    b.textContent = text;
    b.onclick = f;
    return b;
  }

  async function meldeSpieler(v) {
    var name = sauber(v.n, 16) || "Fahrer";
    if (await k.frage(name + " melden?", "Der Admin bekommt den Namen und die letzten Nachrichten dieses Spielers.", ["Melden", "Abbrechen"]) !== 0) return;
    var worte = verlauf.filter(function (x) { return x.uid === v.u; }).slice(-4).map(function (x) { return x.t; }).join(" / ");
    var text = ("Meldung aus dem Online-Chat: " + name + " (" + v.u + ") schrieb: " + (worte || "nichts")).slice(0, 500);
    var ok = await k.sendePost(text).catch(function (e) { console.warn("Online:", e.message); return null; });
    k.frage(ok ? "Gemeldet" : "Das hat nicht geklappt", ok ? "Danke, der Admin sieht sich das an. Mit „Stumm“ liest du nichts mehr von diesem Spieler." :
      ok === false ? "Du hast schon fünf Nachrichten beim Admin liegen. Warte, bis sie gelesen sind." : "Prüf die Verbindung und versuch es noch mal.", ["OK"]);
  }

  // ------------------------------------------------------------ Schnittstelle für Godot

  window.Online = {
    starte: starte,
    /// Alles Neue seit dem letzten Aufruf als JSON-Liste, "" = nichts
    hole: function () {
      if (!post.length) return "";
      var t = JSON.stringify(post);
      post = [];
      return t;
    },
    sende: function (text) { if (platz >= 0 && !nimmt) schreibe("pos/" + platz, text); },
    ich: function (json) {
      aussehen = JSON.parse(json);
      if (platz >= 0 && !nimmt) schreibe("spieler/" + platz, eintrag());
    },
    rennen: function (s) { if (platz >= 0) schreibe("rennen", { s: s, p: platz }); },
    mitfahren: function (s) { if (platz >= 0) schreibe("fahrer/" + platz, fahrt = { r: s, z: 0 }); },
    ziel: function (z) { if (platz >= 0 && fahrt) schreibe("fahrer/" + platz, fahrt = { r: fahrt.r, z: z }); },
    chat: oeffne
  };
})();
