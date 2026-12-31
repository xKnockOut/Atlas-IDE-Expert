/// <summary>Andockbares Ergebnisfenster „Atlas-Ergebnisse“ in der IDE.</summary>
/// <remarks>
/// Andockbares Ergebnisfenster „Atlas-Ergebnisse“ (#400) mit dem Frame TAtlasResultsFrame, angedockt über
/// TAtlasFrameDock. Es entsteht beim ersten Gebrauch, folgt dem IDE-Thema (ApplyTheme nach einem Wechsel, samt
/// Atlas-Symbol #751) und lässt sich wie die Fenster der IDE andocken. Beim Entladen des Packages gibt Release es
/// frei.
/// - Öffnen, Aufrufhierarchie und Datenfluss bedient, wer das Fenster vorbereitet (Prepare). Das Aufrufdiagramm
///   (#1122) ist nur erlaubt, solange DiagramAllowed True liefert (callHierarchy.diagram); ApplySettings überträgt
///   das nach einer Änderung.
/// - Listen anderer Teile bringen ihre Aktionen beim Zeigen mit: Änderungen (#721), Auswirkung (#1120), Weg zwischen
///   Symbolen (#1117), Issues (#1275), Listen eines Moduls (#1455). Stoppt der Teil, löst er sie mit Release…
///   (Regel 3).</remarks>
unit Atlas.ToolsApi.Results.Window;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.SymbolPath.Model,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.DataFlow,
  Atlas.Vcl.Results.View,
  Atlas.Vcl.Results.Hierarchy,
  Atlas.Vcl.Results.Changes,
  Atlas.Vcl.Results.Items,
  Atlas.Vcl.Results.SymbolPath,
  Atlas.Vcl.Results.ImpactView,
  Atlas.Vcl.Results.DataFlow,
  Atlas.Vcl.Results.Issues,
  Atlas.Vcl.Results.Frame,
  Atlas.ToolsApi.Windows.FrameDock;

type
  /// <summary>Was das Ergebnisfenster von den Befehlen braucht, die es füllen; ein leeres Feld lässt es aus.
  /// </summary>
  TAtlasResultsWindowHooks = record
    /// <summary>Sprung zu einer Stelle (Doppelklick, Enter).</summary>
    Open: TAtlasResultsOpen;
    /// <summary>Nächste Ebene einer Hierarchie.</summary>
    Expand: TAtlasHierarchyExpand;
    /// <summary>Aufrufdiagramm erlaubt (#1122, callHierarchy.diagram); nil = nein.</summary>
    DiagramAllowed: TFunc<Boolean>;
    /// <summary>Datei gehört zu einem Projekt der Gruppe („Nur Projekt-Units“ im Diagramm); nil = alle.</summary>
    IsProjectFile: TFunc<string, Boolean>;
    /// <summary>Datenfluss (#690): nächste Ebene.</summary>
    FlowExpand: TAtlasDataFlowExpand;
    /// <summary>Datenfluss (#690): Filter geändert.</summary>
    FlowFilter: TAtlasDataFlowFilter;
  end;

  TAtlasIdeResultsWindow = class
  private
    class var FHooks: TAtlasResultsWindowHooks;
    class var FDock: TAtlasFrameDock;
    /// <summary>Meldet das Fenster bei der IDE an, falls noch nicht geschehen.</summary>
    class procedure EnsureDock; static;
    /// <summary>Öffnen, Hierarchie und Datenfluss von AFrame an die Haken.</summary>
    class procedure Wire(AFrame: TAtlasResultsFrame); static;
    /// <summary>Ist das Aufrufdiagramm erlaubt?</summary>
    class function DiagramAllowed: Boolean; static;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Frame: TAtlasResultsFrame; static;
    /// <summary>Zeigt die Fundstellen AEntries unter dem Titel ATitle.</summary>
    class procedure ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>); static;
    /// <summary>Verwendungen getrennt nach Treffersicherheit (#1119): „Sicher“ und „Erschlossen“.</summary>
    class procedure ShowReferences(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>); static;
    /// <summary>Aufrufhierarchie zeigen; AAsDiagram: gleich als Aufrufdiagramm (#1122), sofern erlaubt.</summary>
    class procedure ShowHierarchy(const ATitle: string; ADirection: TAtlasHierarchyDirection;
      const ARoots: TArray<TAtlasHierarchyItem>; AAsDiagram: Boolean); static;
    /// <summary>Nach geänderten Einstellungen: Diagramm erlauben oder abschalten (#1122).</summary>
    class procedure ApplySettings; static;
    /// <summary>Liste „Atlas-Änderungen“ (#721), neueste Sätze zuerst, mit ihren Aktionen AActions.</summary>
    class procedure ShowChanges(const ATitle: string; const ASets: TArray<TAtlasChangeSet>;
      const AActions: TAtlasChangeActions); static;
    /// <summary>Aktionen der Liste „Atlas-Änderungen“ vergessen.</summary>
    class procedure ReleaseChanges; static;
    /// <summary>Liste mit Kennungen eines Moduls (#1455, etwa die Notizen #545); die Aktionen kommen mit der
    /// Liste.</summary>
    class procedure ShowItems(const AList: TAtlasResultsItemList); static;
    /// <summary>Aktionen der Liste von AOwner vergessen (Modul stoppt, Regel 3).</summary>
    class procedure ReleaseItems(const AOwner: string); static;
    /// <summary>Weg zwischen Symbolen (#1117) als gezeichnete Kette; AShowRoute: „In Architekturkarte zeigen“, nil ohne
    /// Karte.</summary>
    class procedure ShowSymbolPath(const ATitle: string; const AAnswer: TAtlasSymbolPathAnswer;
      const AShowRoute: TAtlasShowRoute); static;
    /// <summary>„In Architekturkarte zeigen“ vergessen (Modul stoppt, Regel 3).</summary>
    class procedure ReleaseSymbolPath; static;
    /// <summary>Hinweis statt einer Kette (Suche läuft, Fehler).</summary>
    class procedure ShowSymbolPathMessage(const ATitle, AText: string); static;
    /// <summary>Auswirkungen einer Änderung am Symbol (#1120): direkt, indirekt, Tests; AActions: andere Tiefe, Tests
    /// ausführen.</summary>
    class procedure ShowImpact(const ATitle: string; const AImpact: TAtlasImpact;
      const AActions: TAtlasImpactActions); static;
    /// <summary>Baum des Datenflusses (#690) mit Tiefengrenze und den Filtern der Anfrage.</summary>
    class procedure ShowDataFlow(const ATitle: string; ADirection: TAtlasDataFlowDirection;
      const AResult: TAtlasDataFlowResult; AMaxDepth: Integer; AOnlyProject, AExcludeTests: Boolean); static;
    /// <summary>Issues zu einer Methode bzw. Unit (#1275); AList kennzeichnet die Liste, AActions bekommt ihre
    /// Klicks.</summary>
    class procedure ShowIssues(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>;
      const AActions: TAtlasIssueActions); static;
    /// <summary>Klicks auf Issue-Listen vergessen (Modul stoppt, Regel 3).</summary>
    class procedure ReleaseIssues; static;
    /// <summary>Steht die Liste AList gerade im Fenster? Legt nichts an.</summary>
    class function ShowsIssues(AList: Integer): Boolean; static;
    /// <summary>Wie ShowIssues, aber nur im vorhandenen Fenster; legt nichts an und holt nichts nach vorn.</summary>
    class procedure FillIssues(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>;
      const AActions: TAtlasIssueActions); static;
    /// <summary>Text eines Issues nachtragen, solange die Liste AList gezeigt wird; holt nichts nach vorn.</summary>
    class procedure SetIssueText(AList, AId: Integer; const AText: string); static;
    /// <summary>Frame, falls das Fenster schon existiert; legt nichts an und holt nichts nach vorn.</summary>
    class function ExistingFrame: TAtlasResultsFrame; static;
    /// <summary>Nach einem Themenwechsel: Inhalt im Thema der IDE, Symbol dazu.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879); AHooks bedienen es bis Release.</summary>
    class procedure Prepare(const AHooks: TAtlasResultsWindowHooks); static;
    /// <summary>Beim Entladen: Haken vergessen, Fenster schließen und freigeben.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Atlas.Plugin.Results.Strings,
  Atlas.Vcl.Results.CallDiagram;

{ TAtlasIdeResultsWindow }

class procedure TAtlasIdeResultsWindow.Wire(AFrame: TAtlasResultsFrame);
begin
  AFrame.OnOpen :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      if Assigned(FHooks.Open) then
      begin
        FHooks.Open(AFileName, ALine, ACharacter);
      end;
    end;
  AFrame.Hierarchy.OnExpand :=
    procedure(ADirection: TAtlasHierarchyDirection; const AItem: TAtlasHierarchyItem; const ADone: TAtlasCallLoaded)
    begin
      if Assigned(FHooks.Expand) then
      begin
        FHooks.Expand(ADirection, AItem, ADone);
      end
      else
      begin
        ADone(nil);
      end;
    end;
  AFrame.Flow.OnExpand :=
    procedure(ADirection: TAtlasDataFlowDirection; const ASource: TAtlasDataFlowSymbol;
      const APath: TArray<string>; const ADone: TAtlasDataFlowLoaded)
    begin
      if Assigned(FHooks.FlowExpand) then
      begin
        FHooks.FlowExpand(ADirection, ASource, APath, ADone);
      end
      else
      begin
        ADone(Default(TAtlasDataFlowResult));
      end;
    end;
  AFrame.Flow.OnFilter :=
    procedure(AOnlyProject, AExcludeTests: Boolean)
    begin
      if Assigned(FHooks.FlowFilter) then
      begin
        FHooks.FlowFilter(AOnlyProject, AExcludeTests);
      end;
    end;
end;

class procedure TAtlasIdeResultsWindow.EnsureDock;
begin
  if FDock <> nil then
  begin
    Exit;
  end;
  FDock := TAtlasFrameDock.Create('AtlasResults',
    function: string
    begin
      Result := TAtlasResultsStrings.Text(TAtlasResultsTextId.ResultsCaption);
    end, TAtlasResultsFrame,
    procedure(AFrame: TCustomFrame)
    begin
      Wire(TAtlasResultsFrame(AFrame));
    end);
end;

class function TAtlasIdeResultsWindow.DiagramAllowed: Boolean;
begin
  Result := Assigned(FHooks.DiagramAllowed) and FHooks.DiagramAllowed();
end;

class function TAtlasIdeResultsWindow.Frame: TAtlasResultsFrame;
begin
  EnsureDock;
  FDock.Show;
  Result := ExistingFrame;
end;

class procedure TAtlasIdeResultsWindow.ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Entries.Show(ATitle, TAtlasResults.Group(AEntries));
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowReferences(const ATitle: string;
  const AEntries: TArray<TAtlasResultEntry>);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Entries.ShowRated(ATitle, AEntries, TAtlasResultsStrings.Text(TAtlasResultsTextId.ResultsSureGroup),
      TAtlasResultsStrings.Text(TAtlasResultsTextId.ResultsInferredGroup));
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowHierarchy(const ATitle: string; ADirection: TAtlasHierarchyDirection;
  const ARoots: TArray<TAtlasHierarchyItem>; AAsDiagram: Boolean);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget = nil then
  begin
    Exit;
  end;
  mTarget.Hierarchy.DiagramAllowed := DiagramAllowed;
  mTarget.Hierarchy.IsProjectFile := FHooks.IsProjectFile;
  mTarget.Hierarchy.Show(ATitle, ADirection, ARoots, AAsDiagram);
end;

class procedure TAtlasIdeResultsWindow.ApplySettings;
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := ExistingFrame;
  if mTarget <> nil then
  begin
    mTarget.Hierarchy.DiagramAllowed := DiagramAllowed;
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowChanges(const ATitle: string; const ASets: TArray<TAtlasChangeSet>;
  const AActions: TAtlasChangeActions);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Changes.OnUndo := AActions.Undo;
    mTarget.Changes.OnRedo := AActions.Redo;
    mTarget.Changes.OnDiff := AActions.Diff;
    mTarget.Changes.Show(ATitle, ASets, Now, False);
  end;
end;

class procedure TAtlasIdeResultsWindow.ReleaseChanges;
begin
  if ExistingFrame <> nil then
  begin
    ExistingFrame.Changes.OnUndo := nil;
    ExistingFrame.Changes.OnRedo := nil;
    ExistingFrame.Changes.OnDiff := nil;
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowItems(const AList: TAtlasResultsItemList);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Items.Show(AList);
  end;
end;

class procedure TAtlasIdeResultsWindow.ReleaseItems(const AOwner: string);
begin
  if ExistingFrame <> nil then
  begin
    ExistingFrame.Items.Release(AOwner);
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowSymbolPath(const ATitle: string; const AAnswer: TAtlasSymbolPathAnswer;
  const AShowRoute: TAtlasShowRoute);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Path.OnShowRoute := AShowRoute;
    mTarget.Path.Show(ATitle, AAnswer, Assigned(AShowRoute));
  end;
end;

class procedure TAtlasIdeResultsWindow.ReleaseSymbolPath;
begin
  if ExistingFrame <> nil then
  begin
    ExistingFrame.Path.OnShowRoute := nil;
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowSymbolPathMessage(const ATitle, AText: string);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Path.ShowText(ATitle, AText);
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowImpact(const ATitle: string; const AImpact: TAtlasImpact;
  const AActions: TAtlasImpactActions);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Impact.OnDepth := AActions.Depth;
    mTarget.Impact.OnRunTests := AActions.RunTests;
    mTarget.Impact.Show(ATitle, AImpact);
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowDataFlow(const ATitle: string; ADirection: TAtlasDataFlowDirection;
  const AResult: TAtlasDataFlowResult; AMaxDepth: Integer; AOnlyProject, AExcludeTests: Boolean);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Flow.Show(ATitle, ADirection, AResult, AMaxDepth, AOnlyProject, AExcludeTests);
  end;
end;

class procedure TAtlasIdeResultsWindow.ShowIssues(const ATitle: string; AList: Integer;
  const AIssues: TArray<TAtlasResultIssue>; const AActions: TAtlasIssueActions);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := Frame;
  if mTarget <> nil then
  begin
    mTarget.Issues.OnOpen := AActions.Open;
    mTarget.Issues.OnCommit := AActions.Commit;
    mTarget.Issues.Show(ATitle, AList, AIssues);
  end;
end;

class procedure TAtlasIdeResultsWindow.ReleaseIssues;
begin
  if ExistingFrame <> nil then
  begin
    ExistingFrame.Issues.OnOpen := nil;
    ExistingFrame.Issues.OnCommit := nil;
  end;
end;

class function TAtlasIdeResultsWindow.ShowsIssues(AList: Integer): Boolean;
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := ExistingFrame;
  Result := (mTarget <> nil) and mTarget.Issues.Shows and (mTarget.Issues.List = AList);
end;

class procedure TAtlasIdeResultsWindow.FillIssues(const ATitle: string; AList: Integer;
  const AIssues: TArray<TAtlasResultIssue>; const AActions: TAtlasIssueActions);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := ExistingFrame;
  if mTarget <> nil then
  begin
    mTarget.Issues.OnOpen := AActions.Open;
    mTarget.Issues.OnCommit := AActions.Commit;
    mTarget.Issues.Show(ATitle, AList, AIssues);
  end;
end;

class procedure TAtlasIdeResultsWindow.SetIssueText(AList, AId: Integer; const AText: string);
var
  mTarget: TAtlasResultsFrame;
begin
  mTarget := ExistingFrame;
  if mTarget <> nil then
  begin
    mTarget.Issues.SetText(AList, AId, AText);
  end;
end;

class function TAtlasIdeResultsWindow.ExistingFrame: TAtlasResultsFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasResultsFrame) then
  begin
    Result := TAtlasResultsFrame(FDock.Frame);
  end;
end;

class procedure TAtlasIdeResultsWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

class procedure TAtlasIdeResultsWindow.Prepare(const AHooks: TAtlasResultsWindowHooks);
begin
  FHooks := AHooks;
  EnsureDock;
end;

class procedure TAtlasIdeResultsWindow.Release;
begin
  FHooks := Default(TAtlasResultsWindowHooks);
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
