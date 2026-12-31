/// <summary>Was der Befund-Cache der Projektprüfung vom Server braucht.</summary>
/// <remarks>
/// Host-Rolle Core: Rückrufe des Befund-Caches für Läufe über das ganze Projekt (#3957). Der Cache
/// steht in Adapters.Checks.ProjectFindings, die Rückrufe über die Arbeitsbereiche bildet
/// Core.ProjectFindings.Sources.</remarks>
unit Core.ProjectFindings;

interface

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Core.FindingsCache;

type
  /// <summary>Kurztext, der sich ändert, sobald sich etwas geändert haben kann.</summary>
  TProjectFindingsText = reference to function: string;
  /// <summary>Bildet den Stand des Projekts; bricht mit EAbort ab, sobald ACancelled True sagt. nil = kein Cache.
  /// </summary>
  TProjectFindingsBuild = reference to function(const ACancelled: TFunc<Boolean>): ICoreFindingsState;
  /// <summary>Cache-Datei; '' = kein Cache. AWrites: Dieser Prozess darf sie schreiben.</summary>
  TProjectFindingsFile = reference to function(out AWrites: Boolean): string;
  /// <summary>Name der Datei AFileName im Cache.</summary>
  TProjectFindingsName = reference to function(const AFileName: string): string;
  /// <summary>Zeile fürs Log.</summary>
  TProjectFindingsLog = reference to procedure(const AMessage: string);

  /// <summary>Was die Projektprüfung vom Server braucht.</summary>
  TProjectFindingsHooks = record
    /// <summary>Stand des Index und der Einstellungen, billig bei jeder Datei; '' ohne fertigen Index.</summary>
    Stamp: TProjectFindingsText;
    /// <summary>Wie Stamp, nennt aber statt des Index den Inhalt der Projekt-Units.</summary>
    Fingerprint: TProjectFindingsText;
    Build: TProjectFindingsBuild;
    CacheFile: TProjectFindingsFile;
    /// <summary>Name einer Datei im Cache; nil = ihr Pfad. Gehört sie zu mehreren Projekten, nennt er das, mit dem sie
    /// geprüft wird: Defines und Einstellungen folgen ihm.</summary>
    NameOf: TProjectFindingsName;
    /// <summary>Reichweite der Regeln (Rules.Internals.Scopes); nil = jede Regel liest fremde Rümpfe.</summary>
    ReachOf: TRuleReachOf;
    Log: TProjectFindingsLog;
  end;

implementation

end.
