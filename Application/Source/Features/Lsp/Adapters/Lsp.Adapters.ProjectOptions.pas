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
unit Lsp.Adapters.ProjectOptions;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects;

type
  TLspProjectOptions = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.projectOptions';
  private
    FReadText: TLspProjectTextReader;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Liest die Projektdateien über AReadText.</summary>
    constructor Create(const AReadText: TLspProjectTextReader);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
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
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.ProjectOptionsJson;

const
  cGroupNames: array[TProjectOptionGroup] of string = ('compiler', 'linker', 'searchPaths', 'defines', 'output',
    'versionInfo', 'other');

function RowJson(const ARow: TProjectOptionRow): TJSONObject;
var
  mCells: TJSONArray;
  mCell: TProjectOptionCell;
begin
  mCells := TJSONArray.Create;
  for mCell in ARow.Cells do
  begin
    mCells.AddElement(TProjectOptionsJson.CellJson(mCell));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('name', ARow.Name);
  Result.AddPair('group', TLspProjectOptions.GroupName(ARow.Group));
  Result.AddPair('list', TJSONBool.Create(ARow.IsList));
  Result.AddPair('differs', TJSONBool.Create(ARow.Differs));
  Result.AddPair('cells', mCells);
end;

{ TLspProjectOptions }

constructor TLspProjectOptions.Create(const AReadText: TLspProjectTextReader);
begin
  inherited Create;
  FReadText := AReadText;
end;

function TLspProjectOptions.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments, FReadText);
end;

procedure TLspProjectOptions.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspProjectOptions.GroupName(AGroup: TProjectOptionGroup): string;
begin
  Result := cGroupNames[AGroup];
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
  Result.AddPair('columns', TProjectOptionsJson.ColumnsJson(ATable.Columns));
  Result.AddPair('rows', mRows);
end;

class function TLspProjectOptions.Run(const AArguments: TJSONArray;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mProjects: TArray<string>;
begin
  mProjects := TProjectOptionsJson.ProjectsOf(AArguments, mOptions);
  Result := ToJson(TProjectOptions.Table(TProjectOptionsJson.Infos(mProjects, TJsonRead.Flag(mOptions, 'withBase'),
    AReadText)));
end;

end.
