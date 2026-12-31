/// <summary>Vertrag des Features „Merge-Risiken“: Bericht, Anfrage und Entscheidungen.</summary>
/// <remarks>
/// Vertrag des Features „Merge-Risiken“ (#3637): Fehler, die erst beim Zusammenführen eines Branches mit dem
/// Hauptbranch entstehen. Geprüft wird mit AtlasServer --merge-risks als eigenem Prozess, damit weder das Zeitlimit
/// einer Serveranfrage gilt noch der Server der IDE wartet. Lauf und Entscheidungen stehen in
/// Atlas.IDE.VersionControl.MergeRisks.Internals.Plan (bereitgestellt von Providers.Plan); das Zusammenführen selbst in
/// Atlas.VersionControl.Repository.Merge. Den Ablauf vom Auslöser bis zum Ergebnis beschreibt Contract.Flow.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Contract;

interface

uses
  Atlas.VersionControl.Repository.Contract;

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
    /// <summary>Kurzer Hash des Commits, der die Stelle bricht; '' unbekannt.</summary>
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
