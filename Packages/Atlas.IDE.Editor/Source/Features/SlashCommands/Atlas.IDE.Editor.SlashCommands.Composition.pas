/// <summary>Setzt das Feature Schnellbefehle zusammen: Dienste ins Hosting, Ereignis an die Shell.</summary>
/// <remarks>Das Ereignis ruft der Notifier der Editorbefehle nach jeder Änderung im Editor.</remarks>
unit Atlas.IDE.Editor.SlashCommands.Composition;

interface

uses
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.SlashCommands.Contract,
  Atlas.IDE.Editor.SlashCommands.Hosting.Commands;

type
  /// <summary>Zusammensetzung des Features Schnellbefehle.</summary>
  TAtlasSlashCommandsComposition = record
  private class var
    FCommands: TAtlasIdeSlashCommands;
  public
    /// <summary>Schnellbefehle anlegen: AView gibt Sitzung und Meldungszeile, AEdits übernimmt die Änderungen,
    /// APlaceholders startet den Platzhalter-Modus für ///-Gerüste.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
      const APlaceholders: TAtlasSlashPlaceholdersProc); static;
    /// <summary>Gibt die Schnellbefehle wieder frei; wartet eine laufende Anfrage ab.</summary>
    class procedure Uninstall; static;
    /// <summary>Ereignis für den Notifier; ohne Install tut es nichts.</summary>
    class function Actions: TAtlasSlashCommandActions; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasSlashCommandsComposition }

class procedure TAtlasSlashCommandsComposition.Install(const AView: TAtlasEditorCommandView;
  const AEdits: IAtlasCodeEdits; const APlaceholders: TAtlasSlashPlaceholdersProc);
begin
  if FCommands = nil then
  begin
    FCommands := TAtlasIdeSlashCommands.Create(AView, AEdits, APlaceholders);
  end;
end;

class procedure TAtlasSlashCommandsComposition.Uninstall;
begin
  FreeAndNil(FCommands);
end;

class function TAtlasSlashCommandsComposition.Actions: TAtlasSlashCommandActions;
begin
  Result := Default(TAtlasSlashCommandActions);
  Result.EditorModified :=
    procedure(AView: IInterface)
    begin
      if FCommands <> nil then
      begin
        FCommands.ViewModified(AView);
      end;
    end;
end;

end.
