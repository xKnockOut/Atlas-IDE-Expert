/// <summary>Projektoptionen als JSON und das Lesen der Projektdateien dazu, gemeinsam für Optionstabelle (#525) und
/// Suche über alle Optionen (#792).</summary>
unit Lsp.Internals.ProjectOptionsJson;

interface

uses
  System.JSON,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options,
  Lsp.Contract.Projects;

type
  TProjectOptionsJson = class
  public
    /// <summary>Eine Zelle als JSON; der Aufrufer übernimmt das Objekt.</summary>
    class function CellJson(const ACell: TProjectOptionCell): TJSONObject; static;
    /// <summary>Die Spalten als JSON-Array; der Aufrufer übernimmt das Objekt.</summary>
    class function ColumnsJson(const AColumns: TArray<TProjectOptionColumn>): TJSONArray; static;
    /// <summary>Die Projekte aus dem ersten Argument ("projects"); AOptions ist dieses Objekt (nil ohne). EJsonRpcError
    /// ohne Projekt.</summary>
    class function ProjectsOf(const AArguments: TJSONArray; out AOptions: TJSONObject): TArray<string>; static;
    /// <summary>Infos aller Projektdateien in AProjects (mit AWithBase je Projekt die Basisebene dazu); EJsonRpcError,
    /// wenn eine fehlt oder nicht lesbar ist.</summary>
    class function Infos(const AProjects: TArray<string>; AWithBase: Boolean;
      const AReadText: TLspProjectTextReader): TArray<TProjectInfo>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TProjectOptionsJsonText = (NoProject, NotReadable);

const
  cTexts: array[TProjectOptionsJsonText] of TAtlasText = (
    (De: 'Es wurde keine Projektdatei angegeben.'; En: 'No project file was given.'),
    (De: 'Die Projektdatei %s ist nicht lesbar.'; En: 'The project file %s cannot be read.'));

{$SCOPEDENUMS OFF}

function ColumnJson(const AColumn: TProjectOptionColumn): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AColumn.Project);
  Result.AddPair('config', AColumn.Config);
  Result.AddPair('platform', AColumn.Platform);
  Result.AddPair('caption', AColumn.Caption);
  Result.AddPair('base', TJSONBool.Create(AColumn.IsBase));
end;

{ TProjectOptionsJson }

class function TProjectOptionsJson.CellJson(const ACell: TProjectOptionCell): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('present', TJSONBool.Create(ACell.Present));
  Result.AddPair('value', ACell.Value);
  Result.AddPair('origin', ACell.Origin);
  Result.AddPair('differs', TJSONBool.Create(ACell.Differs));
  Result.AddPair('onlyHere', TJsonBuild.Strings(ACell.OnlyHere));
end;

class function TProjectOptionsJson.ColumnsJson(const AColumns: TArray<TProjectOptionColumn>): TJSONArray;
var
  mColumn: TProjectOptionColumn;
begin
  Result := TJSONArray.Create;
  for mColumn in AColumns do
  begin
    Result.AddElement(ColumnJson(mColumn));
  end;
end;

class function TProjectOptionsJson.ProjectsOf(const AArguments: TJSONArray; out AOptions: TJSONObject): TArray<string>;
begin
  AOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    AOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  Result := TJsonRead.Strings(AOptions, 'projects');
  if Length(Result) = 0 then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TProjectOptionsJsonText.NoProject].Text);
  end;
end;

class function TProjectOptionsJson.Infos(const AProjects: TArray<string>; AWithBase: Boolean;
  const AReadText: TLspProjectTextReader): TArray<TProjectInfo>;
var
  mProject, mFileName, mText: string;
begin
  Result := nil;
  for mProject in AProjects do
  begin
    mFileName := TDocumentUris.PathOrSelf(mProject);
    if not AReadText(mFileName, mText) then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
        cTexts[TProjectOptionsJsonText.NotReadable].Fmt([mFileName]));
    end;
    try
      Result := Result + TProjectOptions.ReadAll(mFileName, mText, AWithBase);
    except
      on E: EProjectError do
      begin
        Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
      end;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.ProjectOptionsJson', cTexts);

end.
