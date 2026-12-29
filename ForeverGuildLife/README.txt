Forever Guild Life 0.9.8 - Testversion
Installation: Ordner ForeverGuildLife nach World of Warcraft/_forever_/Interface/AddOns kopieren.
Im Spiel /reload, danach /fgl oder den FGL-Tab am Gildenfenster nutzen.
Mitglieder: Standardmaessig nur Online-Mitglieder, Suche, Online-Filter, klickbare Spalten. Linksklick flüstert; Rechtsklick lädt ein.
Dungeons: empfohlene Classic-Levelbereiche (keine Zugangsgarantie), auswählbar und anpassbar.
Termine: liest die vorhandenen WoW-Gildentermine; Bearbeitung im Spielkalender.
Berufe: Eigene Berufsfenster öffnen, um Rezepte zu erfassen; automatischer Gildenabgleich mit FGL-Nutzern.
Aktivitaeten: Kurzzeitig fehlende Gildendaten beenden keine laufende Aktivitaet; Diagnose /fgl activity. Gebiet manuell editierbar, aktuelles Gebiet als Vorgabe. 180 Sekunden Offline-Toleranz ab letzter Statusmeldung; eigene Aktivitaet bei kurzer Unterbrechung wiederherstellen, sofern SavedVariables gespeichert wurden und die Laufzeit nicht abgelaufen ist.
Rezepte: Linksklick oeffnet Rezeptdetails und Werkstattauftrag; Rechtsklick zeigt Handwerker.
Datenabgleich ausschließlich über den WoW-Gilden-Addon-Kanal; keine externe Verbindung.
Die Levelbereiche sind vorläufig; neue Forever-spezifische Dungeons und Live-API-Kompatibilität müssen getestet werden.


0.1.1: Berufe anklicken fuer Handwerker und Skill. Teilen ist freiwillig; Abgleichen sendet eine Anfrage ueber den Gilden-Addon-Kanal. Andere Spieler brauchen 0.1.1 und aktiviertes Teilen. Fremde Daten werden nur fuer die Sitzung gehalten. /fgl calendar zeigt API, count, parsed und updates. /fgl sync zeigt den Sync-Status. Noch kein Rezeptabgleich.


0.2.0: Termine anklicken fuer Details/Teilnehmer. Neuer Termin fuer Gildenevent. Bearbeiten nur bei Kalenderberechtigung. Zusage, Vielleicht, Absage/Abmelden abhaengig vom Ereignistyp. Ingame-Kalender beim Bearbeiten schliessen. Dungeon auswaehlen und Termin erstellen. Keine persoenlichen Termine. Serverzeit. Bei fehlender Speicherbestaetigung vor erneutem Versuch den WoW-Kalender pruefen.


0.2.1: /fgl write zeigt den Ablauf des letzten Speicherversuchs. Bei blockierten Aktionen wird weiteres Schreiben bis zum Reload deaktiviert. WoW-Kalender als manueller Ausweichweg.


0.2.2: WoW: Aendern/Loeschen oeffnet den normalen Kalender; Termin dort auswaehlen. /fgl event zeigt die Rechte fuer den aktuell ausgewaehlten Termin. Keine direkte Loeschung durch FGL.


0.2.3: Erstellen/Aendern/Loeschen nur ueber den normalen WoW-Kalender. Dungeonplanung bleibt Vorlage, keine automatische Uebertragung. Anmeldungen sind separat experimentell; /fgl write zeigt den letzten Versuch.


0.3.0: Termine mit Zusagen-Spalte; unbekannte Anzahl als '-'. Zusagen laden liest maximal 20 Ereignisse nacheinander. Berufe: eigene Berufsdaten und Rezepte bleiben fuer andere eigene Chars derselben Gilde lokal gespeichert. Eigenes Berufsfenster oeffnen, dann /fgl scan oder Beruf scannen. Rezepte unten umschalten; Suche nach Rezept, Ergebnisname (sofern verfügbar) oder Beruf. Maximal 250 Treffer gleichzeitig, Suche erfasst alle. Keine Rezeptuebertragung an andere Spieler in dieser Version.


0.3.1: Classic Berufs- und Handwerksfenster, Verzauberkunst und genauere Diagnose mit /fgl scan.

0.3.2: Lokale Rezepte auch bei unvollstaendiger Gildenliste erfassen; Gildenname zentral unter dem Titel.

0.3.3: Rezeptansicht uebernimmt den ausgewaehlten Beruf; Alle Rezepte hebt den Filter auf.

0.4.0: Meine Rollen - Hauptrolle und optionale Zweitrolle pro Gildencharakter. Anzeige in Mitgliederliste, Dungeon-Mitgliedern und Terminteilnehmern. Rollen teilen freiwillig; fremde Rollen nur waehrend der Sitzung, keine terminspezifische Rolle.

0.4.1: Automatischer Rezeptscan mit begrenzten Wiederholungen bei geoeffnetem Berufsfenster, zusaetzliche API-Ereignisse und Fenstererkennung.

0.5.0: Online/Gesamt, zwei kommende Termine mit klickbarem Teilnahmestatus, deckende Hilfe. Dungeon/Heroisch standardmaessig 5 Plaetze; [5] oder [Plätze: 5] im Titel/Beschreibung setzt Kapazitaet explizit (1-40). Andere Termine ohne Kapazitaet zeigen nur Zusagen.

0.6.0: Automatischer Gildenabgleich von Rollen, Berufen und eingelesenen Rezepten ueber den Gilden-Addon-Kanal. Fremde Daten bleiben in der Sitzung; eigene Daten bleiben gespeichert. Kein Demo-Modus in der Bedienung. Aktualisieren fragt alle Daten an. FGL-Tab am Gildenfenster.

0.6.1: Groesserer Gildentab, sichtbare Footer-Buttons linksbuendig, Beschreibung im Termindetail gekennzeichnet. Keine Hintergrundanfrage bei offenem nativen Kalender.

0.7.0: Dungeon-Titel werden automatisch erkannt; manuell zuordnen im Termindetail (lokal). [FGL:dm_w:58] in der WoW-Beschreibung setzt Dungeon und Mindestlevel gildenweit. Dungeonstandard 5 Plaetze, [10] ueberschreibt. FGL-Zusage/Vielleicht erst ab Mindestlevel, Abmeldung bleibt moeglich. Rollenuebersicht bei 5er-Gruppen: Haupt- und Zweitrollen optimal auf 1 Tank / 1 Heiler / 3 DD verteilen, keine Doppelzaehlung. Native Kalenderanmeldung bleibt unveraendert.

0.7.1: Teilnehmer der letzten erfolgreichen Kalenderabfrage sofort anzeigen, Live-Daten nachladen; keine Zusage bei ausschliesslich gecachten Teilnehmerdaten. /fgl event zeigt Cache/Zeilen/Live-Anzahl.

0.7.2: Kalenderaenderungen invalidieren die Teilnehmerdaten; nach Schliessen des nativen Kalenders und beim Aktualisieren neu laden. Leere Listen nach bestaetigter Abfrage uebernehmen.

0.7.3: Native Kalenderfenster nur bei tatsaechlicher Sichtbarkeit blockieren; lesbare Teilnehmer anzeigen, auch wenn API-Anzahl abweicht. Zusatzdiagnose /fgl calendar und /fgl event.

0.7.4: Rechtsklick auf ein Rezept oeffnet Details mit nativen WoW-Item-/Spell-Tooltips und lokal eingelesenen Materialien. Eigene Berufsfenster nach dem Update erneut oeffnen. Materialien noch nicht gildenweit synchronisiert, Auftragsbutton deaktiviert.

0.8.0: Gildenwerkstatt. Rezept per Rechtsklick beauftragen, Anzahl Herstellungen (Materialbedarf wird multipliziert), Bemerkung. Auftraege uebernehmen, freigeben, erledigen, Auftraggeber kann stornieren. Gildenweite dezentrale Synchronisierung und lokale Speicherung; fremde Materialdaten bei Bedarf. Bei gleichzeitiger Uebernahme entscheidet die synchronisierte Version deterministisch; kein zentraler Sperrserver. Erledigte/stornierte Auftraege bleiben 30 Tage. Herstellung/Bankablage manuell.

0.8.1: Eigenes mehrzeiliges, scrollbares Beschreibungsfeld bei Terminen. Statusmeldungen sind separat, Beschreibung wird auch bei unvollstaendiger Teilnehmerliste angezeigt.

0.8.2: Kalenderantworten sicher fuer den eigenen Teilnehmer aendern, auch bei Bearbeitungsrechten. Beim Schliessen des Hauptfensters wird das Termindetail geschlossen.

0.9.0: Aktivitäten-Dashboard mit Online-/Mitgliederzahl, offenen Werkstattaufträgen, spontanen Aktivitäten und zwei nächsten Terminen. Eine aktive Meldung pro Charakter, nur im Gilden-Addon-Kanal; Dauer 30/60/120 Minuten, Aktualisierung etwa alle 30 Sekunden, nach ca. 95 Sekunden ohne Heartbeat nicht mehr sichtbar. Mitspielen öffnet Flüstern, keine automatische Einladung. Aktivitäten sind nicht dauerhaft gespeichert. Optionaler Levelbereich ist ein Hinweis. Aktualisieren in der Fußleiste.
