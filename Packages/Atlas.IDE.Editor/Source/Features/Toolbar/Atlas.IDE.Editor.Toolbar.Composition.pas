/// <summary>Setzt das Feature Editorleiste zusammen.</summary>
/// <remarks>
/// Erzeugt die Teile (Rechnung, Knöpfe, Abschnitte, Rücksprungpunkte) und reicht sie mit den Diensten des Moduls ins
/// Hosting. Customize öffnet den Dialog „Leiste anpassen“ für den Reiter „Editor“ des Moduls.</remarks>
unit Atlas.IDE.Editor.Toolbar.Composition;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasToolbarComposition = record
  public
    /// <summary>Leiste anlegen (auch ohne sichtbare Leiste: Abschnittssprünge und Rücksprung).</summary>
    class procedure Install(const AHooks: TAtlasToolbarHooks); static;
    /// <summary>Meldet die Editorleiste ab.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.toolbar* neu lesen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Leisten neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Befehle des Hostings für Menü, Tasten und Befehlspalette.</summary>
    class function Actions: TAtlasToolbarActions; static;
    /// <summary>Dialog „Leiste anpassen“ auf den Werten der Optionsseite; True, wenn er mit OK geschlossen wurde.
    /// </summary>
    class function Customize(var ALayout: TAtlasToolbarArrangement): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Toolbar.Providers.Buttons,
  Atlas.IDE.Editor.Toolbar.Providers.Plan,
  Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints,
  Atlas.IDE.Editor.Toolbar.Providers.Sections,
  Atlas.IDE.Editor.Toolbar.Hosting.Service,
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
  TAtlasIdeEditorToolbar.Install(AHooks, mParts);
end;

class procedure TAtlasToolbarComposition.Uninstall;
begin
  TAtlasIdeEditorToolbar.Uninstall;
end;

class procedure TAtlasToolbarComposition.ApplySettings;
begin
  TAtlasIdeEditorToolbar.ApplySettings;
end;

class procedure TAtlasToolbarComposition.ThemeChanged;
begin
  TAtlasIdeEditorToolbar.ThemeChanged;
end;

class function TAtlasToolbarComposition.Actions: TAtlasToolbarActions;
begin
  Result := Default(TAtlasToolbarActions);
  Result.GotoInterface :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GoToSection(TAtlasSectionTarget.InterfacePart);
    end;
  Result.GotoImplementation :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GoToSection(TAtlasSectionTarget.ImplementationPart);
    end;
  Result.GotoUses :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GoToSection(TAtlasSectionTarget.UsesClause);
    end;
  Result.GotoInitialization :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GoToSection(TAtlasSectionTarget.Initialization_);
    end;
  Result.ReturnFromSection :=
    procedure
    begin
      TAtlasIdeEditorToolbar.ReturnFromSection;
    end;
  Result.FindMethod :=
    procedure
    begin
      TAtlasIdeEditorToolbar.FindMethod;
    end;
  Result.Customize :=
    procedure
    begin
      TAtlasIdeEditorToolbar.Customize;
    end;
end;

class function TAtlasToolbarComposition.Customize(var ALayout: TAtlasToolbarArrangement): Boolean;
begin
  Result := TAtlasToolbarCustomizer.Customize(TAtlasIdeEditorToolbar.CommandInfos, ALayout);
end;

end.
