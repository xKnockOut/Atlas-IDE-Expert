unit Atlas.IDE.Editor.Composition.EditorDrawing;

// Zeichnungen der Editor-Funktionen als Teile der Feature-Tabelle von Base (#2935): Ausblenden am Element (#628),
// Klammerpaare, Atlas-Spalte in der Zeilenleiste (#768), gleicher Text wie die Markierung (#709) und neu
// zugewiesene Variablen (#712); dazu die Rekursionssymbole (#623) als Schicht der Rinne, Code-Aktionen am Befund
// für das Fenster „Atlas-Prüfung“ und dessen Liste für „nächster Befund“ (#909). Base trägt die Teile hinter
// seinen eigenen ein und startet sie nach Stufe und Einstellung; Composition.Editor meldet sie über den Scope des
// Moduls an und ab.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Teile, Schicht der Rinne und Code-Aktionen am Befund über AScope anmelden.</summary>
procedure ProvideEditorDrawing(const AScope: IAtlasModuleScope);
/// <summary>Anmeldungen rückwärts zurücknehmen.</summary>
procedure RevokeEditorDrawing;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Foundation.GutterMarks,
  Atlas.IDE.Settings.Options,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Hide.Composition,
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.Gutter.Hosting.Recursion,
  Atlas.IDE.Editor.Gutter.Hosting.Column,
  Atlas.IDE.Editor.Selection.Hosting.Occurrences,
  Atlas.IDE.Editor.Reassigned.Hosting.Painter,
  Atlas.IDE.Editor.Reassigned.Providers.Marks,
  Atlas.IDE.Editor.Commands.Editor,
  Atlas.IDE.Workbench.Access,
  Atlas.IDE.Editor.Adapters.ProblemFixes,
  Atlas.IDE.Editor.Adapters.ElementHiding,
  Atlas.IDE.Foundation.Host,
  Atlas.ToolsApi.EditorLines.Lens;

var
  GRegistrations: TArray<IAtlasRegistration>;
  // Solange das Ausblenden läuft (#628).
  GHiding: IAtlasRegistration;
  // Atlas-Spalte in der Zeilenleiste (#768).
  GutterColumn: TAtlasIdeGutterColumn;
  // Gleichen Text wie die Markierung hervorheben (#709).
  SelectionMatches: TAtlasIdeSelectionMatches;

/// <summary>Nicht minimal und dazu normal oder mit Einstellung AOn.</summary>
function NormalOrSetting(ALevel: TAtlasSafeLevel; AOn: Boolean): Boolean;
begin
  Result := (ALevel <> TAtlasSafeLevel.Minimal) and ((ALevel = TAtlasSafeLevel.Normal) or AOn);
end;

function HideWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := ALevel <> TAtlasSafeLevel.Minimal;
end;

/// <summary>Einstellung AKey auf der Optionsseite zeigen.</summary>
procedure ShowSetting(AKey: string);
var
  mKey: string;
begin
  mKey := AKey;
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasOptionsRegistration.ShowSetting(mKey);
    end);
end;

procedure StartHide(const AScope: IAtlasModuleScope);
begin
  TAtlasHideComposition.Start(ShowSetting);
  TAtlasEditorFeatureActions.Hide := TAtlasHideComposition.Actions;
  GHiding := AScope.Provide(IAtlasElementHiding,
    TAtlasElementHidingAdapter.Create(TAtlasEditorFeatureActions.Hide) as IAtlasElementHiding);
end;

procedure StopHide;
begin
  if GHiding <> nil then
  begin
    GHiding.Revoke;
    GHiding := nil;
  end;
  TAtlasEditorFeatureActions.Hide := Default(TAtlasHideActions);
  TAtlasHideComposition.Stop;
end;

/// <summary>Start des Teils „Hide“: meldet das Ausblenden über AScope an.</summary>
function HideStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      StartHide(AScope);
    end;
end;

function HideStarted: Boolean;
begin
  Result := GHiding <> nil;
end;

/// <summary>Editor-Zeichnungen: im normalen Start oder mit einer ihrer Einstellungen.</summary>
function PairsWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel = TAtlasSafeLevel.Normal) or TAtlasEditorSettings.Current.PairColors or
    TAtlasEditorSettings.Current.PairGuides or TAtlasEditorSettings.Current.InactiveDim;
end;

procedure StartPairs;
begin
  TAtlasStructureComposition.StartPairs;
end;

procedure StopPairs;
begin
  TAtlasStructureComposition.StopPairs;
end;

function PairsStarted: Boolean;
begin
  Result := TAtlasStructureComposition.PairsStarted;
end;

function GutterColumnWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := NormalOrSetting(ALevel, TAtlasEditorSettings.Current.GutterColumn);
end;

procedure OpenCodeActions;
begin
  TAtlasIdeEditorCommands.CodeActions;
end;

procedure StartGutterColumn;
begin
  // Fragt den Server nur, wenn er ohnehin läuft.
  GutterColumn := TAtlasIdeGutterColumn.Create(TAtlasIdeHost.RunningSession, OpenCodeActions,
    procedure(const AAction: TLspCodeAction)
    begin
      TAtlasIdeEditorCommands.ApplyAction(AAction);
    end);
end;

procedure StopGutterColumn;
begin
  FreeAndNil(GutterColumn);
end;

function GutterColumnStarted: Boolean;
begin
  Result := GutterColumn <> nil;
end;

function SelectionMatchesWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := NormalOrSetting(ALevel, TAtlasEditorSettings.Current.SelectionMatches);
end;

procedure StartSelectionMatches;
begin
  SelectionMatches := TAtlasIdeSelectionMatches.Create;
end;

procedure StopSelectionMatches;
begin
  FreeAndNil(SelectionMatches);
end;

function SelectionMatchesStarted: Boolean;
begin
  Result := SelectionMatches <> nil;
end;

function ReassignedWanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := NormalOrSetting(ALevel, TAtlasEditorSettings.Current.Reassigned);
end;

procedure StartReassigned;
begin
  // Fragt den Server nur, wenn er ohnehin läuft.
  TAtlasIdeReassigned.Install(TAtlasIdeHost.RunningSession, TAtlasReassignedMarks.New);
end;

procedure StopReassigned;
begin
  TAtlasIdeReassigned.Uninstall;
end;

function ReassignedStarted: Boolean;
begin
  Result := TAtlasIdeReassigned.Installed;
end;

/// <summary>„Nächster Befund“ geht durch die gefilterte Liste des Fensters „Atlas-Prüfung“, wenn es sichtbar ist.
/// </summary>
function StepWindow(AForward: Boolean): Boolean;
begin
  Result := TAtlasProblemsCommands.StepWindow(AForward);
end;

/// <summary>Befehle der Rekursionssymbole (#623) nebenläufig an den laufenden Server: Antwort als JSON im
/// Hauptthread, solange AScope offen ist; ohne Server sofort nil. Den Wert gibt die Antwort nach ADone frei.
/// </summary>
function RecursionCommands(const AScope: IAtlasModuleScope): TAtlasLensCommandProc;
begin
  Result :=
    procedure(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<TJSONValue>)
    begin
      if not TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.RecursionMarkers, ACommand, AArgumentsJson,
        ATimeoutMs,
        procedure(AText: string)
        var
          mValue: TJSONValue;
        begin
          mValue := TJSONObject.ParseJSONValue(AText);
          try
            ADone(mValue);
          finally
            mValue.Free;
          end;
        end) then
      begin
        ADone(nil);
      end;
    end;
end;

procedure Provide(const AScope: IAtlasModuleScope; const AIID: TGUID; const AObject: IInterface);
begin
  GRegistrations := GRegistrations + [AScope.Provide(AIID, AObject)];
end;

procedure ProvideEditorDrawing(const AScope: IAtlasModuleScope);
begin
  if GRegistrations <> nil then
  begin
    Exit;
  end;
  // Rekursionssymbole (#623) als Schicht der gemeinsamen Rinne; fragt den Server nur, wenn er ohnehin läuft.
  Provide(AScope, IAtlasGutterLayer,
    TAtlasIdeRecursionGutter.Create(TAtlasIdeHost.RunningSession, RecursionCommands(AScope)) as IAtlasGutterLayer);
  Provide(AScope, IAtlasProblemFixes, TAtlasProblemFixesAdapter.Create as IAtlasProblemFixes);
  TAtlasIdeEditorCommands.OnStepList := StepWindow;
  // In dieser Reihenfolge hinter den Teilen von Base; Abbau rückwärts.
  Provide(AScope, IAtlasFeaturePart, TAtlasFeaturePart.When('Hide', HideWanted, HideStarted, HideStarter(AScope),
    StopHide));
  Provide(AScope, IAtlasFeaturePart, TAtlasFeaturePart.When('Pairs', PairsWanted, PairsStarted, StartPairs, StopPairs));
  // Atlas-Spalte in der Zeilenleiste (#768): eigene Spalte, nur im normalen Start oder mit Einstellung.
  Provide(AScope, IAtlasFeaturePart, TAtlasFeaturePart.When('GutterColumn', GutterColumnWanted, GutterColumnStarted,
    StartGutterColumn, StopGutterColumn));
  Provide(AScope, IAtlasFeaturePart, TAtlasFeaturePart.When('SelectionMatches', SelectionMatchesWanted,
    SelectionMatchesStarted, StartSelectionMatches, StopSelectionMatches));
  Provide(AScope, IAtlasFeaturePart, TAtlasFeaturePart.When('Reassigned', ReassignedWanted, ReassignedStarted,
    StartReassigned, StopReassigned));
end;

procedure RevokeEditorDrawing;
var
  mIndex: Integer;
begin
  for mIndex := High(GRegistrations) downto 0 do
  begin
    GRegistrations[mIndex].Revoke;
  end;
  GRegistrations := nil;
  TAtlasIdeEditorCommands.OnStepList := nil;
end;

end.
