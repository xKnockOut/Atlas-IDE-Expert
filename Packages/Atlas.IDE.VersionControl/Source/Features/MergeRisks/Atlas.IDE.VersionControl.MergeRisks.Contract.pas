/// <summary>Vertrag des Features „Merge-Risiken“: Bericht, Entscheidungen, Zustand der Leiste und Dienste des
/// Hostings.</summary>
/// <remarks>
/// Vertrag des Features „Merge-Risiken“ (#3637): Fehler, die erst beim Zusammenführen eines Branches mit dem
/// Hauptbranch entstehen. Geprüft wird mit AtlasServer --merge-risks als eigenem Prozess, damit weder das Zeitlimit
/// einer Serveranfrage gilt noch der Server der IDE wartet. Lauf und Entscheidungen stehen in
/// Atlas.IDE.VersionControl.MergeRisks.Internals.Plan (bereitgestellt von Providers.Plan); das Zusammenführen selbst in
/// Atlas.VersionControl.Repository.Merge. Leiste, Dienste von Base und Auskünfte der IDE setzt die Shell beim Start
/// ein, damit der Ablauf (Hosting.Flow) ohne IDE prüfbar bleibt.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Contract;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.VersionControl;

{$SCOPEDENUMS ON}

type
  /// <summary>Wie weit die Prüfung kam.</summary>
  TAtlasMergeRiskState = (
    /// <summary>Textkonflikte und Namen geprüft.</summary>
    Checked,
    /// <summary>Nur Textkonflikte: Der Index kennt die RTL nicht, Befunde wären falsch.</summary>
    NamesUnchecked,
    /// <summary>Nur ein Teil der betroffenen Units geprüft: Es sind mehr, als der Server je Lauf prüft.</summary>
    Partial,
    /// <summary>Git kann die Probe nicht (vor 2.38).</summary>
    OldGit,
    /// <summary>AtlasServer.exe fehlt.</summary>
    ServerMissing,
    /// <summary>Zeitlimit des Prozesses erreicht.</summary>
    TimedOut,
    /// <summary>Kein brauchbarer Bericht; Reason nennt den Grund, falls der Server einen gab.</summary>
    Failed);

  /// <summary>Was die Prüfung ausgelöst hat.</summary>
  TAtlasMergeRiskTrigger = (
    /// <summary>Befehl „Merge-Risiken prüfen“.</summary>
    Check,
    /// <summary>Befehl „Hauptbranch zusammenführen“.</summary>
    Merge,
    /// <summary>Ein Issue wurde beendet.</summary>
    IssueEnded);

  /// <summary>Was nach der Prüfung folgt.</summary>
  TAtlasMergeRiskNext = (
    /// <summary>Nichts: von selbst gestartet und nicht prüfbar.</summary>
    Nothing,
    /// <summary>Eine Zeile in der Meldungsansicht.</summary>
    Report,
    /// <summary>Leiste über dem Editor.</summary>
    Bar,
    /// <summary>Zusammenführen.</summary>
    Merge);

  /// <summary>Knöpfe der Leiste, von links nach rechts.</summary>
  TAtlasMergeRiskButton = (Show, Merge, Close);

  /// <summary>Stelle, die nach dem Zusammenführen nicht mehr passt.</summary>
  TAtlasMergeRiskFinding = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Zeile nach dem Zusammenführen, ab 1.</summary>
    Line: Integer;
    /// <summary>Meldung der Prüfregel in der Sprache der Oberfläche.</summary>
    Message: string;
    /// <summary>Kurzer Hash und Titel des Commits, der die Stelle bricht; '' unbekannt.</summary>
    Commit: string;
    /// <summary>Titel von Commit.</summary>
    CommitTitle: string;
  end;

  /// <summary>Ergebnis einer Prüfung.</summary>
  TAtlasMergeRiskReport = record
    /// <summary>Wie weit die Prüfung kam.</summary>
    State: TAtlasMergeRiskState;
    /// <summary>Grund bei Failed in Worten; '' unbekannt.</summary>
    Reason: string;
    /// <summary>Dateien mit Textkonflikten, volle Pfade.</summary>
    Conflicts: TArray<string>;
    /// <summary>Stellen, die danach nicht mehr passen.</summary>
    Findings: TArray<TAtlasMergeRiskFinding>;
    /// <summary>Anzahl geprüfter Units.</summary>
    CheckedUnits: Integer;
    /// <summary>Gescheiterte Prüfung mit dem Grund AReason.</summary>
    class function Failure(AState: TAtlasMergeRiskState; const AReason: string): TAtlasMergeRiskReport; static;
    /// <summary>Textkonflikte oder Stellen gefunden?</summary>
    function HasRisks: Boolean;
  end;

  /// <summary>Was geprüft wird und womit.</summary>
  TAtlasMergeRiskRequest = record
    /// <summary>AtlasServer.exe; '' = nicht gefunden.</summary>
    Server: string;
    /// <summary>Projektdatei für Index und Einstellungen.</summary>
    Project: string;
    /// <summary>Projektgruppe des Projekts; geht vor, wenn sie in derselben Arbeitskopie liegt. '' ohne.</summary>
    Group: string;
    /// <summary>Sprache der Meldungen („de“, „en“).</summary>
    Language: string;
    /// <summary>Branch, Hauptbranch und Wurzel.</summary>
    Target: TAtlasVcsMergeTarget;
  end;

  /// <summary>Zustand der Leiste.</summary>
  TAtlasMergeRiskBarView = record
    /// <summary>Voller Text.</summary>
    Text: string;
    /// <summary>Kurze Fassung, wenn Text nicht neben die Knöpfe passt.</summary>
    ShortText: string;
    /// <summary>„Anzeigen“: Es gibt Stellen oder Textkonflikte.</summary>
    CanShow: Boolean;
    /// <summary>„Trotzdem zusammenführen“: Branch ausgecheckt und ohne Textkonflikte.</summary>
    CanMerge: Boolean;
  end;

  /// <summary>Ziel, Prüflauf, Entscheidungen und Zusammenführen; ohne VCL und Open Tools API.</summary>
  IAtlasMergeRisksPlan = interface
    ['{5F0C2B7E-9D41-4A63-8E57-1B6D3C9A2F84}']
    /// <summary>Ziel für ABranch ('' = ausgecheckter Branch); AMainBranch ist der eingestellte Hauptbranch ('' =
    /// geraten), AFetch holt ihn vorher vom Server (startet Prozesse: nur im Hintergrund).</summary>
    function TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string; AFetch: Boolean):
      TAtlasVcsMergeTarget;
    /// <summary>Startet den Server und liest seinen Bericht (startet einen Prozess: nur im Hintergrund).</summary>
    function Check(const ARunner: IAtlasVcsRunner; const ARequest: TAtlasMergeRiskRequest): TAtlasMergeRiskReport;
    /// <summary>Was nach der Prüfung folgt.</summary>
    function Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
      const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
    /// <summary>Führt den Hauptbranch zusammen (startet Prozesse: nur im Hintergrund).</summary>
    function Merge(const AVcs: IAtlasVersionControl; const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
  end;

  /// <summary>Leiste über dem Code-Editor; nur im Hauptthread.</summary>
  IAtlasMergeRisksBar = interface
    ['{0C7E4D15-6B2A-4F98-A3D1-7E95C8B0142F}']
    /// <summary>Zeigt AView bzw. frischt die Leiste auf; AOnButton nimmt die Klicks.</summary>
    procedure Show(const AView: TAtlasMergeRiskBarView; const AOnButton: TProc<TAtlasMergeRiskButton>);
    /// <summary>Entfernt die Leiste und vergisst den Rückruf.</summary>
    procedure Hide;
    /// <summary>Ordnet eine gezeigte Leiste neu ein, auch in neue Editorfenster, und nimmt die Farben der IDE neu;
    /// nach einem anderen Reiter oder Thema. Ohne gezeigte Leiste nichts.</summary>
    procedure Refresh;
  end;

  /// <summary>Was das Hosting der Merge-Risiken von außen bekommt; leer (Default), solange das Feature nicht
  /// läuft.</summary>
  TAtlasMergeRisksServices = record
    /// <summary>Ziel, Prüflauf, Entscheidungen und Zusammenführen.</summary>
    Plan: IAtlasMergeRisksPlan;
    /// <summary>Arbeitskopie je Ordner, Meldungen und Arbeit im Hintergrund.</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Startet AtlasServer.exe unsichtbar mit Zeitlimit; der übergebene Abbruch wird im Hintergrund
    /// gefragt und beendet den Prozess.</summary>
    NewRunner: TFunc<TFunc<Boolean>, IAtlasVcsRunner>;
    /// <summary>Ergebnisfenster von Base; nil ohne.</summary>
    Results: IAtlasResultsItems;
    /// <summary>Leiste über dem Code-Editor.</summary>
    Bar: IAtlasMergeRisksBar;
    /// <summary>Einstellung vcs.mergeRisks.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Pfad der AtlasServer.exe nach den Einstellungen; '' = nicht gefunden.</summary>
    ServerFile: TFunc<string>;
    /// <summary>Offene Projektgruppe zu einer Projektdatei; '' ohne.</summary>
    GroupOf: TFunc<string, string>;
    /// <summary>Ungespeicherte Dateien im Editor, volle Pfade.</summary>
    UnsavedFiles: TFunc<TArray<string>>;
    /// <summary>Das größere aus dem übergebenen Mindestwert und dem eingestellten Zeitlimit (#765).</summary>
    AtLeast: TFunc<Cardinal, Cardinal>;
    /// <summary>Nach dem Zusammenführen: Zusammenfassung des Projekts neu lesen.</summary>
    Merged: TProc<string>;
  end;

implementation

{ TAtlasMergeRiskReport }

class function TAtlasMergeRiskReport.Failure(AState: TAtlasMergeRiskState;
  const AReason: string): TAtlasMergeRiskReport;
begin
  Result := Default(TAtlasMergeRiskReport);
  Result.State := AState;
  Result.Reason := AReason;
end;

function TAtlasMergeRiskReport.HasRisks: Boolean;
begin
  Result := (Conflicts <> nil) or (Findings <> nil);
end;

end.
