/// <summary>Setzt das Feature Formatieren zusammen: Protokollzeilen und Dienste ins Hosting, Befehl an die Shell.
/// </summary>
/// <remarks>Den Befehl setzt die Shell für Menü, Tasten und Befehlspalette des Moduls.</remarks>
unit Atlas.IDE.Editor.Formatting.Composition;

interface

uses
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Formatting.Contract,
  Atlas.IDE.Editor.Formatting.Hosting.Commands;

type
  /// <summary>Zusammensetzung des Features Formatieren.</summary>
  TAtlasFormattingComposition = record
  private class var
    FCommand: TAtlasIdeFormatCommand;
  public
    /// <summary>Befehl anlegen: AView gibt Sitzung, Meldungszeile und obere Ansicht, AEdits übernimmt die
    /// Änderungen.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits); static;
    /// <summary>Gibt den Befehl wieder frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehl für Menü, Tasten und Palette; ohne Install tut er nichts.</summary>
    class function Actions: TAtlasFormattingActions; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Formatting.Providers.Log;

{ TAtlasFormattingComposition }

class procedure TAtlasFormattingComposition.Install(const AView: TAtlasEditorCommandView;
  const AEdits: IAtlasCodeEdits);
begin
  if FCommand = nil then
  begin
    FCommand := TAtlasIdeFormatCommand.Create(AView, AEdits, TAtlasFormatLogProvider.New);
  end;
end;

class procedure TAtlasFormattingComposition.Uninstall;
begin
  FreeAndNil(FCommand);
end;

class function TAtlasFormattingComposition.Actions: TAtlasFormattingActions;
begin
  Result := Default(TAtlasFormattingActions);
  Result.FormatCode :=
    procedure
    begin
      if FCommand <> nil then
      begin
        FCommand.Run;
      end;
    end;
end;

end.
