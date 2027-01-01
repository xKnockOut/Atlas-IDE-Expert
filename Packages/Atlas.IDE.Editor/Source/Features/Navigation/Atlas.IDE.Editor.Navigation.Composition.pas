/// <summary>Setzt das Feature Sprünge zusammen: Rechnung und Dienste ins Hosting, Befehle an die Shell.</summary>
/// <remarks>Die Befehle setzt die Shell für Menü, Tasten und Befehlspalette des Moduls.</remarks>
unit Atlas.IDE.Editor.Navigation.Composition;

interface

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Navigation.Contract,
  Atlas.IDE.Editor.Navigation.Hosting.Commands,
  Atlas.IDE.Editor.Navigation.Hosting.QualifiedName;

type
  /// <summary>Zusammensetzung des Features Sprünge.</summary>
  TAtlasNavigationComposition = record
  private class var
    FCommands: TAtlasIdeNavigationCommands;
    FQualifiedName: TAtlasIdeQualifiedName;
  public
    /// <summary>Befehle anlegen: AView gibt Sitzung, Meldungszeile und obere Ansicht, AProblems die Befunde der
    /// Dateien, AStepWindow geht durch die Liste des sichtbaren Fensters „Atlas-Prüfung“.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView; const AProblems: IAtlasProblemStore;
      const AStepWindow: TFunc<Boolean, Boolean>); static;
    /// <summary>Gibt die Befehle wieder frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle für Menü, Tasten und Palette; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasNavigationActions; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Navigation.Providers.MatchJump;

{ TAtlasNavigationComposition }

class procedure TAtlasNavigationComposition.Install(const AView: TAtlasEditorCommandView;
  const AProblems: IAtlasProblemStore; const AStepWindow: TFunc<Boolean, Boolean>);
var
  mServices: TAtlasNavigationServices;
begin
  if FCommands = nil then
  begin
    mServices := Default(TAtlasNavigationServices);
    mServices.MatchJump := TAtlasMatchJumpProvider.Create;
    mServices.Problems := AProblems;
    mServices.StepWindow := AStepWindow;
    FCommands := TAtlasIdeNavigationCommands.Create(mServices, AView);
  end;
  if FQualifiedName = nil then
  begin
    FQualifiedName := TAtlasIdeQualifiedName.Create(AView);
  end;
end;

class procedure TAtlasNavigationComposition.Uninstall;
begin
  FreeAndNil(FQualifiedName);
  FreeAndNil(FCommands);
end;

class function TAtlasNavigationComposition.Actions: TAtlasNavigationActions;
begin
  Result := Default(TAtlasNavigationActions);
  Result.TypeDefinition :=
    procedure
    begin
      if FCommands <> nil then
      begin
        FCommands.GoToTypeDefinition;
      end;
    end;
  Result.ToggleMethod :=
    procedure
    begin
      if FCommands <> nil then
      begin
        FCommands.ToggleMethod;
      end;
    end;
  Result.TryToggleMethod :=
    function: Boolean
    begin
      Result := (FCommands <> nil) and TAtlasIdeNavigationCommands.TryToggleMethod;
    end;
  Result.JumpToMatch :=
    procedure(ASelect: Boolean)
    begin
      if FCommands <> nil then
      begin
        FCommands.JumpToMatch(ASelect);
      end;
    end;
  Result.StepProblem :=
    procedure(AForward: Boolean)
    begin
      if FCommands <> nil then
      begin
        FCommands.StepProblem(AForward);
      end;
    end;
  Result.CopyQualifiedName :=
    procedure(AWithParameters: Boolean)
    begin
      if FQualifiedName <> nil then
      begin
        FQualifiedName.CopyToClipboard(AWithParameters);
      end;
    end;
  Result.QualifiedNameHere :=
    function(out AName: string): Boolean
    begin
      AName := '';
      Result := (FQualifiedName <> nil) and FQualifiedName.Here(AName);
    end;
end;

end.
