/// <summary>Liest die Client-Befehle der Code-Aktionen samt Argumenten.</summary>
/// <remarks>
/// Client-Befehle (#399) ohne Umbaudialog: atlas.copyText, atlas.openFile, atlas.goToPosition (#915),
/// atlas.showSignatureHelp (#1007), atlas.showUnitRelations (#896) und atlas.splitUnit (#2154). Ohne vollständige
/// Argumente bleibt der Befehl ein Client-Befehl, tut aber nichts.</remarks>
unit Atlas.IDE.Editor.CodeActions.Internals.ClientCommand;

interface

uses
  Atlas.IDE.Editor.CodeActions.Contract;

type
  /// <summary>Leser der Client-Befehle.</summary>
  TAtlasClientCommandReader = record
  public
    /// <summary>Befehl ACommand mit den Argumenten AArgumentsJson (JSON-Array); Kind = None, wenn es keiner dieser
    /// Befehle ist.</summary>
    class function Read(const ACommand, AArgumentsJson: string): TAtlasClientCommand; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Uris;

const
  cCommands: array[TAtlasClientCommandKind] of string = ('', 'atlas.copyText', 'atlas.openFile', 'atlas.goToPosition',
    'atlas.showSignatureHelp', 'atlas.showUnitRelations', 'atlas.splitUnit');

/// <summary>Art des Befehls ACommand; None ohne.</summary>
function KindOf(const ACommand: string): TAtlasClientCommandKind;
var
  mKind: TAtlasClientCommandKind;
begin
  Result := TAtlasClientCommandKind.None;
  for mKind := Succ(Low(TAtlasClientCommandKind)) to High(TAtlasClientCommandKind) do
  begin
    if ACommand = cCommands[mKind] then
    begin
      Exit(mKind);
    end;
  end;
end;

/// <summary>Argumente aus AList nach ACommand; Complete bleibt False, wenn welche fehlen.</summary>
procedure ReadArguments(AList: TJSONArray; var ACommand: TAtlasClientCommand);
begin
  case ACommand.Kind of
    TAtlasClientCommandKind.CopyText:
      begin
        ACommand.Complete := (AList.Count > 0) and (AList.Items[0] is TJSONString);
        if ACommand.Complete then
        begin
          ACommand.Text := AList.Items[0].Value;
        end;
      end;
    TAtlasClientCommandKind.OpenFile:
      begin
        ACommand.Complete := AList.Count > 0;
        if ACommand.Complete then
        begin
          ACommand.Text := TLspUris.ToPath(AList.Items[0].Value);
        end;
      end;
    TAtlasClientCommandKind.GoToPosition, TAtlasClientCommandKind.SignatureHelp:
      begin
        ACommand.Complete := AList.Count > 1;
        if ACommand.Complete then
        begin
          ACommand.Line := StrToIntDef(AList.Items[0].Value, 0);
          ACommand.Character := StrToIntDef(AList.Items[1].Value, 0);
        end;
      end;
    TAtlasClientCommandKind.None, TAtlasClientCommandKind.UnitRelations, TAtlasClientCommandKind.SplitUnit:
      // Haben keine Argumente; Read liest für sie keine.
      ACommand.Complete := False;
  end;
end;

{ TAtlasClientCommandReader }

class function TAtlasClientCommandReader.Read(const ACommand, AArgumentsJson: string): TAtlasClientCommand;
var
  mValue: TJSONValue;
begin
  Result := Default(TAtlasClientCommand);
  Result.Kind := KindOf(ACommand);
  // Ohne Argumente: Unit-Beziehungen und „Unit aufteilen“ gelten der Unit im Editor.
  Result.Complete := Result.Kind in [TAtlasClientCommandKind.UnitRelations, TAtlasClientCommandKind.SplitUnit];
  if Result.Complete or (Result.Kind = TAtlasClientCommandKind.None) then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    if mValue is TJSONArray then
    begin
      ReadArguments(TJSONArray(mValue), Result);
    end;
  finally
    mValue.Free;
  end;
end;

end.
