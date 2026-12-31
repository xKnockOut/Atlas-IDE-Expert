/// <summary>Vertrag des Ablaufs der Merge-Risiken (#3637): Anzeige, Zugänge und Befehle.</summary>
unit Atlas.IDE.VersionControl.MergeRisks.Contract.Flow;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>Was der Benutzer vom Ablauf sieht: Meldungen in seiner Sprache, die Leiste und das Ergebnisfenster. Nur
  /// im Hauptthread.</summary>
  IAtlasMergeRisksDisplay = interface
    ['{B1D96E43-7A0C-4E25-8F3B-52C7E08A4D19}']
    /// <summary>Meldet, dass schon ein Auftrag läuft.</summary>
    procedure TellBusy;
    /// <summary>Meldet, dass der Branch von ATarget nicht mehr ausgecheckt ist.</summary>
    procedure TellOtherBranch(const ATarget: TAtlasVcsMergeTarget);
    /// <summary>Meldet, warum es für ATarget nichts zu prüfen gibt.</summary>
    procedure TellNoTarget(const ATarget: TAtlasVcsMergeTarget);
    /// <summary>Meldet, dass die Prüfung mit dem Hauptbranch von ATarget läuft.</summary>
    procedure TellRunning(const ATarget: TAtlasVcsMergeTarget);
    /// <summary>Meldet das Ergebnis AReport der Prüfung von ATarget.</summary>
    procedure TellReport(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport);
    /// <summary>Meldet, dass ungespeicherte Dateien das Zusammenführen verhindern.</summary>
    procedure TellUnsaved;
    /// <summary>Meldet, dass das Zusammenführen von ATarget läuft.</summary>
    procedure TellMerging(const ATarget: TAtlasVcsMergeTarget);
    /// <summary>Meldet das Ergebnis AOutcome des Zusammenführens von ATarget.</summary>
    procedure TellOutcome(const ATarget: TAtlasVcsMergeTarget; AOutcome: TAtlasVcsMergeOutcome);
    /// <summary>Meldet AReport und zeigt die Leiste dazu; AOnButton nimmt die Klicks.</summary>
    procedure ShowBar(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport;
      const AOnButton: TProc<TAtlasMergeRiskButton>);
    /// <summary>Entfernt die Leiste und vergisst den Rückruf.</summary>
    procedure HideBar;
    /// <summary>Ordnet eine gezeigte Leiste neu ein und nimmt die Farben der IDE neu.</summary>
    procedure RefreshBar;
    /// <summary>Zeigt die Stellen aus AReport im Ergebnisfenster; ohne das Fenster nichts.</summary>
    procedure ShowResults(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport);
  end;

  /// <summary>Was der Ablauf der Merge-Risiken von außen bekommt.</summary>
  TAtlasMergeRisksServices = record
    /// <summary>Ziel, Prüflauf, Entscheidungen und Zusammenführen.</summary>
    Plan: IAtlasMergeRisksPlan;
    /// <summary>Arbeitskopie je Ordner, Meldungen und Arbeit im Hintergrund.</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Startet AtlasServer.exe unsichtbar mit Zeitlimit; der übergebene Abbruch wird im Hintergrund
    /// gefragt und beendet den Prozess.</summary>
    NewRunner: TFunc<TFunc<Boolean>, IAtlasVcsRunner>;
    /// <summary>Meldungen, Leiste und Ergebnisfenster.</summary>
    Display: IAtlasMergeRisksDisplay;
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

  /// <summary>Merge-Risiken prüfen und den Hauptbranch zusammenführen. Nur im Hauptthread.</summary>
  IAtlasMergeRisksFlow = interface
    ['{6D2F81A7-C35E-4B90-A4D8-0E9B7135F2C6}']
    /// <summary>Prüft den ausgecheckten Branch von AProject bzw. ABranch gegen den Hauptbranch und meldet das
    /// Ergebnis.</summary>
    procedure Check(const AProject, ABranch: string);
    /// <summary>Prüft den ausgecheckten Branch von AProject und führt den Hauptbranch zusammen, wenn alles
    /// passt.</summary>
    procedure Merge(const AProject: string);
    /// <summary>Ein Issue in AProject wurde beendet: von selbst prüfen (nur mit vcs.mergeRisks).</summary>
    procedure IssueEnded(const AProject: string);
    /// <summary>Der Editor zeigt eine andere Ansicht oder das Thema hat gewechselt: Leiste neu einordnen.</summary>
    procedure RefreshBar;
    /// <summary>Die Einstellungen haben sich geändert: Mit vcs.mergeRisks aus verschwindet die Leiste.</summary>
    procedure ApplySettings;
    /// <summary>Beendet alles: Laufende Aufträge enden ohne Ergebnis, die Leiste verschwindet, danach startet nichts
    /// mehr.</summary>
    procedure Stop;
  end;

implementation

end.
