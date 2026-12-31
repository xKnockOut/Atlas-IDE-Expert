/// <summary>Setzt das Feature Editorleiste zusammen: Rechnung, Rücksprungpunkte und Dienste gehen ins
/// Hosting.</summary>
/// <remarks>
/// Setzt das Feature Editorleiste zusammen: Rechnung und Rücksprungpunkte (Providers) und die Dienste des Moduls
/// (TAtlasToolbarHooks) gehen ins Hosting; die Befehle des Hostings (TAtlasToolbarActions) setzt die Shell für Menü,
/// Tasten und Befehlspalette. Den Dialog „Leiste anpassen“
/// öffnet Customize für den Reiter „Editor“ des Moduls.</remarks>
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
  Atlas.IDE.Editor.Toolbar.Providers.Plan,
  Atlas.IDE.Editor.Toolbar.Hosting.Service,
  Atlas.IDE.Editor.Toolbar.Hosting.Customizer;

{ TAtlasToolbarComposition }

class procedure TAtlasToolbarComposition.Install(const AHooks: TAtlasToolbarHooks);
var
  mPlan: IAtlasToolbarPlan;
  mPoints: IAtlasReturnPoints;
begin
  mPlan := TAtlasToolbarPlanProvider.Create;
  mPoints := TAtlasReturnPointsProvider.Create;
  TAtlasIdeEditorToolbar.Install(AHooks, mPlan, mPoints);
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
      TAtlasIdeEditorToolbar.GotoInterface;
    end;
  Result.GotoImplementation :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GotoImplementation;
    end;
  Result.GotoUses :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GotoUses;
    end;
  Result.GotoInitialization :=
    procedure
    begin
      TAtlasIdeEditorToolbar.GotoInitialization;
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
  Result := TAtlasToolbarCustomizer.Customize(ALayout);
end;

end.
