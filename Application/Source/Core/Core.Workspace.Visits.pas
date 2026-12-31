/// <summary>Zugriff auf alle Arbeitsbereiche unter deren Sperre.</summary>
/// <remarks>
/// Host-Rolle Core: Rückruftypen, mit denen mehrere Teile des Servers alle Arbeitsbereiche besuchen. Ein
/// gemeinsamer Typ, weil Delphi 12 zwei gleich aufgebaute Methodenreferenztypen nicht ineinander umwandelt.</remarks>
unit Core.Workspace.Visits;

interface

uses
  Core.Workspace;

type
  /// <summary>Arbeit an einer Momentaufnahme der Arbeitsbereiche, unter deren Sperre ausgeführt.</summary>
  TCoreWorkspacesProc = reference to procedure(const AWorkspaces: TArray<TCoreWorkspace>);
  /// <summary>Ruft AVisit mit allen Arbeitsbereichen unter deren Sperre auf.</summary>
  TCoreVisitWorkspacesProc = reference to procedure(const AVisit: TCoreWorkspacesProc);

implementation

end.
