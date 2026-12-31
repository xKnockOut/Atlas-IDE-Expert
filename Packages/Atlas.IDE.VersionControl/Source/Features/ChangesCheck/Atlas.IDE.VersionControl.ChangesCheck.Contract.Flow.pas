/// <summary>Contract zum Ablauf der Prüfung der Änderungen (#2585): Darstellung, Dienste und Ablauf.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Meldung des Ablaufs ohne weitere Angaben.</summary>
  TAtlasChangesCheckNews = (
    /// <summary>Das Projekt liegt in keiner Arbeitskopie.</summary>
    NoWorkingCopy,
    /// <summary>Der Server läuft nicht.</summary>
    NoServer,
    /// <summary>Der Index lädt noch.</summary>
    IndexLoading,
    /// <summary>Es gibt keine Änderungen.</summary>
    NoChanges,
    /// <summary>Keine der geänderten Dateien prüft Atlas.</summary>
    NothingChecked,
    /// <summary>Während der Prüfung haben sich Dateien geändert.</summary>
    ChangedMeanwhile,
    /// <summary>Der Benutzer hat abgebrochen.</summary>
    Cancelled);
{$SCOPEDENUMS OFF}

  /// <summary>Zeile „Änderungen“ im Statusfeld; mit der letzten Referenz verschwindet sie.</summary>
  IAtlasChangesCheckStatusLine = interface
    ['{3C81F5A6-D27E-4B09-9A63-7E40B5D8C1F2}']
    /// <summary>Zeigt AStatus; Idle nimmt die Zeile weg.</summary>
    procedure Show(const AStatus: TAtlasChangesCheckStatus);
  end;

  /// <summary>Darstellung des Ablaufs in der Sprache der Oberfläche.</summary>
  IAtlasChangesCheckDisplay = interface
    ['{F16B0D94-5A3C-4E78-B2D5-8C97E3A0641B}']
    /// <summary>Noch leere Statuszeile; AAction gilt für den Klick auf sie.</summary>
    function NewLine(const AAction: TProc): IAtlasChangesCheckStatusLine;
    /// <summary>Text der Meldung ANews.</summary>
    function NewsText(ANews: TAtlasChangesCheckNews): string;
    /// <summary>Meldung zum Fehler in AAnswer.</summary>
    function Failure(const AAnswer: TAtlasChangesCheckAnswer): string;
    /// <summary>Liste für das Ergebnisfenster.</summary>
    function Results(const AResult: TAtlasChangesCheckResult): TAtlasResultsItemList;
    /// <summary>Text des Hinweises zu Befunden in AResult.</summary>
    function Notice(const AResult: TAtlasChangesCheckResult): string;
  end;

  /// <summary>Schickt AArguments mit atlas.server.checkChanges an den Server; ADone bekommt später die Antwort im
  /// Hauptthread, '' ohne eine. False ohne laufenden Server, dann kommt ADone nicht.</summary>
  TAtlasChangesCheckAsk = reference to function(const AArguments: string; const ADone: TProc<string>): Boolean;

  /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasChangesCheckWork = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was die Prüfung der Änderungen von außen bekommt (aus der Shell).</summary>
  TAtlasChangesCheckServices = record
    /// <summary>JSON, Zählung und die Frage, ob ein Ergebnis noch gilt.</summary>
    Plan: IAtlasChangesCheckPlan;
    /// <summary>Texte und Statuszeile.</summary>
    Display: IAtlasChangesCheckDisplay;
    /// <summary>vcs.checkChanges.beforeCommit.</summary>
    BeforeCommit: TFunc<Boolean>;
    /// <summary>vcs.checkChanges.changedLinesOnly.</summary>
    ChangedLinesOnly: TFunc<Boolean>;
    /// <summary>Projektdatei des aktiven Projekts in einer Arbeitskopie; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>True einmal je Commit-Dialog, sobald er vorn liegt.</summary>
    CommitDialogOpened: TFunc<Boolean>;
    /// <summary>Gleicht offene Puffer mit dem Server ab und liefert die Texte ungespeicherter Dateien, die er nicht
    /// kennt.</summary>
    UnsentTexts: TFunc<TArray<TAtlasChangesCheckText>>;
    /// <summary>Kennzeichen aller ungespeicherten Puffer; ändert sich mit jedem anderen Text.</summary>
    Edits: TFunc<string>;
    /// <summary>Marke der Arbeitskopie eines Projekts (IAtlasVersionControl.ChangeMarker). Läuft im Hintergrund.
    /// </summary>
    Marker: TFunc<string, string>;
    /// <summary>Anfrage an den Server.</summary>
    Ask: TAtlasChangesCheckAsk;
    /// <summary>Arbeit im Hintergrund.</summary>
    Work: TAtlasChangesCheckWork;
    /// <summary>Ergebnisfenster; nil ohne. Wird jedes Mal neu gefragt.</summary>
    Results: TFunc<IAtlasResultsItems>;
    /// <summary>Hinweis mit Text und dem Weg zum Ergebnis; True, wenn Fehler darunter sind.</summary>
    Notify: TProc<string, Boolean>;
    /// <summary>Nimmt den Hinweis weg.</summary>
    Dismiss: TProc;
    /// <summary>Zeile in die Meldungsansicht.</summary>
    Report: TProc<string>;
    /// <summary>Schaltet den Takt ein oder aus, in dem Tick kommt.</summary>
    Beat: TProc<Boolean>;
    /// <summary>Uhr des Rechners in ms.</summary>
    Ticks: TFunc<UInt64>;
    /// <summary>Jetzige Zeit in UTC, vergleichbar mit Schreibzeiten von Dateien.</summary>
    UtcNow: TFunc<TDateTime>;
  end;

  /// <summary>Ablauf der Prüfung: Befehl, Einstellungen und Ereignisse der IDE. Nur im Hauptthread.</summary>
  IAtlasChangesCheckFlow = interface
    ['{E4A1C7D2-90B3-4F58-B6E1-2D7C58A9F036}']
    /// <summary>Hält den Ablauf an: Statuszeile und Hinweis verschwinden, Antworten unterwegs verfallen. Danach bleibt
    /// jeder Aufruf ohne Wirkung.</summary>
    procedure Close;
    /// <summary>Befehl „Änderungen prüfen“ für die Arbeitskopie des Projekts AProject.</summary>
    procedure Check(const AProject: string);
    /// <summary>Zeigt das gültige Ergebnis noch einmal; ohne eines nichts.</summary>
    procedure ShowResults;
    /// <summary>Übernimmt vcs.checkChanges.beforeCommit: schaltet den Takt nach Einstellung und Stand. Einmal nach dem
    /// Erzeugen rufen.</summary>
    procedure ApplySettings;
    /// <summary>Die IDE hat AFileName gespeichert.</summary>
    procedure FileSaved(const AFileName: string);
    /// <summary>Ein Takt: Commit-Dialog, Warten und Zurücksetzen (Zeitgeber, Tests).</summary>
    procedure Tick;
  end;

implementation

end.
