unit Atlas.IDE.CodeInsight.Composition.EditorTools;

// Teil „EditorTools“ der Feature-Tabelle (#2935): die Editor-Hälfte des früheren Teils „Commands“ in seiner Start-
// und Abbaureihenfolge. Editorbefehle und Sprünge (Composition.Navigation), Gliederungsfenster (#537), Atlas-
// Editorleiste (#1101), mitlaufender Kopf (#506), Bearbeitungshilfen (Composition.Editing), Übersichtsleiste (#519)
// und Minimap (#873). Base trägt den Teil hinter seinen eigenen ein, also nach Verlauf, Einblenden, Gliederungsstand,
// Brotkrumen und Statusleiste (Composition.EditorBars), und baut ihn vor ihnen ab. Composition.Editor meldet an.

interface

/// <summary>Teil „EditorTools“ anmelden.</summary>
procedure ProvideEditorTools;
/// <summary>Anmeldung zurücknehmen.</summary>
procedure RevokeEditorTools;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Editor.NavHistory,
  Atlas.IDE.Outline.Service,
  Atlas.IDE.Outline.StickyScroll,
  Atlas.IDE.EditorToolbar.Service,
  Atlas.IDE.Editor.OverviewRuler,
  Atlas.IDE.Editor.Minimap,
  Atlas.IDE.Commands.KeyMap,
  Atlas.IDE.Problems.Controller,
  Atlas.IDE.CodeInsight.Composition.Palette,
  Atlas.IDE.CodeInsight.Composition.Navigation,
  Atlas.IDE.CodeInsight.Composition.Editing,
  Atlas.IDE.CodeInsight.Composition.Sources,
  Atlas.ToolsApi.Windows.Messages;

var
  GPart: IAtlasRegistration;
  ToolsInstalled: Boolean;

function FindingsOf(AFileName: string): Integer;
begin
  Result := 0;
  if TAtlasProblemsController.Current <> nil then
  begin
    Result := Length(TAtlasProblemsController.Current.ForFile(AFileName));
  end;
end;

function CanGoBack: Boolean;
begin
  Result := (TAtlasIdeNavHistory.History <> nil) and (TAtlasIdeNavHistory.History.BackCount > 0);
end;

function CanGoForward: Boolean;
begin
  Result := (TAtlasIdeNavHistory.History <> nil) and (TAtlasIdeNavHistory.History.ForwardCount > 0);
end;

/// <summary>Atlas-Editorleiste (#1101): Palette, Befunde, Verlauf und Meldungen über Hooks (kein Feature-Zyklus).
/// Die Palette entsteht später (StartPalette); die Hooks fragen sie erst beim Aufruf.</summary>
procedure StartEditorToolbar;
var
  mHooks: TAtlasIdeEditorToolbar.THooks;
begin
  mHooks := Default(TAtlasIdeEditorToolbar.THooks);
  mHooks.Commands := PaletteCommands;
  mHooks.Execute :=
    procedure(AId: string)
    begin
      ExecutePaletteCommand(AId);
    end;
  mHooks.ShowPalette := ShowPalette;
  mHooks.ShortCuts :=
    function: TFunc<string, string>
    begin
      Result := TAtlasIdeKeyMap.AtlasShortCuts();
    end;
  mHooks.FindingsOf := FindingsOf;
  mHooks.CanGoBack := CanGoBack;
  mHooks.CanGoForward := CanGoForward;
  mHooks.Message := TAtlasIdeMessages.Sink();
  TAtlasIdeEditorToolbar.Install(mHooks);
end;

procedure StartEditorTools;
begin
  ToolsInstalled := True;
  InstallNavigation;
  // Gliederungsfenster (#537) aus dem gemeinsamen Stand der Gliederung.
  TAtlasIdeOutline.Install;
  // Atlas-Editorleiste (#1101) nach den Brotkrumen (Position „in der Brotkrumenzeile“).
  StartEditorToolbar;
  // Mitlaufender Kopf (#506) aus demselben Gliederungsstand.
  TAtlasIdeStickyScroll.Install;
  ConnectEditorBars;
  InstallEditing;
  // Übersichtsleiste (#519) und Minimap (#873, fragt die Gliederung über TAtlasIdeOutlineCache).
  TAtlasIdeOverviewRuler.Install;
  TAtlasIdeMinimap.Install;
end;

procedure StopEditorTools;
begin
  DisconnectEditorBars;
  TAtlasIdeStickyScroll.Uninstall;
  TAtlasIdeEditorToolbar.Uninstall;
  TAtlasIdeMinimap.Uninstall;
  TAtlasIdeOverviewRuler.Uninstall;
  UninstallEditing;
  TAtlasIdeOutline.Uninstall;
  UninstallNavigation;
  ToolsInstalled := False;
end;

function EditorToolsStarted: Boolean;
begin
  Result := ToolsInstalled;
end;

procedure ProvideEditorTools;
begin
  if GPart = nil then
  begin
    GPart := AtlasModuleRegistry.Provide(IAtlasFeaturePart, TAtlasFeaturePart.AtLevel('EditorTools',
      TAtlasSafeLevel.Safe, EditorToolsStarted, StartEditorTools, StopEditorTools));
  end;
end;

procedure RevokeEditorTools;
begin
  if GPart <> nil then
  begin
    GPart.Revoke;
    GPart := nil;
  end;
end;

end.
