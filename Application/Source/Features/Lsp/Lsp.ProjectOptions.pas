unit Lsp.ProjectOptions;

// Befehl atlas.server.projectOptions (#525): die Optionen einer oder mehrerer Projektdateien (.dproj) nebeneinander,
// eine Spalte je Konfiguration und Plattform. Das Plugin zeigt die Tabelle im Fenster „Projektoptionen“; es liest
// die Dateien nicht selbst. Argument: [{"projects": [Pfad oder URI, …], "withBase": Boolean}] (withBase fügt die
// Spalte „Basis“ je Projekt hinzu). Antwort:
//   { columns: [{ project, config, platform, caption, base }],
//     rows: [{ name, group, list, differs,
//              cells: [{ present, value, origin, differs, onlyHere: [Eintrag] }] }] }
// group: compiler, linker, searchPaths, defines, output, versionInfo, other. Die Logik liegt in
// Atlas.Common.Projects.Options.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.Options;

type
  /// <summary>Text von AFileName; False, wenn die Datei nicht lesbar ist.</summary>
  TLspProjectTextReader = reference to function(const AFileName: string; out AText: string): Boolean;

  TLspProjectOptions = class
  public const
    cCommand = 'atlas.server.projectOptions';
  public
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlenden Dateien oder ungültigem XML. Der
    /// Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AReadText: TLspProjectTextReader): TJSONObject; static;
    /// <summary>Die Tabelle als JSON; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const ATable: TProjectOptionsTable): TJSONObject; static;
    /// <summary>Kennung der Gruppe im JSON.</summary>
    class function GroupName(AGroup: TProjectOptionGroup): string; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspProjectOptionsText = (NoProject, NotReadable);

const
  cTexts: array[TLspProjectOptionsText] of TAtlasText = (
    (De: 'Es wurde keine Projektdatei angegeben.'; En: 'No project file was given.'),
    (De: 'Die Projektdatei %s ist nicht lesbar.'; En: 'The project file %s cannot be read.'));

{$SCOPEDENUMS OFF}

const
  cGroupNames: array[TProjectOptionGroup] of string = ('compiler', 'linker', 'searchPaths', 'defines', 'output',
    'versionInfo', 'other');

function ColumnJson(const AColumn: TProjectOptionColumn): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AColumn.Project);
  Result.AddPair('config', AColumn.Config);
  Result.AddPair('platform', AColumn.Platform);
  Result.AddPair('caption', AColumn.Caption);
  Result.AddPair('base', TJSONBool.Create(AColumn.IsBase));
end;

function CellJson(const ACell: TProjectOptionCell): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('present', TJSONBool.Create(ACell.Present));
  Result.AddPair('value', ACell.Value);
  Result.AddPair('origin', ACell.Origin);
  Result.AddPair('differs', TJSONBool.Create(ACell.Differs));
  Result.AddPair('onlyHere', TJsonBuild.Strings(ACell.OnlyHere));
end;

function RowJson(const ARow: TProjectOptionRow): TJSONObject;
var
  mCells: TJSONArray;
  mCell: TProjectOptionCell;
begin
  mCells := TJSONArray.Create;
  for mCell in ARow.Cells do
  begin
    mCells.AddElement(CellJson(mCell));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('name', ARow.Name);
  Result.AddPair('group', TLspProjectOptions.GroupName(ARow.Group));
  Result.AddPair('list', TJSONBool.Create(ARow.IsList));
  Result.AddPair('differs', TJSONBool.Create(ARow.Differs));
  Result.AddPair('cells', mCells);
end;

/// <summary>Infos aller Projektdateien in AProjects; EJsonRpcError, wenn eine fehlt oder nicht lesbar ist.</summary>
function ReadInfos(const AProjects: TArray<string>; AWithBase: Boolean;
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
        cTexts[TLspProjectOptionsText.NotReadable].Fmt([mFileName]));
    end;
    try
      Result := Result + TProjectOptions.ReadAll(mFileName, mText, AWithBase);
    except
      on E: EProjectError do
      begin
        raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message);
      end;
    end;
  end;
end;

{ TLspProjectOptions }

class function TLspProjectOptions.GroupName(AGroup: TProjectOptionGroup): string;
begin
  Result := cGroupNames[AGroup];
end;

class function TLspProjectOptions.ToJson(const ATable: TProjectOptionsTable): TJSONObject;
var
  mColumns, mRows: TJSONArray;
  mColumn: TProjectOptionColumn;
  mRow: TProjectOptionRow;
begin
  mColumns := TJSONArray.Create;
  for mColumn in ATable.Columns do
  begin
    mColumns.AddElement(ColumnJson(mColumn));
  end;
  mRows := TJSONArray.Create;
  for mRow in ATable.Rows do
  begin
    mRows.AddElement(RowJson(mRow));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('columns', mColumns);
  Result.AddPair('rows', mRows);
end;

class function TLspProjectOptions.Run(const AArguments: TJSONArray;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mProjects: TArray<string>;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mProjects := TJsonRead.Strings(mOptions, 'projects');
  if Length(mProjects) = 0 then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspProjectOptionsText.NoProject].Text);
  end;
  Result := ToJson(TProjectOptions.Table(ReadInfos(mProjects, TJsonRead.Flag(mOptions, 'withBase'), AReadText)));
end;

initialization
  TAtlasTextTables.Add('Lsp.ProjectOptions', cTexts);

end.
