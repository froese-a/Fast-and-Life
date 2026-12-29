// Admin-Bereich: Liste aller Spieler mit Konto und Änderungen an ihren Spielständen.
// Wird von konto.js erst geladen, wenn der Admin auf seinen Knopf tippt.
//
// Der Organisator steht nur in den Firestore-Regeln, weitere Admins ernennt er auf der Games-Seite
// (admin.html im Repository Games). Ohne diese Rechte liefert Firebase nichts, auch wenn jemand dieses
// Skript von Hand startet.
// Jede Änderung ist ein Auftrag (auftraege/<id>), den das Spiel des Spielers ausführt:
// SaveGame.apply_admin in scripts/save_game.gd. fuehreAus() unten rechnet dasselbe für die Anzeige.
(function () {
  "use strict";
  var MAX_GELD = 999999999999;
  // Feld, Beschriftung, kleinster und größter Wert
  var FELDER = [
    ["geld", "Geld ($)", 0, MAX_GELD], ["sparen", "Sparkonto ($)", 0, MAX_GELD],
    ["stellplaetze", "Stellplätze", 1, 10], ["punkte", "Punkte in Flensburg", 0, 7],
    ["nitro", "Nitro-Flaschen", 0, 5], ["pakete", "Reparaturpakete", 0, 99],
    ["health", "Gesundheit (Stufe)", 0, 4], ["stamina", "Ausdauer (Stufe)", 0, 4],
    ["police", "Weniger Polizei (Stufe)", 0, 5]
  ];
  var STIL = "" +
    ".fenster{max-width:820px}.oben{display:flex;flex-wrap:wrap;gap:10px;align-items:center;margin-bottom:14px}.oben h2{flex:1;margin:0;min-width:0;overflow-wrap:anywhere}" +
    "@media(max-width:600px){.oben h2{flex:1 0 100%;order:-1}}" +
    "h3{margin:24px 0 10px;padding-top:18px;border-top:1px solid #3b3158;font-size:19px}" +
    ".fenster input,.fenster select{display:block;width:100%;min-height:48px;padding:10px 12px;font:inherit;color:#f3effb;background:#0d0a18;border:2px solid #4a3f6e;border-radius:10px}" +
    "select:focus-visible{outline:3px solid #ffcc4d;outline-offset:2px}" +
    ".liste{display:grid;gap:8px;margin-top:12px}.spieler{display:flex;gap:14px;align-items:center;width:100%;padding:10px 14px;text-align:left;background:#231c38;border:2px solid #3b3158;border-radius:10px}" +
    ".spieler:hover{border-color:#ff59cc}.spieler img{flex:none;width:48px;height:48px;border-radius:50%;object-fit:cover}.spieler span{flex:1;min-width:0;overflow-wrap:anywhere}" +
    "small{display:block;color:#b9b0cf;font-size:15px}.wartet{color:#ffcc4d}" +
    ".felder{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:12px;margin-bottom:12px}.felder label{color:#b9b0cf;font-size:15px}.felder input{margin-top:4px;font-size:18px}" +
    ".zeile{display:flex;flex-wrap:wrap;gap:8px;align-items:center;padding:8px 0;border-bottom:1px solid #2b2342}.zeile span{flex:1;min-width:180px}" +
    ".reihe{display:flex;flex-wrap:wrap;gap:10px;margin-top:12px}.reihe>input,.reihe>select{flex:1;width:auto;min-width:200px}" +
    ".gesperrt{color:#ff9d8a}.werte{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:12px;margin:0}.werte dt{color:#b9b0cf;font-size:15px}.werte dd{margin:0;font-size:18px}" +
    ".post{white-space:pre-wrap;overflow-wrap:anywhere}.rot{border-color:#b3453a;color:#ffb3a6}pre{max-height:220px;overflow:auto;padding:12px;background:#0d0a18;border-radius:10px;font-size:13px;user-select:all;-webkit-user-select:all}" +
    "ol{margin:0 0 14px;padding-left:24px;color:#b9b0cf}li{margin-bottom:8px}a{color:#ffcc4d}.meldung{min-height:26px;margin:12px 0 0;color:#8cf09a}.meldung.fehler{color:#ff9d8a;display:block}";

  // ------------------------------------------------------------ Spielstand lesen (Godot ConfigFile)

  // Liefert {"player/money": 3000, ...}. Wirft, wenn etwas nicht lesbar ist.
  function liesSpielstand(text) {
    var i = 0, werte = {}, bereich = "";
    function luecke() { while (i < text.length && /\s/.test(text[i])) i++; }
    function erwarte(z) { luecke(); if (text[i] !== z) throw new Error("Spielstand: " + z + " fehlt bei " + i); i++; }
    function folge(ende, lesen) {
      for (;;) {
        luecke();
        if (text[i] === ende) { i++; return; }
        if (i >= text.length) throw new Error("Spielstand: Ende fehlt");
        lesen();
        luecke();
        if (text[i] === ",") i++;
      }
    }
    function wert() {
      luecke();
      var z = text[i], m;
      if (z === "&" || z === "^") z = text[++i];
      if (z === '"') {
        var s = "";
        for (i++; text[i] !== '"'; i++) {
          if (i >= text.length) throw new Error("Spielstand: Text ohne Ende");
          if (text[i] !== "\\") { s += text[i]; continue; }
          i++;
          if (text[i] === "u") { s += String.fromCharCode(parseInt(text.substr(i + 1, 4), 16)); i += 4; }
          else s += { n: "\n", t: "\t", r: "\r" }[text[i]] || text[i];
        }
        i++;
        return s;
      }
      if (z === "[") { var a = []; i++; folge("]", function () { a.push(wert()); }); return a; }
      if (z === "{") { var o = {}; i++; folge("}", function () { var k = wert(); erwarte(":"); o[k] = wert(); }); return o; }
      if ((m = /^[-+]?(\d[\d.]*(e[-+]?\d+)?|inf|nan)/i.exec(text.substr(i, 40)))) { i += m[0].length; return Number(m[0]) || 0; }
      if ((m = /^[A-Za-z_]\w*/.exec(text.substr(i, 60)))) {
        i += m[0].length;
        if (m[0] === "true") return true;
        if (m[0] === "false") return false;
        if (m[0] === "null") return null;
        if (text[i] === "[") { while (text[i] !== "(") i++; }   // Array[int]([...])
        erwarte("(");
        var teile = [];
        folge(")", function () { teile.push(wert()); });
        return teile.length === 1 ? teile[0] : teile;           // Color(...), Vector3(...)
      }
      throw new Error("Spielstand: unbekannt bei " + i);
    }
    for (;;) {
      luecke();
      if (i >= text.length) return werte;
      var zeile = /^(\[([^\]]+)\]|([^=\s]+)\s*=)/.exec(text.slice(i, i + 200));
      if (!zeile) throw new Error("Spielstand: unbekannt bei " + i);
      i += zeile[0].length;
      if (zeile[2]) bereich = zeile[2]; else werte[bereich + "/" + zeile[3]] = wert();
    }
  }

  function vereinfache(w) {
    function hol(k, sonst) { return w[k] === undefined || w[k] === null ? sonst : w[k]; }
    var f = hol("player/skills", {}), p = hol("player/profile", {}), t = hol("cars/tuning", {}), stufen = {};
    Object.keys(t).forEach(function (id) {
      stufen[id] = ["power", "speed", "health", "ram"].reduce(function (n, k) { return n + (+t[id][k] || 0); }, 0);
    });
    return {
      geld: hol("player/money", 3000), sparen: Math.round(hol("bank/savings", 0)), autos: hol("player/owned", ["pico"]).slice(),
      stellplaetze: hol("cars/garage_slots", 4), punkte: hol("stvo/points", 0), nitro: hol("cars/nitros", 0), pakete: hol("cars/repair_packs", 0),
      health: +f.health || 0, stamina: +f.stamina || 0, police: +f.police || 0, siege: hol("player/races_won", 0),
      aktuell: hol("player/current", ""), stufen: stufen, statistik: hol("stats/data", {}), name: String(p.name || ""), bild: String(p.bild || "")
    };
  }

  // Was der Auftrag im Spiel bewirkt, für die Anzeige (Gegenstück: SaveGame.apply_admin)
  function fuehreAus(s, a) {
    if (a.art === "wert") s[a.feld] = a.wert;
    else if (a.art === "geld_plus") s.geld = Math.min(s.geld + a.wert, MAX_GELD);
    else if (a.art === "auto_weg") { s.autos = s.autos.filter(function (x) { return x !== a.auto; }); delete s.stufen[a.auto]; if (!s.autos.length) s.autos = ["pico"]; }
    else if (a.art === "auto_dazu") { if (s.autos.indexOf(a.auto) < 0) s.autos.push(a.auto); }
    else if (a.art === "tuning_weg") delete s.stufen[a.auto];
    else if (a.art === "profil_weg") { s.name = ""; s.bild = ""; }
    else if (a.art === "neustart") { var n = vereinfache({}); n.name = s.name; n.bild = s.bild; return n; }
    if (a.art === "auto_dazu" || a.feld === "stellplaetze") s.stellplaetze = Math.max(s.stellplaetze, s.autos.length);
    return s;
  }

  // ------------------------------------------------------------ Fenster

  function zahl(n) { return Number(n).toLocaleString("de-DE"); }
  // Wert der Statistik als Text (Gegenstück: Stats.text in scripts/stats.gd)
  function statText(w, art) {
    var v = Number(w) || 0, m = Math.floor(v / 60), cs = Math.round(v * 100);
    function komma(n) { return n.toLocaleString("de-DE", { minimumFractionDigits: 1, maximumFractionDigits: 1 }); }
    function zwei(n) { return String(n).padStart(2, "0"); }
    if (art === "zeit") return m >= 60 ? zahl(Math.floor(m / 60)) + " Std. " + m % 60 + " Min." : m + " Min.";
    if (art === "km" || art === "m") return komma(v) + " " + art;
    if (art === "kmh") return Math.round(v) + " km/h";
    if (art === "geld") return zahl(Math.floor(v)) + " $";
    if (art === "runde") return v <= 0 ? "noch keine" : Math.floor(cs / 6000) + ":" + zwei(Math.floor(cs / 100) % 60) + "," + zwei(cs % 100);
    return zahl(Math.floor(v));
  }
  // Heute gespielt (Sekunden). time_today gehört zum letzten Spieltag (Stats.play), der kann länger her sein.
  function heute(st) {
    var d = new Date(), tag = d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
    return st.last_day === tag ? Number(st.time_today) || 0 : 0;
  }
  function plural(n, eins, viele) { return n === 1 ? "1 " + eins : zahl(n) + " " + viele; }

  window.AdminBereich = function (k) {
    var w = k.fenster("<div></div>", "Admin-Bereich"), inhalt = w.querySelector(".fenster > div"), auto = { autos: {}, kaufbar: [], statistik: [] };
    var spieler = [], post = [], alteRegeln = false, ohneSchalter = false, ohneLoeschen = false, ohneSperren = false, nurMitKonto = false, organisator = false, ohneAdmins = false, offen = null, suche = "";
    var stil = document.createElement("style");
    stil.textContent = STIL;
    w.appendChild(stil);
    w.addEventListener("keydown", function (e) { if (e.key === "Escape") zu(); });

    function zu() { w.host.remove(); k.geschlossen(); var c = document.getElementById("canvas"); if (c) c.focus(); }

    // Element bauen: el("button.knopf", "Text", {onclick: ...}, [Kinder])
    function el(art, text, werte, kinder) {
      var t = art.split("."), e = document.createElement(t[0]);
      e.className = t.slice(1).join(" ");
      if (text) e.textContent = text;
      Object.keys(werte || {}).forEach(function (n) { e[n] = werte[n]; });
      (kinder || []).forEach(function (c) { if (c) e.appendChild(c); });
      return e;
    }
    function knopf(text, tun, klasse) { return el("button.knopf" + (klasse || ""), text, { type: "button", onclick: tun }); }
    function zeige(kinder) {
      inhalt.textContent = "";
      kinder.forEach(function (c) { if (c) inhalt.appendChild(c); });
      inhalt.appendChild(el("p.meldung", "", {}));
      inhalt.lastChild.setAttribute("role", "status");
    }
    function melde(text, fehler) {
      var m = inhalt.querySelector(".meldung");
      m.className = "meldung" + (fehler ? " fehler" : "");
      m.textContent = text;
      m.scrollIntoView({ block: "nearest" });
    }
    function autoName(id) { return (auto.autos[id] || {}).name || id; }
    function bild(s) {
      var ok = /^[A-Za-z0-9+\/=]+$/.test(s.bild);
      return el("img", "", { alt: "", src: ok ? "data:image/jpeg;base64," + s.bild : k.basis + "avatare/fahrer.jpg" + k.version });
    }

    // ---------------------------------------------------------- Daten

    async function alle(sammlung) {
      var liste = [], seite = "";
      do {
        var d = await k.anfrage("/" + sammlung + "?pageSize=300" + (seite ? "&pageToken=" + encodeURIComponent(seite) : ""));
        liste = liste.concat(d.documents || []);
        seite = d.nextPageToken;
      } while (seite);
      return liste;
    }

    // Pfade zum Fortschritt eines Kontos in den anderen Spielen der Games-Seite
    function spieleVon(uid) {
      return k.anfrage("/fortschritt/" + uid + "/spiele?mask.fieldPaths=info").then(function (d) {
        return (d.documents || []).map(function (x) { return "fortschritt/" + uid + "/spiele/" + x.name.split("/").pop(); });
      }, function (e) {
        if (e.status !== 403) throw e;
        alteRegeln = true;       // noch Regeln ohne die anderen Spiele, dann gibt es dort auch nichts
        return [];
      });
    }

    async function lade() {
      alteRegeln = ohneSchalter = ohneLoeschen = ohneSperren = ohneAdmins = false;
      var d = await Promise.all([alle("spielstaende"), alle("auftraege"), alle("post").catch(function (e) {
        if (e.status !== 403) throw e;
        alteRegeln = true;       // in der Konsole stehen noch Regeln ohne Nachrichten
        return [];
      }), k.anfrage("/einstellungen/spiel").catch(function (e) {
        if (e.status === 403) alteRegeln = ohneSchalter = true;
        else if (e.status !== 404) throw e;      // 404: noch nie etwas eingestellt
        return {};
      }), k.anfrage("/geloescht/" + k.uid).catch(function (e) {
        if (e.status === 403) alteRegeln = ohneLoeschen = true;
        else if (e.status !== 404) throw e;
      }), alle("gesperrt").catch(function (e) {
        if (e.status !== 403) throw e;
        alteRegeln = ohneSperren = true;
        return [];
      }), spieleVon(k.uid), alle("admins").catch(function (e) {
        if (e.status !== 403) throw e;
        alteRegeln = ohneAdmins = true;
        return [];
      }), k.anfrage("/admin/organisator").then(function () { return true; }, function (e) {
        if (e.status !== 403 && e.status !== 404) throw e;
        return e.status === 404;     // darf lesen, nur steht dort nichts
      })]);
      organisator = d[8];
      nurMitKonto = (((d[3].fields || {}).nurMitKonto) || {}).booleanValue === true;
      spieler = d[0].map(function (x) {
        var f = x.fields || {}, p = { uid: x.name.split("/").pop(), google: (f.name || {}).stringValue || "", zeit: new Date(x.updateTime), wartet: [], sperren: [] };
        try { p.stand = vereinfache(liesSpielstand((f.text || {}).stringValue || "")); }
        catch (e) { console.warn("Admin:", e.message); p.stand = vereinfache({}); p.kaputt = true; }
        return p;
      }).sort(function (a, b) { return b.zeit - a.zeit; });
      d[1].forEach(function (x) {
        var p = spieler.find(function (s) { return s.uid === x.fields.uid.stringValue; });
        var a = JSON.parse(x.fields.text.stringValue);
        if (p) (a.art === "sperre" ? p.sperren : p.wartet).push({ id: x.name.split("/").pop(), a: a });
      });
      d[5].forEach(function (x) {
        var p = spieler.find(function (s) { return s.uid === x.name.split("/").pop(); });
        if (p) p.gesperrt = true;
      });
      d[7].forEach(function (x) {
        var p = spieler.find(function (s) { return s.uid === x.name.split("/").pop(); });
        if (p) p.rolle = ((x.fields || {}).organisator || {}).booleanValue ? "Organisator" : "Admin";
      });
      spieler.forEach(function (p) {
        p.wartet.sort(function (a, b) { return a.id < b.id ? -1 : 1; });
        p.wartet.forEach(function (x) { p.stand = fuehreAus(p.stand, x.a); });
        p.name = p.stand.name || p.google || "Ohne Namen";
      });
      post = d[2].map(function (x) {
        var uid = x.fields.uid.stringValue, p = spieler.find(function (s) { return s.uid === uid; });
        return { id: x.name.split("/").pop(), uid: uid, spieler: p, text: x.fields.text.stringValue, zeit: new Date(x.createTime) };
      }).sort(function (a, b) { return b.zeit - a.zeit; });
      k.post(post.length);
    }

    var nr = 0;
    // Aufträge anlegen: liste = [[uid, auftrag], ...]. Die ID beginnt mit der Uhrzeit, so bleibt die Reihenfolge.
    async function auftrag(liste) {
      for (var i = 0; i < liste.length; i += 400) {
        await k.anfrage(":commit", { writes: liste.slice(i, i + 400).map(neuerAuftrag) });
      }
    }
    function neuerAuftrag(x) {
      var id = Date.now() + "-" + String(100000 + nr++) + "-" + Math.random().toString(36).slice(2, 8);
      return { update: { name: k.dokumente + "/auftraege/" + id, fields: { uid: { stringValue: x[0] }, text: { stringValue: JSON.stringify(x[1]) } } }, currentDocument: { exists: false } };
    }
    function loesche(pfade) { return pfade.map(function (d) { return { delete: k.dokumente + "/" + d }; }); }
    function auftragPfade(liste) { return liste.map(function (x) { return "auftraege/" + x.id; }); }

    // gesperrt/<Nutzer-ID> hält das Spiel vor dem Start an, der Auftrag holt ein laufendes Spiel ab
    function sperre(p, an) {
      return k.anfrage(":commit", { writes: an ? [{ update: { name: k.dokumente + "/gesperrt/" + p.uid, fields: {} } }, neuerAuftrag([p.uid, { art: "sperre" }])]
        : loesche(["gesperrt/" + p.uid].concat(auftragPfade(p.sperren))) });
    }

    // Etwas ausführen, neu laden, Ergebnis melden. Währenddessen sind alle Knöpfe aus.
    async function tu(aktion, fertig) {
      inhalt.querySelectorAll("button").forEach(function (b) { b.disabled = true; });
      try {
        await aktion();
        await lade();
        if (offen) zeigeSpieler(offen); else zeigeListe();
        melde(fertig);
      } catch (e) {
        console.warn("Admin:", e.message);
        inhalt.querySelectorAll("button").forEach(function (b) { b.disabled = false; });
        melde(e.text || (e.status === 403 && !organisator ? "Das darf nur der Organisator." : "") || "Das hat nicht geklappt. Prüf die Verbindung und versuch es noch mal.", true);
      }
    }
    function aendere(p, auftraege, fertig) {
      return tu(function () { return auftrag(auftraege.map(function (a) { return [p.uid, a]; })); },
        fertig + " Im Spiel gilt es nach etwa einer halben Minute, sonst beim nächsten Start.");
    }
    async function sicher(titel, text, ja) { return await k.frage(titel, text, [ja, "Abbrechen"]) === 0; }

    // Zahl aus einem Feld, "1.000.000 $" geht auch. null = ungültig
    function liesZahl(feld, min, max) {
      var t = feld.value.replace(/[.\s$]/g, "");
      return /^\d+$/.test(t) && +t >= min && +t <= max ? +t : null;
    }

    // Spielstand, Fortschritt der anderen Spiele, Nachrichten und wartende Änderungen löschen. Die Markierung in geloescht/ meldet das
    // Konto auf allen Geräten ab und verhindert, dass ein laufendes Spiel den Stand wieder hochlädt.
    async function loescheKonto(p) {
      var weg = ["spielstaende/" + p.uid].concat(await spieleVon(p.uid), auftragPfade(p.wartet.concat(p.sperren)), p.gesperrt ? ["gesperrt/" + p.uid] : [],
        ohneAdmins ? [] : ["admins/" + p.uid, "konten/" + p.uid],
        post.filter(function (n) { return n.uid === p.uid; }).map(function (n) { return "post/" + n.id; }));
      return k.anfrage(":commit", { writes: [{ update: { name: k.dokumente + "/geloescht/" + p.uid, fields: {} } }].concat(loesche(weg)) });
    }

    // ---------------------------------------------------------- Nachrichten von Spielern

    // liste: diese Nachrichten zeigen. mitName: Name und "Antworten" dazu (in der Spielerliste)
    function zeigePost(liste, mitName) {
      return liste.map(function (n) {
        return el("div.zeile", "", {}, [
          el("span.post", n.text, {}, [el("small", (mitName ? (n.spieler ? n.spieler.name : "Unbekannter Spieler") + "  ·  " : "") + n.zeit.toLocaleString("de-DE", { dateStyle: "medium", timeStyle: "short" }))]),
          mitName && n.spieler ? knopf("Antworten", function () { offen = n.uid; zeigeSpieler(n.uid, true); }) : null,
          knopf("Löschen", function () {
            tu(function () { return k.anfrage(":commit", { writes: [{ delete: k.dokumente + "/post/" + n.id }] }); }, "Nachricht gelöscht.");
          })]);
      });
    }

    // ---------------------------------------------------------- Liste

    function kopf(titel, zurueck) {
      return el("div.oben", "", {}, [zurueck ? knopf("Zurück", function () { offen = null; zeigeListe(); }) : null, el("h2", titel),
        knopf("Aktualisieren", function () { tu(async function () {}, "Neu geladen."); }), knopf("Schließen", zu)]);
    }

    function zeigeListe() {
      var liste = el("div.liste"), feld = el("input", "", { type: "search", placeholder: "Spieler suchen", value: suche });
      feld.setAttribute("aria-label", "Spieler suchen");
      function fuelle() {
        suche = feld.value;
        liste.textContent = "";
        var s = suche.trim().toLowerCase();
        spieler.filter(function (p) { return (p.name + " " + p.google).toLowerCase().indexOf(s) >= 0; }).forEach(function (p) {
          liste.appendChild(el("button.spieler", "", { type: "button", onclick: function () { offen = p.uid; zeigeSpieler(p.uid); } }, [bild(p.stand),
            el("span", p.name + (p.uid === k.uid ? " (du)" : ""), {}, [
              p.rolle ? el("small.wartet", p.rolle) : null,
              el("small", p.kaputt ? "Spielstand nicht lesbar" : zahl(p.stand.geld) + " $  ·  " + plural(p.stand.autos.length, "Auto", "Autos") + (p.stand.statistik.since ? "  ·  Spielzeit: " + statText(p.stand.statistik.time, "zeit") : "")),
              p.stand.statistik.since ? el("small", "Heute gespielt: " + statText(heute(p.stand.statistik), "zeit")) : null,
              el("small", "Zuletzt gespielt: " + p.zeit.toLocaleString("de-DE", { dateStyle: "medium", timeStyle: "short" })),
              p.gesperrt ? el("small.gesperrt", "Gesperrt") : null,
              p.wartet.length ? el("small.wartet", plural(p.wartet.length, "Änderung wartet", "Änderungen warten")) : null])]));
        });
        if (!liste.firstChild) liste.appendChild(el("p", spieler.length ? "Kein Spieler mit diesem Namen." : "Noch hat sich niemand angemeldet."));
      }
      feld.oninput = fuelle;
      fuelle();
      var geld = el("input", "", { inputMode: "numeric", placeholder: "Betrag in $" }), text = el("input", "", { maxLength: 200, placeholder: "Nachricht" });
      geld.setAttribute("aria-label", "Geld für alle");
      text.setAttribute("aria-label", "Nachricht an alle");
      // Am Konto des Organisators können andere Admins nichts ändern
      var empfaenger = spieler.filter(function (p) { return organisator || p.rolle !== "Organisator"; });
      function anAlle(a) { return function () { return auftrag(empfaenger.map(function (p) { return [p.uid, a]; })); }; }
      var verwalten = el("p", "Admins ernennen und Spieler für die ganze Website sperren: ");
      verwalten.appendChild(el("a", "Admin-Bereich von Games", { href: "../Games/admin.html" }));
      zeige([kopf("Spieler (" + spieler.length + ")"),
        el("p", "Hier stehen alle, die ein Konto haben. Wer ohne Konto spielt, hat seinen Spielstand nur auf dem eigenen Gerät."),
        organisator ? verwalten : null,
        alteRegeln && organisator ? el("div.reihe", "", {}, [el("p.wartet", "Der Admin-Bereich kann etwas Neues. Dafür fehlen noch neue Regeln in Firebase."), knopf("Regeln erneuern", function () { zeigeEinrichten().catch(function (e) { console.warn("Admin:", e.message); melde("Die Regeln lassen sich gerade nicht laden. Prüf die Verbindung.", true); }); }, ".haupt")]) : null,
        post.length ? el("h3", "Nachrichten an dich (" + post.length + ")") : null].concat(zeigePost(post, true), [
        post.length ? el("h3", "Alle Spieler") : null,
        feld, liste, ohneSchalter ? null : el("h3", "Spielen ohne Konto"), ohneSchalter ? null : el("div.zeile", "", {}, [
          el("span", nurMitKonto ? "Gesperrt" : "Erlaubt", {}, [el("small", nurMitKonto ? "Nur wer angemeldet ist, kann spielen." : "Jeder kann spielen, auch ohne Anmeldung.")]),
          knopf(nurMitKonto ? "Wieder erlauben" : "Sperren", async function () {
            var an = !nurMitKonto;
            if (an && !await sicher("Spielen ohne Konto sperren?", "Wer nicht angemeldet ist, muss sich erst anmelden oder ein Konto erstellen. Der Fortschritt bleibt dabei erhalten.", "Sperren")) return;
            tu(function () {
              return k.anfrage(":commit", { writes: [{ update: { name: k.dokumente + "/einstellungen/spiel", fields: { nurMitKonto: { booleanValue: an } } }, updateMask: { fieldPaths: ["nurMitKonto"] } }] });
            }, an ? "Gesperrt. Wer gerade ohne Konto spielt, wird in den nächsten Minuten zur Anmeldung geschickt." : "Spielen ohne Konto ist wieder erlaubt.");
          })]), el("h3", "An alle Spieler"),
        el("div.reihe", "", {}, [geld, knopf("Geld schenken", async function () {
          var n = liesZahl(geld, 1, MAX_GELD);
          if (n === null) return melde("Gib einen Betrag ohne Komma ein.", true);
          if (await sicher("Allen Geld schenken?", plural(empfaenger.length, "Spieler bekommt ", "Spieler bekommen ") + zahl(n) + " $ dazu.", "Schenken")) tu(anAlle({ art: "geld_plus", wert: n }), "Alle bekommen " + zahl(n) + " $.");
        })]),
        el("div.reihe", "", {}, [text, knopf("Nachricht senden", async function () {
          var t = text.value.trim();
          if (!t) return melde("Schreib zuerst eine Nachricht.", true);
          if (await sicher("An alle senden?", t, "Senden")) tu(anAlle({ art: "nachricht", text: t }), "Nachricht ist unterwegs.");
        })])]));
    }

    // ---------------------------------------------------------- Ein Spieler

    function beschreibe(a) {
      if (a.art === "wert") return FELDER.find(function (f) { return f[0] === a.feld; })[1] + " auf " + zahl(a.wert);
      return {
        geld_plus: zahl(a.wert) + " $ dazu", auto_weg: autoName(a.auto) + " löschen", auto_dazu: autoName(a.auto) + " schenken",
        tuning_weg: "Tuning entfernen: " + autoName(a.auto), reparieren: "Alle Autos reparieren",
        profil_weg: "Name und Bild zurücksetzen", neustart: "Spielstand zurücksetzen", nachricht: "Nachricht: " + a.text
      }[a.art] || a.art;
    }

    function zeigeSpieler(uid, antworten) {
      var p = spieler.find(function (x) { return x.uid === uid; });
      if (!p) { offen = null; return zeigeListe(); }
      var sperrbar = p.uid !== k.uid && (organisator || !p.rolle);
      var s = p.stand, felder = {}, briefe = post.filter(function (n) { return n.uid === uid; });
      var werte = el("div.felder", "", {}, FELDER.map(function (f) {
        var e = felder[f[0]] = el("input", "", { inputMode: "numeric", autocomplete: "off", value: zahl(s[f[0]]) });
        return el("label", f[1], {}, [e]);
      }));
      function speichern() {
        var a = [];
        for (var i = 0; i < FELDER.length; i++) {
          var f = FELDER[i], e = felder[f[0]];
          if (e.value === zahl(s[f[0]])) continue;
          var n = liesZahl(e, f[2], f[3]);
          if (n === null) { e.focus(); return melde(f[1] + ": Erlaubt sind ganze Zahlen von " + zahl(f[2]) + " bis " + zahl(f[3]) + ".", true); }
          if (n !== s[f[0]]) a.push({ art: "wert", feld: f[0], wert: n });
        }
        if (!a.length) return melde("Es hat sich nichts geändert.");
        aendere(p, a, "Gespeichert.");
      }
      var autos = s.autos.map(function (id) {
        var st = s.stufen[id] || 0;
        return el("div.zeile", "", {}, [el("span", autoName(id), {}, [el("small", (st ? plural(st, "Tuning-Stufe", "Tuning-Stufen") : "Ohne Tuning") + (id === s.aktuell ? "  ·  fährt damit gerade" : ""))]),
          st ? knopf("Tuning weg", async function () {
            if (await sicher("Tuning entfernen?", autoName(id) + " von " + p.name + " ist danach wieder Serie. Das Geld dafür gibt es nicht zurück.", "Entfernen")) aendere(p, [{ art: "tuning_weg", auto: id }], "Tuning entfernt.");
          }) : null,
          knopf("Löschen", async function () {
            if (await sicher("Auto löschen?", autoName(id) + " von " + p.name + " wird mit dem ganzen Tuning gelöscht." + (s.autos.length === 1 ? " Weil es das letzte Auto ist, gibt es dafür einen Pico Città." : ""), "Löschen")) aendere(p, [{ art: "auto_weg", auto: id }], autoName(id) + " ist gelöscht.");
          }, ".rot")]);
      });
      var wahl = el("select", "", {}, auto.kaufbar.filter(function (id) { return s.autos.indexOf(id) < 0; }).map(function (id) {
        return el("option", autoName(id) + " (" + zahl(auto.autos[id].preis) + " $)", { value: id });
      }));
      wahl.setAttribute("aria-label", "Auto zum Schenken");
      var seit = String(s.statistik.since || "").split("-").reverse().join(".");
      var statistik = seit ? el("dl.werte", "", {}, auto.statistik.map(function (z) {
        var wert = z[1] === "time_today" ? heute(s.statistik) : s.statistik[z[1]];
        return el("div", "", {}, [el("dt", z[2]), el("dd", statText(wert, z[3]))]);
      })) : null;
      var text = el("input", "", { maxLength: 200, placeholder: "Nachricht" });
      text.setAttribute("aria-label", "Nachricht an " + p.name);
      zeige([kopf(p.name, true),
        el("p", (p.google ? "Konto: " + p.google + "  ·  " : "") + "Zuletzt gespielt: " + p.zeit.toLocaleString("de-DE", { dateStyle: "medium", timeStyle: "short" }) + "  ·  " + plural(s.siege, "Rennen", "Rennen") + " gewonnen"),
        p.kaputt ? el("p.fehler", "Dieser Spielstand lässt sich nicht lesen. Die Werte unten sind nur Startwerte.") : null,
        p.wartet.length ? el("h3", "Wartet auf " + p.name) : null].concat(p.wartet.map(function (x) {
          return el("div.zeile", "", {}, [el("span", beschreibe(x.a)), knopf("Zurücknehmen", function () {
            tu(async function () {
              try { await k.anfrage(":commit", { writes: [{ delete: k.dokumente + "/auftraege/" + x.id, currentDocument: { exists: true } }] }); }
              catch (e) { if (e.status === 404 || e.status === 400) e.text = "Zu spät, das Spiel hat diese Änderung schon übernommen. Tippe auf Aktualisieren."; throw e; }
            }, "Zurückgenommen.");
          })]);
        }), [
        el("h3", "Statistik"), el("p", seit ? "Gezählt seit dem " + seit : "Noch keine Werte. Sie kommen, sobald " + p.name + " wieder spielt."), statistik,
        el("h3", "Werte"), werte, knopf("Werte speichern", speichern, ".haupt"),
        el("h3", "Autos (" + s.autos.length + ")")], autos, [
        wahl.options.length ? el("div.reihe", "", {}, [wahl, knopf("Auto schenken", function () { aendere(p, [{ art: "auto_dazu", auto: wahl.value }], autoName(wahl.value) + " ist geschenkt."); })]) : null,
        el("div.reihe", "", {}, [knopf("Alle Autos reparieren", function () { aendere(p, [{ art: "reparieren" }], "Autos repariert."); })]),
        el("h3", briefe.length ? "Nachrichten von " + p.name : "Nachricht an " + p.name)], zeigePost(briefe), [
        el("div.reihe", "", {}, [text, knopf("Senden", function () {
          var t = text.value.trim();
          if (!t) return melde("Schreib zuerst eine Nachricht.", true);
          aendere(p, [{ art: "nachricht", text: t }], "Nachricht ist unterwegs.");
        })]),
        el("h3", "Zurücksetzen"), el("div.reihe", "", {}, [
          knopf("Name und Bild zurücksetzen", async function () {
            if (await sicher("Name und Bild zurücksetzen?", p.name + " hat danach keinen Benutzernamen und das Standardbild.", "Zurücksetzen")) aendere(p, [{ art: "profil_weg" }], "Profil zurückgesetzt.");
          }),
          knopf("Ganzen Spielstand zurücksetzen", async function () {
            if (await sicher("Ganzen Spielstand zurücksetzen?", p.name + " fängt mit 3.000 $ und einem Pico Città von vorn an. Das lässt sich nicht rückgängig machen, sobald das Spiel es übernommen hat.", "Zurücksetzen")) aendere(p, [{ art: "neustart" }], "Spielstand zurückgesetzt.");
          }, ".rot")]),
        !sperrbar ? null : el("h3", p.gesperrt ? "Gesperrt" : "Sperren"), !sperrbar ? null : el("p", p.gesperrt ? p.name + " kann mit diesem Konto weder Games noch die Spiele benutzen, auch nicht online." : "Wer gesperrt ist, kann mit dem Konto weder Games noch ein Spiel benutzen, auch nicht online. Alles lädt dann einfach nicht fertig, einen Hinweis auf die Sperre gibt es nicht. Der Spielstand bleibt erhalten."),
        !sperrbar ? null : el("div.reihe", "", {}, [knopf(p.gesperrt ? "Spieler entsperren" : "Spieler sperren", async function () {
          if (ohneSperren) return melde("Dafür fehlen noch neue Regeln in Firebase. Geh zurück zur Liste und tippe auf „Regeln erneuern“.", true);
          if (p.gesperrt) return tu(function () { return sperre(p, false); }, p.name + " kann wieder spielen.");
          if (await sicher(p.name + " sperren?", "Ein laufendes Spiel endet nach etwa einer halben Minute. Du kannst das jederzeit wieder aufheben.", "Sperren")) tu(function () { return sperre(p, true); }, p.name + " ist gesperrt.");
        }, p.gesperrt ? ".haupt" : ".rot")]),
        !organisator || p.uid === k.uid ? null : el("h3", "Konto löschen"), !organisator || p.uid === k.uid ? null : el("div.reihe", "", {}, [
          knopf("Konto löschen", async function () {
            if (ohneLoeschen) return melde("Dafür fehlen noch neue Regeln in Firebase. Geh zurück zur Liste und tippe auf „Regeln erneuern“.", true);
            if (await sicher("Konto von " + p.name + " löschen?", "Geld, Autos und Nachrichten sind sofort weg, auch der Fortschritt in den anderen Spielen, und das Konto wird abgemeldet. Das lässt sich nicht rückgängig machen.", "Konto löschen")) tu(function () { return loescheKonto(p); }, "Das Konto von " + p.name + " ist gelöscht.");
          }, ".rot")])]));
      if (antworten) { text.scrollIntoView({ block: "center" }); text.focus(); }
    }

    // ---------------------------------------------------------- Einrichten

    async function zeigeEinrichten() {
      var r = await fetch(k.basis + "firebase/firestore.rules" + k.version);
      if (!r.ok) throw new Error("Regeln fehlen");
      var regeln = (await r.text()).replace("ADMIN_NUTZER_ID", k.uid), text = el("pre", regeln, { tabIndex: 0 });
      var ziel = el("a", "deine Firestore-Regeln", { href: "https://console.firebase.google.com/project/" + k.projekt + "/firestore/rules", target: "_blank", rel: "noopener" });
      var schritt2 = el("li", "Öffne ");
      schritt2.appendChild(ziel);
      schritt2.appendChild(document.createTextNode(", lösche dort alles, füge den Text ein und tippe auf „Veröffentlichen“."));
      zeige([el("div.oben", "", {}, [el("h2", k.istAdmin() ? "Regeln erneuern" : "Admin einrichten"), knopf("Schließen", zu)]),
        el("p", k.istAdmin() ? "Der Admin-Bereich kann etwas Neues und braucht dafür neue Regeln in Firebase:" : "Dieses Konto ist noch kein Admin. Das geht nur mit Zugang zum Firebase-Projekt des Spiels:"),
        el("ol", "", {}, [el("li", "Tippe auf „Regeln kopieren“. Deine Nutzer-ID steht schon drin."), schritt2, el("li", "Komm hierher zurück und tippe auf „Fertig, prüfen“.")]),
        el("div.reihe", "", {}, [knopf("Regeln kopieren", function () {
          navigator.clipboard.writeText(regeln).then(function () { melde("Kopiert."); }, function () { melde("Kopieren ging nicht. Markiere den Text unten und kopiere ihn von Hand.", true); });
        }, ".haupt"), knopf("Fertig, prüfen", async function () {
          melde("Einen Moment …");
          var da = await k.pruefeAdmin();
          // Das alles steht nur in der neuesten Fassung der Regeln
          if (da) await k.anfrage("/post?pageSize=1").catch(function (e) { if (e.status === 403) da = false; });
          if (da) await k.anfrage("/einstellungen/spiel").catch(function (e) { if (e.status === 403) da = false; });
          if (da) await k.anfrage("/geloescht/" + k.uid).catch(function (e) { if (e.status === 403) da = false; });
          if (da) await k.anfrage("/gesperrt/" + k.uid).catch(function (e) { if (e.status === 403) da = false; });
          if (da) await k.anfrage("/fortschritt/" + k.uid + "/spiele?pageSize=1").catch(function (e) { if (e.status === 403) da = false; });
          if (da) await k.anfrage("/admins?pageSize=1").catch(function (e) { if (e.status === 403) da = false; });
          if (da) start(); else melde("Noch nicht freigeschaltet. Neue Regeln brauchen manchmal eine Minute, versuch es dann noch mal.", true);
        })]), text]);
    }

    async function start() {
      zeige([el("div.oben", "", {}, [el("h2", "Admin"), knopf("Schließen", zu)]), el("p", "Spieler werden geladen …")]);
      try {
        if (!k.istAdmin() && !await k.pruefeAdmin()) return await zeigeEinrichten();
        auto = await (await fetch(k.basis + "autos.json" + k.version)).json();
        await lade();
        zeigeListe();
      } catch (e) {
        console.warn("Admin:", e.message);
        zeige([el("div.oben", "", {}, [el("h2", "Admin"), knopf("Noch mal versuchen", start), knopf("Schließen", zu)])]);
        melde("Die Spieler lassen sich gerade nicht laden. Prüf die Verbindung.", true);
      }
    }
    start();
  };
})();
