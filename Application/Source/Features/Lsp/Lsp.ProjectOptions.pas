/// <summary>Befehl atlas.server.projectOptions (#525): die Optionen einer oder mehrerer Projektdateien nebeneinander,
/// eine Spalte je Konfiguration und Plattform.</summary>
/// <remarks>
/// Befehl atlas.server.projectOptions (#525): die Optionen einer oder mehrerer Projektdateien (.dproj) nebeneinander,
/// eine Spalte je Konfiguration und Plattform. Das Plugin zeigt die Tabelle im Fenster „Projektoptionen“; es liest
/// die Dateien nicht selbst. Argument: [{"projects": [Pfad oder URI, …], "withBase": Boolean}] (withBase fügt die
/// Spalte „Basis“ je Projekt hinzu). Antwort:
///   { columns: [{ project, config, platform, caption, base }],
///     rows: [{ name, group, list, differs,
///              cells: [{ present, value, origin, differs, onlyHere: [Eintrag] }] }] }
/// group: compiler, linker, searchPaths, defines, output, versionInfo, other. Die Logik liegt in
/// Atlas.Common.Projects.Options.</remarks>
unit Lsp.ProjectOptions;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.Contract,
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
    /// <summary>Die Spalten als JSON-Array; der Aufrufer übernimmt das Objekt.</summary>
    class function ColumnsJson(const AColumns: TArray<TProjectOptionColumn>): TJSONArray; static;
    /// <summary>Eine Zelle als JSON; der Aufrufer übernimmt das Objekt.</summary>
    class function CellJson(const ACell: TProjectOptionCell): TJSONObject; static;
    /// <summary>Die Projekte aus dem ersten Argument ("projects"); AOptions ist dieses Objekt (nil ohne). EJsonRpcError
    /// ohne Projekt. Gemeinsam mit der Suche in den Optionen (#792).</summary>
    class function ProjectsOf(const AArguments: TJSONArray; out AOptions: TJSONObject): TArray<string>; static;
    /// <summary>Infos aller Projektdateien in AProjects (mit AWithBase je Projekt die Basisebene dazu); EJsonRpcError,
    /// wenn eine fehlt oder nicht lesbar ist. Gemeinsam mit der Suche in den Optionen (#792).</summary>
    class function Infos(const AProjects: TArray<string>; AWithBase: Boolean;
      const AReadText: TLspProjectTextReader): TArray<TProjectInfo>; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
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

function RowJson(const ARow: TProjectOptionRow): TJSONObject;
var
  mCells: TJSONArray;
  mCell: TProjectOptionCell;
begin
  mCells := TJSONArray.Create;
  for mCell in ARow.Cells do
  begin
    mCells.AddElement(TLspProjectOptions.CellJson(mCell));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('name', ARow.Name);
  Result.AddPair('group', TLspProjectOptions.GroupName(ARow.Group));
  Result.AddPair('list', TJSONBool.Create(ARow.IsList));
  Result.AddPair('differs', TJSONBool.Create(ARow.Differs));
  Result.AddPair('cells', mCells);
end;

{ TLspProjectOptions }

class function TLspProjectOptions.Infos(const AProjects: TArray<string>; AWithBase: Boolean;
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
        Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
      end;
    end;
  end;
end;

class function TLspProjectOptions.GroupName(AGroup: TProjectOptionGroup): string;
begin
  Result := cGroupNames[AGroup];
end;

class function TLspProjectOptions.ColumnsJson(const AColumns: TArray<TProjectOptionColumn>): TJSONArray;
var
  mColumn: TProjectOptionColumn;
begin
  Result := TJSONArray.Create;
  for mColumn in AColumns do
  begin
    Result.AddElement(ColumnJson(mColumn));
  end;
end;

class function TLspProjectOptions.CellJson(const ACell: TProjectOptionCell): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('present', TJSONBool.Create(ACell.Present));
  Result.AddPair('value', ACell.Value);
  Result.AddPair('origin', ACell.Origin);
  Result.AddPair('differs', TJSONBool.Create(ACell.Differs));
  Result.AddPair('onlyHere', TJsonBuild.Strings(ACell.OnlyHere));
end;

class function TLspProjectOptions.ToJson(const ATable: TProjectOptionsTable): TJSONObject;
var
  mRows: TJSONArray;
  mRow: TProjectOptionRow;
begin
  mRows := TJSONArray.Create;
  for mRow in ATable.Rows do
  begin
    mRows.AddElement(RowJson(mRow));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('columns', ColumnsJson(ATable.Columns));
  Result.AddPair('rows', mRows);
end;

class function TLspProjectOptions.ProjectsOf(const AArguments: TJSONArray; out AOptions: TJSONObject): TArray<string>;
begin
  AOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    AOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  Result := TJsonRead.Strings(AOptions, 'projects');
  if Length(Result) = 0 then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspProjectOptionsText.NoProject].Text);
  end;
end;

class function TLspProjectOptions.Run(const AArguments: TJSONArray;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mProjects: TArray<string>;
begin
  mProjects := ProjectsOf(AArguments, mOptions);
  Result := ToJson(TProjectOptions.Table(Infos(mProjects, TJsonRead.Flag(mOptions, 'withBase'), AReadText)));
end;

initialization
  TAtlasTextTables.Add('Lsp.ProjectOptions', cTexts);

end.
