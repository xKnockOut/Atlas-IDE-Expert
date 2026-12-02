unit Atlas.IDE.Editor.Hide.Composition;

// Setzt das Feature Ausblenden zusammen: Die Teamdatei (Providers) geht ins Hosting, die Befehle des Hostings
// gehen als TAtlasHideActions an Menü, Tasten und IAtlasElementHiding.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Hide.TeamFile;

type
  TAtlasHideComposition = record
  public
    /// <summary>Startet das Ausblenden; AShowSetting öffnet eine Einstellung auf der Optionsseite, AElements kennt
    /// die gezeichneten Elemente, AProject ist die Teamdatei des aktiven Projekts.</summary>
    class procedure Start(const AShowSetting: TProc<string>; const AElements: IAtlasEditorElements;
      const AProject: TAtlasHideProjectFile); static;
    class procedure Stop; static;
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasHideActions; static;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Editor.Hide.Providers.TeamFile,
  Atlas.IDE.Editor.Hide.Hosting.Service;

{ TAtlasHideComposition }

class procedure TAtlasHideComposition.Start(const AShowSetting: TProc<string>;
  const AElements: IAtlasEditorElements; const AProject: TAtlasHideProjectFile);
var
  mTeamFile: IAtlasHideTeamFile;
begin
  mTeamFile := TAtlasHideTeamFileProvider.Create(AProject);
  TAtlasIdeHide.Start(mTeamFile, AElements);
  TAtlasIdeHide.OnShowSetting := AShowSetting;
end;

class procedure TAtlasHideComposition.Stop;
begin
  TAtlasIdeHide.OnShowSetting := nil;
  TAtlasIdeHide.Stop;
end;

class function TAtlasHideComposition.Actions: TAtlasHideActions;
begin
  Result := Default(TAtlasHideActions);
  Result.ShowForCaret :=
    function: Boolean
    begin
      Result := TAtlasIdeHide.ShowForCaret;
    end;
  Result.ShowForCommand :=
    procedure
    begin
      TAtlasIdeHide.ShowForCommand;
    end;
  Result.HideSetting :=
    function(AKey: string; APoint: TPoint): Boolean
    begin
      Result := TAtlasIdeHide.HideSetting(AKey, APoint);
    end;
end;

end.
