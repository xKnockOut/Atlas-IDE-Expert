/// <summary>Setzt das Feature Editorleiste zusammen.</summary>
/// <remarks>
/// Erzeugt die Teile (Rechnung, Knöpfe, Abschnitte, Rücksprungpunkte) und reicht sie mit den Diensten des Moduls ins
/// Hosting. Customize öffnet den Dialog „Leiste anpassen“ für den Reiter „Editor“ des Moduls.</remarks>
unit Atlas.IDE.Editor.Toolbar.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Hosting.Service;

type
  TAtlasToolbarComposition = record
  private class var
    FToolbar: TAtlasIdeEditorToolbar;
  private
    /// <summary>Sprung zum Abschnitt ATarget; ohne Install nichts.</summary>
    class function SectionJump(ATarget: TAtlasSectionTarget): TProc; static;
  public
    /// <summary>Leiste anlegen (auch ohne sichtbare Leiste: Abschnittssprünge und Rücksprung).</summary>
    class procedure Install(const AHooks: TAtlasToolbarHooks); static;
    /// <summary>Meldet die Editorleiste ab.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.toolbar* neu lesen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Leisten neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Befehle des Hostings für Menü, Tasten und Befehlspalette; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasToolbarActions; static;
    /// <summary>Dialog „Leiste anpassen“ auf den Werten der Optionsseite; True, wenn er mit OK geschlossen wurde.
    /// </summary>
    class function Customize(var ALayout: TAtlasToolbarArrangement): Boolean; static;
  end;

implementation

uses
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Editor.Toolbar.Providers.Buttons,
  Atlas.IDE.Editor.Toolbar.Providers.Plan,
  Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints,
  Atlas.IDE.Editor.Toolbar.Providers.Sections,
  Atlas.IDE.Editor.Toolbar.Hosting.Customizer;

{ TAtlasToolbarComposition }

class procedure TAtlasToolbarComposition.Install(const AHooks: TAtlasToolbarHooks);
var
  mParts: TAtlasToolbarParts;
begin
  mParts.Plan := TAtlasToolbarPlanProvider.New;
  mParts.Points := TAtlasReturnPointsProvider.New;
  mParts.Sections := TAtlasToolbarSectionsProvider.New;
  mParts.Buttons := TAtlasToolbarButtonsProvider.New(AHooks, mParts.Sections);
  FreeAndNil(FToolbar);
  // Immer: Die Abschnittsbefehle samt Rücksprung arbeiten auch ohne Leiste.
  FToolbar := TAtlasIdeEditorToolbar.Create(AHooks, mParts);
end;

class procedure TAtlasToolbarComposition.Uninstall;
begin
  FreeAndNil(FToolbar);
end;

class procedure TAtlasToolbarComposition.ApplySettings;
begin
  TAtlasEditorBarState.ResetOf(FToolbar);
end;

class procedure TAtlasToolbarComposition.ThemeChanged;
begin
  TAtlasEditorBarState.ThemeOf(FToolbar);
end;

class function TAtlasToolbarComposition.SectionJump(ATarget: TAtlasSectionTarget): TProc;
begin
  Result :=
    procedure
    begin
      if FToolbar <> nil then
      begin
        FToolbar.GoToSection(ATarget);
      end;
    end;
end;

class function TAtlasToolbarComposition.Actions: TAtlasToolbarActions;
begin
  Result := Default(TAtlasToolbarActions);
  Result.GotoInterface := SectionJump(TAtlasSectionTarget.InterfacePart);
  Result.GotoImplementation := SectionJump(TAtlasSectionTarget.ImplementationPart);
  Result.GotoUses := SectionJump(TAtlasSectionTarget.UsesClause);
  Result.GotoInitialization := SectionJump(TAtlasSectionTarget.Initialization_);
  Result.ReturnFromSection :=
    procedure
    begin
      if FToolbar <> nil then
      begin
        FToolbar.ReturnFromSection;
      end;
    end;
  Result.FindMethod :=
    procedure
    begin
      if FToolbar <> nil then
      begin
        FToolbar.FindMethod;
      end;
    end;
  Result.Customize :=
    procedure
    begin
      if FToolbar <> nil then
      begin
        FToolbar.Customize;
      end;
    end;
end;

class function TAtlasToolbarComposition.Customize(var ALayout: TAtlasToolbarArrangement): Boolean;
var
  mInfos: TArray<TAtlasToolbarCommandInfo>;
begin
  // Auch ohne laufende Leiste, dann ohne Befehle zur Auswahl.
  mInfos := nil;
  if FToolbar <> nil then
  begin
    mInfos := FToolbar.CommandInfos;
  end;
  Result := TAtlasToolbarCustomizer.Customize(mInfos, ALayout);
end;

end.
