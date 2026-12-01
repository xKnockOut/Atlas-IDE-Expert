unit Atlas.IDE.CodeInsight.Composition.EditorDrawing;

// Zeichnungen der Editor-Funktionen als Teile der Feature-Tabelle von Base (#2935): Ausblenden am Element (#628),
// Klammerpaare, Atlas-Spalte in der Zeilenleiste (#768), gleicher Text wie die Markierung (#709) und neu
// zugewiesene Variablen (#712); dazu die Rekursionssymbole (#623) als Schicht der Rinne, Code-Aktionen am Befund
// für das Fenster „Atlas-Prüfung“ und dessen Liste für „nächster Befund“ (#909). Base trägt die Teile hinter
// seinen eigenen ein und startet sie nach Stufe und Einstellung; Composition.Editor meldet an und ab.

interface

/// <summary>Teile, Schicht der Rinne und Code-Aktionen am Befund anmelden.</summary>
procedure ProvideEditorDrawing;
/// <summary>Anmeldungen rückwärts zurücknehmen.</summary>
procedure RevokeEditorDrawing;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.EditorSettings.Reader,
  Atlas.IDE.Foundation.GutterMarks,
  Atlas.IDE.Settings.Options,
  Atlas.IDE.Editor.Pairs,
  Atlas.IDE.Editor.Hide,
  Atlas.IDE.Editor.RecursionGutter,
  Atlas.IDE.Editor.GutterColumn,
  Atlas.IDE.Editor.SelectionMatches,
  Atlas.IDE.Editor.Reassigned,
  Atlas.IDE.Commands.Editor,
  Atlas.IDE.Workbench.Access,
  Atlas.IDE.CodeInsight.Adapters.ProblemFixes,
  Atlas.IDE.CodeInsight.Adapters.ElementHiding,
  Atlas.IDE.CodeInsight.Composition.Session;

var
  GRegistrations: TArray<IAtlasRegistration>;
  // Solange das Ausblenden läuft (#628).
  GHiding: IAtlasRegistration;
  Pairs: TAtlasEditorPairs;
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

procedure StartHide;
begin
  TAtlasIdeHide.Start;
  TAtlasIdeHide.OnShowSetting := ShowSetting;
  GHiding := AtlasModuleRegistry.Provide(IAtlasElementHiding,
    TAtlasElementHidingAdapter.Create as IAtlasElementHiding);
end;

procedure StopHide;
begin
  if GHiding <> nil then
  begin
    GHiding.Revoke;
    GHiding := nil;
  end;
  TAtlasIdeHide.OnShowSetting := nil;
  TAtlasIdeHide.Stop;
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
  Pairs := TAtlasEditorPairs.Create;
end;

procedure StopPairs;
begin
  FreeAndNil(Pairs);
end;

function PairsStarted: Boolean;
begin
  Result := Pairs <> nil;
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
  GutterColumn := TAtlasIdeGutterColumn.Create(RunningSession, OpenCodeActions,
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
  TAtlasIdeReassigned.Install(RunningSession);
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

procedure Provide(const AIID: TGUID; const AObject: IInterface);
begin
  GRegistrations := GRegistrations + [AtlasModuleRegistry.Provide(AIID, AObject)];
end;

procedure ProvideEditorDrawing;
begin
  if GRegistrations <> nil then
  begin
    Exit;
  end;
  // Rekursionssymbole (#623) als Schicht der gemeinsamen Rinne; fragt den Server nur, wenn er ohnehin läuft.
  Provide(IAtlasGutterLayer, TAtlasIdeRecursionGutter.Create(RunningSession, RunServerCommand) as IAtlasGutterLayer);
  Provide(IAtlasProblemFixes, TAtlasProblemFixesAdapter.Create as IAtlasProblemFixes);
  TAtlasIdeEditorCommands.OnStepList := StepWindow;
  // In dieser Reihenfolge hinter den Teilen von Base; Abbau rückwärts.
  Provide(IAtlasFeaturePart, TAtlasFeaturePart.When('Hide', HideWanted, HideStarted, StartHide, StopHide));
  Provide(IAtlasFeaturePart, TAtlasFeaturePart.When('Pairs', PairsWanted, PairsStarted, StartPairs, StopPairs));
  // Atlas-Spalte in der Zeilenleiste (#768): eigene Spalte, nur im normalen Start oder mit Einstellung.
  Provide(IAtlasFeaturePart, TAtlasFeaturePart.When('GutterColumn', GutterColumnWanted, GutterColumnStarted,
    StartGutterColumn, StopGutterColumn));
  Provide(IAtlasFeaturePart, TAtlasFeaturePart.When('SelectionMatches', SelectionMatchesWanted,
    SelectionMatchesStarted, StartSelectionMatches, StopSelectionMatches));
  Provide(IAtlasFeaturePart, TAtlasFeaturePart.When('Reassigned', ReassignedWanted, ReassignedStarted,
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
