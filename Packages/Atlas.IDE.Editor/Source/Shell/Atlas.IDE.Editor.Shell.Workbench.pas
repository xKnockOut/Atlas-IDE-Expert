/// <summary>Dienste von Base, die Befehle und Features des Editor-Moduls nutzen, an einer Stelle der Shell.</summary>
/// <remarks>
/// Zu #2929. Die Verbindungen selbst stehen in Atlas.IDE.Editor.Adapters.Workbench, Adapters.CodeEdits und
/// Adapters.EditorElements. Atlas.IDE.Editor.Shell.Composition.Start verbindet beim Start (Connect) und trennt beim
/// Abbau (Disconnect). Jede Eigenschaft liefert immer eine Verbindung, vor dem Start und nach dem Abbau eine ohne
/// Quelle; Features behalten ihre Verbindung und erreichen nach dem Abbau nichts mehr. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Shell.Workbench;

interface

uses
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Undo;

type
  /// <summary>Liefert den Dienst von Base zu AIID; nil, wenn es keinen gibt.</summary>
  TAtlasServiceFinder = reference to function(const AIID: TGUID): IInterface;

  /// <summary>Dienste von Base für die Shell des Editor-Moduls.</summary>
  TAtlasEditorWorkbench = class
  private class var
    FUndo: IAtlasUndoCommands;
    FResults: IAtlasResultsCommands;
    FProblemsWindow: IAtlasProblemsCommands;
    FProblems: IAtlasProblemStore;
    FNavigation: IAtlasNavigationCommands;
    FWindows: IAtlasNavigationWindows;
    FDebugValues: IAtlasDebugValueLookup;
    FLineChanges: IAtlasLineChangesLookup;
    FMenuState: IAtlasEditorMenuState;
    FCodeEdits: IAtlasCodeEdits;
    FElements: IAtlasEditorElements;
    FLinks: TArray<IInterface>;
  public
    /// <summary>Alle Verbindungen neu anlegen, je mit der Quelle, die AFind liefert; bisherige sind danach getrennt.
    /// </summary>
    class procedure Connect(const AFind: TAtlasServiceFinder); static;
    /// <summary>Alle Verbindungen trennen; sie bleiben da und verhalten sich wie ohne Quelle.</summary>
    class procedure Disconnect; static;
    /// <summary>Sind die Änderungsmarken eingeschaltet? Ohne Quelle False.</summary>
    class function LineChangesEnabled: Boolean; static;
    /// <summary>Cursor auf die nächste (AForward) bzw. vorige Änderung; ohne Quelle nichts.</summary>
    class procedure GoToChange(AForward: Boolean); static;
    /// <summary>Rückgängig und Wiederholen.</summary>
    class property Undo: IAtlasUndoCommands read FUndo;
    /// <summary>Suchen im Ergebnisfenster.</summary>
    class property Results: IAtlasResultsCommands read FResults;
    /// <summary>Fenster „Atlas-Prüfung“.</summary>
    class property ProblemsWindow: IAtlasProblemsCommands read FProblemsWindow;
    /// <summary>Befunde der Dateien.</summary>
    class property Problems: IAtlasProblemStore read FProblems;
    /// <summary>Sprünge im Verlauf und zwischen Austrittspunkten.</summary>
    class property Navigation: IAtlasNavigationCommands read FNavigation;
    /// <summary>Fenster zum Navigieren.</summary>
    class property Windows: IAtlasNavigationWindows read FWindows;
    /// <summary>Debugwerte für den Hover.</summary>
    class property DebugValues: IAtlasDebugValueLookup read FDebugValues;
    /// <summary>Änderungsmarken der Versionsverwaltung.</summary>
    class property LineChanges: IAtlasLineChangesLookup read FLineChanges;
    /// <summary>Lage des Kontextmenüs, Tipps und Erzeugen-Menü.</summary>
    class property MenuState: IAtlasEditorMenuState read FMenuState;
    /// <summary>Änderungen am Code.</summary>
    class property CodeEdits: IAtlasCodeEdits read FCodeEdits;
    /// <summary>Gezeichnete Elemente.</summary>
    class property Elements: IAtlasEditorElements read FElements;
  end;

implementation

uses
  Atlas.IDE.Editor.Adapters.Link,
  Atlas.IDE.Editor.Adapters.Workbench,
  Atlas.IDE.Editor.Adapters.CodeEdits,
  Atlas.IDE.Editor.Adapters.EditorElements;

/// <summary>Kein Dienst: Verbindungen ohne Quelle, bevor das Modul startet.</summary>
function NoService(const AIID: TGUID): IInterface;
begin
  Result := nil;
end;

{ TAtlasEditorWorkbench }

class procedure TAtlasEditorWorkbench.Connect(const AFind: TAtlasServiceFinder);
begin
  Disconnect;
  FUndo := TAtlasUndoLink.Create(AFind(IAtlasUndoCommands) as IAtlasUndoCommands);
  FResults := TAtlasResultsLink.Create(AFind(IAtlasResultsCommands) as IAtlasResultsCommands);
  FProblemsWindow := TAtlasProblemsWindowLink.Create(AFind(IAtlasProblemsCommands) as IAtlasProblemsCommands);
  FProblems := TAtlasProblemStoreLink.Create(AFind(IAtlasProblemStore) as IAtlasProblemStore);
  FNavigation := TAtlasNavigationLink.Create(AFind(IAtlasNavigationCommands) as IAtlasNavigationCommands);
  FWindows := TAtlasNavigationWindowsLink.Create(AFind(IAtlasNavigationWindows) as IAtlasNavigationWindows);
  FDebugValues := TAtlasDebugValuesLink.Create(AFind(IAtlasDebugValueLookup) as IAtlasDebugValueLookup);
  FLineChanges := TAtlasLineChangesLink.Create(AFind(IAtlasLineChangesLookup) as IAtlasLineChangesLookup);
  FMenuState := TAtlasMenuStateLink.Create(AFind(IAtlasEditorMenuState) as IAtlasEditorMenuState);
  FCodeEdits := TAtlasCodeEditsLink.Create(AFind(IAtlasCodeEdits) as IAtlasCodeEdits);
  FElements := TAtlasEditorElementsLink.Create(AFind(IAtlasEditorElements) as IAtlasEditorElements);
  FLinks := TArray<IInterface>.Create(FUndo, FResults, FProblemsWindow, FProblems, FNavigation, FWindows,
    FDebugValues, FLineChanges, FMenuState, FCodeEdits, FElements);
end;

class procedure TAtlasEditorWorkbench.Disconnect;
var
  mLink: IInterface;
begin
  for mLink in FLinks do
  begin
    (mLink as TAtlasWorkbenchLink).Detach;
  end;
end;

class function TAtlasEditorWorkbench.LineChangesEnabled: Boolean;
var
  mChanges: IAtlasLineChanges;
begin
  mChanges := FLineChanges.Current;
  Result := (mChanges <> nil) and mChanges.Enabled;
end;

class procedure TAtlasEditorWorkbench.GoToChange(AForward: Boolean);
var
  mChanges: IAtlasLineChanges;
begin
  mChanges := FLineChanges.Current;
  if mChanges <> nil then
  begin
    mChanges.GoToChange(AForward);
  end;
end;

initialization
  TAtlasEditorWorkbench.Connect(NoService);

end.
