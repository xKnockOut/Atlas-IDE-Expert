/// <summary>Client-Befehle der Code-Aktionen für TAtlasIdeEditorCommands.RunCommand.</summary>
/// <remarks>
/// Client-Befehle der Code-Aktionen (#399) für TAtlasIdeEditorCommands.RunCommand
/// (Atlas.IDE.Editor.Shell.Commands.Editor, Beschreibung dort): atlas.copyText,
/// atlas.openFile, atlas.goToPosition (#915), atlas.showSignatureHelp (#1007),
/// atlas.showUnitRelations (#896), atlas.splitUnit (#2154, Dialog „Unit aufteilen“ des Moduls Analyse),
/// die Befehle der fehlenden Unit (#550) und
/// der Projektwarnung (#531) sowie die Umbaudialoge (Signatur ändern #100,
/// Klasse verschieben #103, Klasse herauslösen #2151, out-Parameter zum
/// Rückgabewert #2152, Typ ändern #2153 usw.), die den Server selbst fragen. Alle übrigen
/// Befehle gehen als workspace/executeCommand an den Server.</remarks>
unit Atlas.IDE.Editor.Shell.Commands.ClientCommands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

type
  /// <summary>Was ein Client-Befehl vom Editor braucht.</summary>
  TAtlasClientCommandHost = record
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Say: TProc<string>;
    SignatureHelp: TProc;
    UnitRelations: TProc;
    /// <summary>Dialog „Unit aufteilen“ (#2154).</summary>
    SplitUnit: TProc;
    /// <summary>Umbauten des Features Refactoring.</summary>
    Refactorings: IAtlasRefactoringCommands;
  end;

  /// <summary>Client-Befehle der Code-Aktionen.</summary>
  TAtlasClientCommands = record
  public
    /// <summary>ACommand ausführen, wenn es ein Client-Befehl ist; False für Befehle des Servers.</summary>
    class function TryRun(const ACommand, AArgumentsJson: string; const AHost: TAtlasClientCommandHost): Boolean;
      static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Vcl.Clipbrd,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Editor.Shell.Texts;

const
  cCopyTextCommand = 'atlas.copyText';
  cOpenFileCommand = 'atlas.openFile';
  cGoToPositionCommand = 'atlas.goToPosition';
  cShowSignatureHelpCommand = 'atlas.showSignatureHelp';
  cShowUnitRelationsCommand = 'atlas.showUnitRelations';
  /// <summary>Code-Aktion „Unit aufteilen …“ (#2154); das Fenster gehört dem Modul Analyse.</summary>
  cSplitUnitCommand = 'atlas.splitUnit';

/// <summary>Argumente als Liste; nil, wenn sie weniger als ACount Einträge hat. Der Aufrufer gibt sie frei.</summary>
function ArgumentList(const AArgumentsJson: string; ACount: Integer; out AValue: TJSONValue): TJSONArray;
begin
  AValue := TJSONObject.ParseJSONValue(AArgumentsJson);
  Result := nil;
  if (AValue is TJSONArray) and (TJSONArray(AValue).Count >= ACount) then
  begin
    Result := TJSONArray(AValue);
  end;
end;

/// <summary>atlas.copyText: das erste Argument in die Zwischenablage.</summary>
procedure CopyText(const AArgumentsJson: string; const AHost: TAtlasClientCommandHost);
var
  mValue: TJSONValue;
  mList: TJSONArray;
begin
  mList := ArgumentList(AArgumentsJson, 1, mValue);
  try
    if (mList <> nil) and (mList.Items[0] is TJSONString) then
    begin
      Clipboard.AsText := mList.Items[0].Value;
      AHost.Say(TAtlasEditorStrings.Text(TAtlasEditorTextId.EditorTextCopied));
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>atlas.openFile: Datei der URI im ersten Argument öffnen.</summary>
procedure OpenFile(const AArgumentsJson: string);
var
  mValue: TJSONValue;
  mList: TJSONArray;
begin
  mList := ArgumentList(AArgumentsJson, 1, mValue);
  try
    if mList <> nil then
    begin
      TAtlasIdeNavigation.GoToLocation(TLspSession.UriToPath(mList.Items[0].Value), 0, 0);
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>atlas.goToPosition: Zeile und Zeichen (0-basiert, als Text) im oberen Editor (#915); True, wenn
/// gesprungen.</summary>
function GoToPosition(const AArgumentsJson: string): Boolean;
var
  mValue: TJSONValue;
  mList: TJSONArray;
begin
  mList := ArgumentList(AArgumentsJson, 2, mValue);
  try
    Result := mList <> nil;
    if Result then
    begin
      TAtlasIdeNavigation.GoToPosition(StrToIntDef(mList.Items[0].Value, 0), StrToIntDef(mList.Items[1].Value, 0));
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Befehle ohne Server: Zwischenablage, Datei, Position, Parameter-Hint, Unit-Beziehungen, Unit aufteilen.
/// </summary>
function TryEditorCommand(const ACommand, AArgumentsJson: string; const AHost: TAtlasClientCommandHost): Boolean;
begin
  Result := True;
  if ACommand = cCopyTextCommand then
  begin
    CopyText(AArgumentsJson, AHost);
  end
  else if ACommand = cOpenFileCommand then
  begin
    OpenFile(AArgumentsJson);
  end
  else if ACommand = cGoToPositionCommand then
  begin
    GoToPosition(AArgumentsJson);
  end
  else if ACommand = cShowSignatureHelpCommand then
  begin
    // Wie atlas.goToPosition, danach der Parameter-Hint an der Stelle (#1007).
    if GoToPosition(AArgumentsJson) then
    begin
      TAtlasCalls.Call(AHost.SignatureHelp);
    end;
  end
  else if ACommand = cShowUnitRelationsCommand then
  begin
    // „Graph zeigen“ an einem Unit-Zyklus (#896).
    TAtlasCalls.Call(AHost.UnitRelations);
  end
  else if ACommand = cSplitUnitCommand then
  begin
    TAtlasCalls.Call(AHost.SplitUnit);
  end
  else
  begin
    Result := False;
  end;
end;

{ TAtlasClientCommands }

class function TAtlasClientCommands.TryRun(const ACommand, AArgumentsJson: string;
  const AHost: TAtlasClientCommandHost): Boolean;
begin
  Result := TryEditorCommand(ACommand, AArgumentsJson, AHost) or AHost.Refactorings.TryRun(ACommand, AArgumentsJson);
end;

end.
