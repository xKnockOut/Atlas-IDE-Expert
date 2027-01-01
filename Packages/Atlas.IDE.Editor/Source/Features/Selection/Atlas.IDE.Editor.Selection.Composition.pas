/// <summary>Setzt das Feature Auswahl zusammen: Rechnung ins Hosting, Befehle an die Shell.</summary>
/// <remarks>Die Befehle setzt die Shell für Menü, Tasten und Befehlspalette des Moduls.</remarks>
unit Atlas.IDE.Editor.Selection.Composition;

interface

uses
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Selection.Contract,
  Atlas.IDE.Editor.Selection.Hosting.Commands;

type
  /// <summary>Zusammensetzung des Features Auswahl.</summary>
  TAtlasSelectionComposition = record
  private class var
    FCommands: TAtlasIdeSelectionCommands;
  public
    /// <summary>Befehle anlegen; AView gibt ihnen Sitzung, Meldungszeile und obere Ansicht.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView); static;
    /// <summary>Gibt die Befehle wieder frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle für Menü, Tasten und Palette; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasSelectionActions; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Selection.Providers.Rules;

{ TAtlasSelectionComposition }

class procedure TAtlasSelectionComposition.Install(const AView: TAtlasEditorCommandView);
var
  mRules: IAtlasSelectionRules;
begin
  if FCommands = nil then
  begin
    mRules := TAtlasSelectionRulesProvider.Create;
    FCommands := TAtlasIdeSelectionCommands.Create(mRules, AView);
  end;
end;

class procedure TAtlasSelectionComposition.Uninstall;
begin
  FreeAndNil(FCommands);
end;

class function TAtlasSelectionComposition.Actions: TAtlasSelectionActions;
begin
  Result := Default(TAtlasSelectionActions);
  Result.Expand :=
    procedure
    begin
      if FCommands <> nil then
      begin
        FCommands.Expand;
      end;
    end;
  Result.Shrink :=
    procedure
    begin
      if FCommands <> nil then
      begin
        FCommands.Shrink;
      end;
    end;
  Result.TryFind :=
    function(ABackward: Boolean): Boolean
    begin
      Result := (FCommands <> nil) and FCommands.TryFind(ABackward);
    end;
end;

end.
