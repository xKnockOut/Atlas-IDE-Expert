/// <summary>Vertrag des Dialogs „Atlas-Regellücken“ zwischen Kern und IDE-Seite: Gruppen, Stellen, Stand des Abgleichs,
/// Logik und Dienste.</summary>
/// <remarks>
/// Regellücken (#3933) sind Compilermeldungen, zu denen Atlas keinen passenden Befund hat. Den Abgleich, den Speicher
/// und den Issue-Entwurf macht der Server (atlas.server.ruleGaps), den Minimalfall ebenso (atlas.server.minimalCase);
/// das Plugin schickt nach jedem Bau die Meldungen und zeigt das Ergebnis. Hier stehen nur Typen: der Kern
/// (Atlas.IDE.Build.RuleGaps.View: JSON, Atlas.IDE.Build.RuleGaps.Compare: Ablauf nach einem Bau), die IDE-Seite
/// (Hosting) und die Shell kennen einander nur hierüber.</remarks>
unit Atlas.IDE.Build.RuleGaps.Contract;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Build.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Stand des Abgleichs zum letzten Bau: None = noch kein Bau in dieser Sitzung, Running = läuft, Done =
  /// verglichen, Unchecked = keine Meldung verglichen, obwohl welche mit Regel dabei sind (Prüfung, Regel oder
  /// Datei ausgeschaltet, Index lud noch), Failed = kein Server oder keine Antwort.</summary>
  TAtlasRuleGapState = (None, Running, Done, Unchecked, Failed);

  /// <summary>Was der Minimalfall vom Projekt ersetzt: Kommentare, Zeichenketten und Namen.</summary>
  TAtlasRuleGapCasePart = (Comments, Strings, Names);
  {$SCOPEDENUMS OFF}

  TAtlasRuleGapCaseParts = set of TAtlasRuleGapCasePart;

  /// <summary>Eine Stelle mit einer Compilermeldung ohne passenden Befund; Zeile ab 1, 0 ohne.</summary>
  TAtlasRuleGapSite = record
    FileName: string;
    Line: Integer;
    Message: string;
    /// <summary>Quellzeile der Stelle beim Abgleich; '' ohne.</summary>
    Snippet: string;
    Delphi: string;
  end;

  /// <summary>Alle Stellen eines Compilercodes.</summary>
  TAtlasRuleGapGroup = record
    Code: string;
    Count: Integer;
    /// <summary>Zeitpunkt der jüngsten Stelle in Ortszeit; 0 = unbekannt.</summary>
    Last: TDateTime;
    Delphi: string;
    /// <summary>Meldung der jüngsten Stelle.</summary>
    Example: string;
    /// <summary>Issue-Entwurf in Markdown mit Meldung, Stellen und Quellzeilen.</summary>
    Draft: string;
    /// <summary>Issue-Entwurf für einen neutralisierten Minimalfall: nichts aus dem Projekt.</summary>
    CaseDraft: string;
    Sites: TArray<TAtlasRuleGapSite>;
  end;

  /// <summary>Gespeicherte Regellücken.</summary>
  TAtlasRuleGapList = record
    /// <summary>Zahl der Stellen und der Bauten, aus denen sie stammen.</summary>
    Count: Integer;
    Builds: Integer;
    Groups: TArray<TAtlasRuleGapGroup>;
    /// <summary>Grund, aus dem der Server den Speicher nicht lesen oder schreiben konnte; '' ohne.</summary>
    Error: string;
  end;

  /// <summary>Antwort auf einen Abschnitt des Abgleichs.</summary>
  TAtlasRuleGapStep = record
    /// <summary>Lücken dieses Abschnitts.</summary>
    Found: Integer;
    /// <summary>Meldungen, deren Regeln in der Datei nicht laufen.</summary>
    Unchecked: Integer;
    /// <summary>Verglichene Codes je Datei; 0 = nichts verglichen.</summary>
    Compared: Integer;
    /// <summary>Weiter mit Datei NextFile von Files; fertig, wenn beide gleich sind.</summary>
    NextFile: Integer;
    Files: Integer;
    /// <summary>Zeitpunkt des Baus, wie der Server ihn nennt; geht unverändert in den nächsten Abschnitt.</summary>
    Date: string;
  end;

  /// <summary>Minimalfall zu einer Stelle.</summary>
  TAtlasRuleGapCase = record
    Text: string;
    /// <summary>Die Stelle steht im Fall; False = kein Fall, Text ist dann der ganze Quelltext.</summary>
    Holds: Boolean;
    /// <summary>Teile des Projekts, die ganz oder teilweise im Original stehen: Ohne sie bliebe von der Stelle nichts.
    /// </summary>
    Kept: TAtlasRuleGapCaseParts;
    Lines: Integer;
    OriginalLines: Integer;
  end;

  /// <summary>Befehl im Hintergrund an den Server; ADone läuft im Hauptthread. False = nicht gestartet.</summary>
  TAtlasRuleGapRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Antwort von "list", "remove" und "clear" lesen; False bei leerer oder unlesbarer Antwort und bei einem
  /// Fehler des Speichers (AList.Error nennt den Grund).</summary>
  TAtlasRuleGapReadList = reference to function(const AText: string; out AList: TAtlasRuleGapList): Boolean;

  /// <summary>Antwort des Minimalfalls lesen; False bei leerer oder unlesbarer Antwort.</summary>
  TAtlasRuleGapReadCase = reference to function(const AText: string; out ACase: TAtlasRuleGapCase): Boolean;

  /// <summary>Argumente zu einer Stelle von ACode (Entfernen, Minimalfall).</summary>
  TAtlasRuleGapSiteArguments = reference to function(const ACode: string; const ASite: TAtlasRuleGapSite): string;

  /// <summary>Teil der Quellzeile, um den es in der Meldung geht: Anfang ab 0 und Länge; Länge 0 ohne.</summary>
  TAtlasRuleGapMark = reference to procedure(const ASite: TAtlasRuleGapSite; out AStart, ALength: Integer);

  /// <summary>Issue-Entwurf ADraft mit dem Fall ACase unter der Überschrift ATitle und dem Hinweis ANote.</summary>
  TAtlasRuleGapDraft = reference to function(const ADraft, ACase, ATitle, ANote: string): string;

  /// <summary>Fertigen Minimalfall ACase zu AGroup zeigen.</summary>
  TAtlasRuleGapShowCase = reference to procedure(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  TAtlasRuleGapLogic = record
    /// <summary>Serverbefehle der Lücken und des Minimalfalls.</summary>
    Command: string;
    CaseCommand: string;
    ReadList: TAtlasRuleGapReadList;
    ReadCase: TAtlasRuleGapReadCase;
    /// <summary>Argumente von "list" und "clear".</summary>
    ListArguments: TFunc<string>;
    ClearArguments: TFunc<string>;
    /// <summary>Argumente von "remove"; ohne Datei in der Stelle entfällt der ganze Code.</summary>
    RemoveArguments: TAtlasRuleGapSiteArguments;
    CaseArguments: TAtlasRuleGapSiteArguments;
    Mark: TAtlasRuleGapMark;
    DraftWithCase: TAtlasRuleGapDraft;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasRuleGapServices = record
    Logic: TAtlasRuleGapLogic;
    Run: TAtlasRuleGapRun;
    /// <summary>Stand des Abgleichs zum letzten Bau.</summary>
    State: TFunc<TAtlasRuleGapState>;
    /// <summary>Zur Stelle springen; Zeile ab 1.</summary>
    Jump: TProc<string, Integer>;
    CopyText: TProc<string>;
    /// <summary>Vor dem Minimalfall: den Text der offenen Dateien an den Server schicken (nil ohne).</summary>
    Prepare: TProc;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Zuletzt genutzte Innengröße des Dialogs in logischen Pixeln; 0 × 0 = Vorgabe.</summary>
    Size: TFunc<TSize>;
    SaveSize: TProc<TSize>;
    /// <summary>Ja/Nein-Frage; nil = eigene Meldung des Dialogs (Tests setzen eine).</summary>
    Confirm: TFunc<string, Boolean>;
  end;

  /// <summary>Was der Ablauf nach einem Bau braucht; setzt die Shell.</summary>
  TAtlasRuleGapCompareServices = record
    Run: TAtlasRuleGapRun;
    /// <summary>Delphi-Version der IDE, etwa „37.0“.</summary>
    DelphiVersion: TFunc<string>;
    /// <summary>Abgleich zum letzten Bau beendet: Stand und Zahl der Lücken.</summary>
    Finished: TProc<TAtlasRuleGapState, Integer>;
  end;

  /// <summary>Ablauf nach einem Bau. Aufrufe im Hauptthread.</summary>
  IAtlasRuleGapCompare = interface
    ['{5C5B3C1E-7A0D-4E57-9D0B-6E2B1D6B8F43}']
    /// <summary>Meldungen eines beendeten Baus vergleichen lassen; ohne vergleichbare Meldung ist er sofort fertig.
    /// </summary>
    procedure BuildDone(const AMessages: TArray<TAtlasCompilerMessage>);
    /// <summary>Beendet den Ablauf: offene Antworten bleiben wirkungslos.</summary>
    procedure Close;
    /// <summary>Stand zum letzten Bau.</summary>
    function State: TAtlasRuleGapState;
  end;

  /// <summary>Meldungen eines Baus vom Hörer an den Ablauf.</summary>
  TAtlasRuleGapSink = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>);

implementation

end.
