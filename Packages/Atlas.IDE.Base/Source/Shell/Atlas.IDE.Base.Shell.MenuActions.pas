/// <summary>Was die Einträge des Hauptmenüs „Atlas“ ausführen: Ergebnisfenster (#400), Atlas-Änderungen (#721) und
/// Prozesse (#62).</summary>
/// <remarks>
/// Was die Einträge des Hauptmenüs „Atlas“ ausführen, Teil von
/// Atlas.IDE.Base.Shell.MainMenu: Ergebnisfenster (#400), Atlas-Änderungen (#721)
/// und „Prozesse am Projekt…“ (#62). Die Editorbefehle und Abschnittssprünge
/// führt IAtlasEditorMenu aus (#2935). Der Tag des Menüeintrags wählt den Befehl; jeder
/// Befehl mit einer Kennung der Befehlspalette meldet sich vorher bei den
/// Tastenkürzel-Tipps (#600) als Aufruf per Menü.</remarks>
unit Atlas.IDE.Base.Shell.MenuActions;

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>Befehle der Einträge im Atlas-Menü, je Gruppe über den Tag des Eintrags.</summary>
  TAtlasMenuActions = record
  public const
    // Tags der Ergebnisbefehle (RunResults).
    cResultsReferences = 0;
    cResultsImplementations = 1;
    cResultsSymbolSearch = 2;
    cResultsIncoming = 3;
    cResultsOutgoing = 4;
    cResultsSupertypes = 5;
    cResultsSubtypes = 6;
    cResultsWindow = 7;
    cResultsCallDiagram = 8;
    cResultsImpact = 9;
    cResultsDataFlowSources = 10;
    cResultsDataFlowTargets = 11;
  public
    /// <summary>Ergebnisfenster (#400): 0 Referenzen, 1 Implementierungen, 2 Symbolsuche, 3–6 Hierarchien,
    /// 7 Fenster, 8 Aufrufdiagramm, 9 Auswirkungen, 10/11 Datenfluss.</summary>
    class procedure RunResults(ACommand: Integer); static;
    /// <summary>Atlas-Änderungen (#721): 0 zurücknehmen, 1 wiederherstellen, 2 Liste.</summary>
    class procedure RunUndo(ACommand: Integer); static;
    /// <summary>„Prozesse am Projekt…“ (#62); ACommand führt den Serverbefehl im Hintergrund aus (nil ohne Server).
    /// </summary>
    class procedure ShowProcesses(const ACommand: TProc<string, TProc<TJSONValue>>); static;
    /// <summary>„Ladezeit der Packages…“ (#516): die Werte des letzten Starts.</summary>
    class procedure ShowPackageLoads; static;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Processes,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Lsp.DataFlow,
  Atlas.IDE.Base.Platform.Diagnostics.ProcessesDialog,
  Atlas.IDE.Base.Platform.Diagnostics.PackageLoadsDialog,
  Atlas.IDE.Base.Platform.Diagnostics.PackageLoadService,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.IDE.Base.Platform.Results.Impact,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips;

const
  // Kennungen der Befehlspalette für die Tastenkürzel-Tipps (#600), je Tag der Einträge.
  cResultsIds: array[0..11] of string = ('Atlas.References', 'Atlas.Implementations', 'Atlas.SymbolSearch',
    'Atlas.Callers', 'Atlas.Calls', 'Atlas.Supertypes', 'Atlas.Subtypes', 'Atlas.ResultsWindow', 'Atlas.CallDiagram',
    'Atlas.Impact', 'Atlas.DataFlowSources', 'Atlas.DataFlowTargets');
  cUndoIds: array[0..2] of string = ('Atlas.UndoChange', 'Atlas.RedoChange', 'Atlas.ChangeList');

/// <summary>Meldet AIds[ACommand] bei den Tastenkürzel-Tipps, wenn es den Tag dort gibt.</summary>
procedure Invoked(const AIds: array of string; ACommand: Integer);
begin
  if (ACommand >= Low(AIds)) and (ACommand <= High(AIds)) then
  begin
    TAtlasIdeShortcutTips.Invoked(AIds[ACommand]);
  end;
end;

/// <summary>Befehl ACommand des Ergebnisfensters; im Schutz von TAtlasFeature.Results.</summary>
procedure ResultsCommand(ACommand: Integer);
begin
  case ACommand of
    TAtlasMenuActions.cResultsReferences: TAtlasIdeResults.FindReferences;
    TAtlasMenuActions.cResultsImplementations: TAtlasIdeResults.FindImplementations;
    TAtlasMenuActions.cResultsSymbolSearch: TAtlasIdeResults.SearchSymbol;
    TAtlasMenuActions.cResultsIncoming: TAtlasIdeResults.ShowHierarchy(TAtlasHierarchyDirection.Incoming);
    TAtlasMenuActions.cResultsOutgoing: TAtlasIdeResults.ShowHierarchy(TAtlasHierarchyDirection.Outgoing);
    TAtlasMenuActions.cResultsSupertypes: TAtlasIdeResults.ShowHierarchy(TAtlasHierarchyDirection.Supertypes);
    TAtlasMenuActions.cResultsSubtypes: TAtlasIdeResults.ShowHierarchy(TAtlasHierarchyDirection.Subtypes);
    TAtlasMenuActions.cResultsCallDiagram: TAtlasIdeResults.ShowCallDiagram;
    TAtlasMenuActions.cResultsImpact: TAtlasIdeImpact.ShowAtCursor;
    TAtlasMenuActions.cResultsDataFlowSources: TAtlasIdeResults.ShowDataFlow(TAtlasDataFlowDirection.Sources);
    TAtlasMenuActions.cResultsDataFlowTargets: TAtlasIdeResults.ShowDataFlow(TAtlasDataFlowDirection.Targets);
  else
    TAtlasIdeResults.ShowWindow;
  end;
end;

/// <summary>Befehl ACommand der Atlas-Änderungen; im Schutz von TAtlasFeature.EditorCommands.</summary>
procedure UndoCommand(ACommand: Integer);
begin
  case ACommand of
    0: TAtlasIdeUndo.UndoLast;
    1: TAtlasIdeUndo.RedoLast;
  else
    TAtlasIdeUndo.ShowList;
  end;
end;

/// <summary>Was der Dialog „Prozesse am Projekt…“ (#62) braucht.</summary>
function ProcessesActions(const ACommand: TProc<string, TProc<TJSONValue>>): TAtlasProcessesActions;
begin
  Result := Default(TAtlasProcessesActions);
  // Im Hintergrund wie der Index-Status (#874); die Antwort kommt im Hauptthread.
  Result.Fetch :=
    procedure(ADone: TProc<TJSONValue>)
    begin
      if Assigned(ACommand) then
      begin
        ACommand(TAtlasProcessesView.cCommand, ADone);
      end
      else
      begin
        ADone(nil);
      end;
    end;
  Result.ModifiedFiles :=
    function: TArray<string>
    begin
      Result := TAtlasDirtyExport.ModifiedFiles;
    end;
  Result.CopyText :=
    procedure(AText: string)
    begin
      Clipboard.AsText := AText;
    end;
end;

{ TAtlasMenuActions }

class procedure TAtlasMenuActions.RunResults(ACommand: Integer);
begin
  Invoked(cResultsIds, ACommand);
  TAtlasGuard.Run(TAtlasFeature.Results,
    procedure
    begin
      ResultsCommand(ACommand);
    end);
end;

class procedure TAtlasMenuActions.RunUndo(ACommand: Integer);
begin
  Invoked(cUndoIds, ACommand);
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      UndoCommand(ACommand);
    end);
end;

class procedure TAtlasMenuActions.ShowProcesses(const ACommand: TProc<string, TProc<TJSONValue>>);
begin
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      TAtlasProcessesDialog.Execute(ProcessesActions(ACommand));
    end);
end;

class procedure TAtlasMenuActions.ShowPackageLoads;
begin
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      TAtlasPackageLoadsDialog.Execute(TAtlasPackageLoadService.Latest,
        TAtlasIdeSettings.Current.DiagnosticsPackageLoadTimes);
    end);
end;

end.
