/// <summary>Werttypen der Auswertung des Diagnosepakets (#3636) für Verträge (#3093): Hänger aus dem Protokoll des
/// Plugins, bekannte Ursachen aus known-hangs.json, Gruppen mit Urteil und das Ergebnis. Die Logik steht in
/// Atlas.Text.HangReport.Log (Lesen), .Known (bekannte Ursachen), .Analysis (Gruppieren, Urteile),
/// .MainThread (Hauptthread-Zeit je Modul), .Render (Text) und .Package (Diagnosepaket als ZIP oder
/// Einzeldatei).</summary>
unit Atlas.Text.HangReport.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Urteil über eine Gruppe von Hängern: New = Atlas beteiligt, keine bekannte Ursache; Known = bekannt,
  /// noch nicht behoben; Fixed = behoben in einer neueren Version als der des Pakets; NotAtlas = Ursache liegt
  /// außerhalb von Atlas; Unclear = Atlas genannt, aber ohne Aufrufer im Protokoll.</summary>
  THangVerdict = (New, Known, Fixed, NotAtlas, Unclear);
  /// <summary>Wo die Ursache einer bekannten Ursache liegt: Atlas, die IDE oder die Umgebung.</summary>
  THangOrigin = (Atlas, Ide, Environment);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Meldung des Einfrier-Wächters: Dauer, Aktion von Atlas, Rahmen des Stapels (Modul+Offset).
  /// </summary>
  THangEntry = record
    /// <summary>Tag aus dem Protokoll (yyyy-mm-dd); '' im Bericht der Plugin-Zeiten.</summary>
    Day: string;
    /// <summary>Uhrzeit (hh:nn:ss).</summary>
    Time: string;
    DurationMs: Integer;
    /// <summary>Aktion von Atlas, wie das Protokoll sie nennt; '' ohne.</summary>
    Activity: string;
    /// <summary>Atlas war beteiligt (Aktion oder Rahmen im Stapel).</summary>
    InvolvesAtlas: Boolean;
    /// <summary>Art des Vordergrundfensters (nie der Titel).</summary>
    Window: string;
    /// <summary>GDI- und USER-Objekte sowie Adressraum der IDE während des Hängers (#4010); '' unbekannt.</summary>
    Memory: string;
    /// <summary>Rahmen des Stapels von oben als "Modul+Offset".</summary>
    Frames: TArray<string>;
    /// <summary>Tiefster Atlas-Rahmen, wenn er unter den gezeigten fehlt; '' sonst.</summary>
    Deeper: string;
    /// <summary>Aufrufer von Deeper in Atlas, nächster zuerst.</summary>
    Callers: TArray<string>;
    /// <summary>Rahmen außerhalb von Atlas über den Atlas-Rahmen (Bericht); -1 unbekannt.</summary>
    ForeignAbove: Integer;
    /// <summary>Nummer der Sitzung in THangLog.Sessions; -1 unbekannt.</summary>
    Session: Integer;
  end;

  /// <summary>Beginn einer Sitzung des Protokolls: Version von Atlas und Stufe.</summary>
  THangSession = record
    Version: string;
    Level: string;
  end;

  /// <summary>Gelesene Hänger und Sitzungen.</summary>
  THangLog = record
    Sessions: TArray<THangSession>;
    Hangs: TArray<THangEntry>;
    /// <summary>Atlas-Version des Pakets (die der letzten Sitzung); '' unbekannt.</summary>
    function Version: string;
  end;

  /// <summary>Eine bekannte Ursache aus known-hangs.json (Format 1).</summary>
  TKnownHang = record
    Id: string;
    Origin: THangOrigin;
    /// <summary>Aktion von Atlas im Protokoll (ohne Groß-/Kleinschreibung; endet sie auf *, genügt der Anfang);
    /// '' = egal.</summary>
    Activity: string;
    /// <summary>Namen von Routinen in den Atlas-Rahmen, von oben nach unten (Teilfolge); leer = egal. Braucht
    /// Symbole (Map).</summary>
    Routines: TArray<string>;
    /// <summary>Modul eines Rahmens außerhalb von Atlas (ohne Endung und Versionsnummer, z. B. vclactnband);
    /// '' = egal.</summary>
    Module: string;
    /// <summary>Nummer des Issues; 0 ohne.</summary>
    Issue: Integer;
    /// <summary>Version von Atlas, in der die Ursache behoben ist; '' = noch nicht.</summary>
    FixedIn: string;
    TitleDe, TitleEn: string;
    ExplanationDe, ExplanationEn: string;
  end;

  /// <summary>Geladene known-hangs.json: Valid = False, wenn die Datei fehlt oder nicht gültig ist; Problem sagt
  /// kurz, warum (die Auswertung läuft dann ohne Urteile weiter).</summary>
  TKnownHangs = record
    Valid: Boolean;
    Problem: string;
    Items: TArray<TKnownHang>;
  end;

  /// <summary>Was ein Diagnosepaket (ZIP) oder eine einzelne Datei an Hängern hergibt.</summary>
  THangPackageResult = record
    Log: THangLog;
    /// <summary>Version von Atlas aus atlas-info.txt; '' ohne (dann gilt die der letzten Sitzung im Protokoll).
    /// </summary>
    Version: string;
    /// <summary>Inhalt des Stabilitätsbuchs stability.jsonl im Paket (#4016, letzte 30 Tage); '' ohne.</summary>
    Stability: string;
    /// <summary>Inhalt von main-thread.json im Paket (Hauptthread-Zeit je Modul, #3925); '' ohne.</summary>
    MainThread: string;
    /// <summary>Die Eingabe war eine ZIP-Datei.</summary>
    IsZip: Boolean;
    /// <summary>Namen der gelesenen Dateien (in der ZIP mit Ordner); bei einer einzelnen Datei 'text'.</summary>
    Sources: TArray<string>;
    /// <summary>Warum nichts auszuwerten ist (kaputte ZIP, keine bekannte Datei, kein Hänger-Text); '' sonst.
    /// </summary>
    Problem: string;
  end;

  /// <summary>Löst einen Rahmen "Modul+Offset" in einen Routinennamen auf (z. B. über die Map); '' unbekannt.
  /// </summary>
  THangSymbolizer = reference to function(const AFrame: string): string;

  /// <summary>Gleiche Ursache: alle Hänger mit demselben Schlüssel und das Urteil darüber.</summary>
  THangGroup = record
    Key: string;
    Verdict: THangVerdict;
    /// <summary>Bekannte Ursache hinter dem Urteil (Known, Fixed, NotAtlas); sonst leer.</summary>
    HasKnown: Boolean;
    Known: TKnownHang;
    Activity: string;
    /// <summary>Modul des obersten Rahmens außerhalb von Atlas, ohne Endung und Versionsnummer.</summary>
    TopModule: string;
    /// <summary>Atlas-Rahmen des längsten Hängers der Gruppe; ohne Symbole "Modul+Offset".</summary>
    Frames: TArray<string>;
    /// <summary>GDI- und USER-Objekte sowie Adressraum während des längsten Hängers (#4010), wie im Protokoll; ''
    /// unbekannt.</summary>
    Memory: string;
    Count: Integer;
    TotalMs: Int64;
    MaxMs: Integer;
    /// <summary>Uhrzeiten der ersten Hänger (höchstens sechs).</summary>
    Times: TArray<string>;
    /// <summary>Atlas genannt (Aktion oder Stapel), aber kein Atlas-Rahmen im Protokoll.</summary>
    NoAtlasCaller: Boolean;
    /// <summary>Behoben in einer neueren Version: nach dem Update weg.</summary>
    GoneAfterUpdate: Boolean;
    /// <summary>Behoben in der Version des Pakets oder früher, die Hänger kommen trotzdem.</summary>
    StillAfterFix: Boolean;
  end;

  /// <summary>Ergebnis der Auswertung: Gruppen nach Gesamtzeit absteigend.</summary>
  THangAnalysis = record
    /// <summary>Atlas-Version des Pakets; '' unbekannt.</summary>
    Version: string;
    SessionCount: Integer;
    HangCount: Integer;
    TotalMs: Int64;
    Groups: TArray<THangGroup>;
    /// <summary>known-hangs.json war nutzbar; sonst gibt es keine Urteile "bekannt", "behoben", "nicht Atlas".
    /// </summary>
    KnownUsed: Boolean;
    /// <summary>Warum known-hangs.json nicht genutzt wurde; '' wenn genutzt.</summary>
    KnownProblem: string;
    /// <summary>Rahmen blieben ohne Symbole, obwohl bekannte Ursachen Routinen verlangen.</summary>
    NeedsSymbols: Boolean;
  end;

implementation

function THangLog.Version: string;
begin
  Result := '';
  if Length(Sessions) > 0 then
  begin
    Result := Sessions[High(Sessions)].Version;
  end;
end;

end.
