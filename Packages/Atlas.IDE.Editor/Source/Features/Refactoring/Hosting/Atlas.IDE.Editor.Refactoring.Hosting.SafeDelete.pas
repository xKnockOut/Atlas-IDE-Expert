/// <summary>Befehl „Sicher löschen“ am Symbol unter der Schreibmarke (#716).</summary>
/// <remarks>Den Ablauf mit Rückfrage und Vorschau kennt IAtlasRefactoringCommands. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.SafeDelete;

interface

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

type
  /// <summary>„Sicher löschen“ am oberen Editor.</summary>
  TAtlasIdeSafeDeleteCommand = class
  private
    FView: TAtlasEditorCommandView;
    FCommands: TFunc<IAtlasRefactoringCommands>;
  public
    /// <summary>AView: Sitzung, Meldungszeile und obere Ansicht; ACommands liefert die Umbauten nach dem heutigen
    /// Stand der Dienste.</summary>
    constructor Create(const AView: TAtlasEditorCommandView; const ACommands: TFunc<IAtlasRefactoringCommands>);
    /// <summary>„Sicher löschen“ für das Symbol am Cursor; ohne Server oder Editor nur die Meldung der
    /// Ansicht.</summary>
    procedure Run;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Lsp.Contract;

{ TAtlasIdeSafeDeleteCommand }

constructor TAtlasIdeSafeDeleteCommand.Create(const AView: TAtlasEditorCommandView;
  const ACommands: TFunc<IAtlasRefactoringCommands>);
begin
  inherited Create;
  FView := AView;
  FCommands := ACommands;
end;

procedure TAtlasIdeSafeDeleteCommand.Run;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
begin
  if not FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  FCommands().SafeDeleteAt(mFileName, mSelection.StartPos.Line, mSelection.StartPos.Character);
end;

end.
