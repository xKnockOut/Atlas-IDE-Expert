/// <summary>Setzt das Feature Ausblenden zusammen: Teamdatei ins Hosting, Befehle an Menü, Tasten und
/// Elemente.</summary>
/// <remarks>Die Shell reicht die Befehle (TAtlasHideActions) an Menü, Tasten und IAtlasElementHiding.</remarks>
unit Atlas.IDE.Editor.Hide.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Hide.Hosting.Service;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasHideComposition = record
  private class var
    FHide: TAtlasIdeHide;
  public
    /// <summary>Startet das Ausblenden; AShowSetting öffnet eine Einstellung auf der Optionsseite, AElements kennt
    /// die gezeichneten Elemente, AProject ist die Teamdatei des aktiven Projekts.</summary>
    class procedure Start(const AShowSetting: TProc<string>; const AElements: IAtlasEditorElements;
      const AProject: TAtlasHideProjectFile); static;
    /// <summary>Beendet das Ausblenden und gibt Menü und Hinweis frei.</summary>
    class procedure Stop; static;
    /// <summary>Befehle des Hostings; ohne Start tun sie nichts bzw. liefern False.</summary>
    class function Actions: TAtlasHideActions; static;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Editor.Hide.Providers.TeamFile;

{ TAtlasHideComposition }

class procedure TAtlasHideComposition.Start(const AShowSetting: TProc<string>;
  const AElements: IAtlasEditorElements; const AProject: TAtlasHideProjectFile);
var
  mTeamFile: IAtlasHideTeamFile;
begin
  if FHide = nil then
  begin
    mTeamFile := TAtlasHideTeamFileProvider.Create(AProject);
    FHide := TAtlasIdeHide.Create(mTeamFile, AElements, AShowSetting);
  end;
end;

class procedure TAtlasHideComposition.Stop;
begin
  FreeAndNil(FHide);
end;

class function TAtlasHideComposition.Actions: TAtlasHideActions;
begin
  Result := Default(TAtlasHideActions);
  Result.ShowForCaret :=
    function: Boolean
    begin
      Result := (FHide <> nil) and FHide.ShowForCaret;
    end;
  Result.ShowForCommand :=
    procedure
    begin
      if FHide <> nil then
      begin
        FHide.ShowForCommand;
      end;
    end;
  Result.HideSetting :=
    function(AKey: string; APoint: TPoint): Boolean
    begin
      Result := (FHide <> nil) and FHide.HideSetting(AKey, APoint);
    end;
end;

end.
