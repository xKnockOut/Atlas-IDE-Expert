/// <summary>Befehl atlas.server.projectOptionSearch (#792): Suche über alle Projektoptionen für das Fenster „Optionen
/// suchen“ des Plugins.</summary>
/// <remarks>
/// Das Plugin zeigt die Treffer im Fenster „Optionen suchen“ und öffnet von dort die Projektoptionen der IDE auf der
/// passenden Seite. Gesucht wird nach Anzeigename (deutsch und englisch), Compilerschalter („$R“, „-$Q“) und Wert; die
/// Logik liegt in Lsp.Internals.ProjectOptions.Search, der Katalog in Lsp.Internals.ProjectOptions.Catalog. Argument:
///   [{"projects": [Pfad oder URI, …], "query": "range", "withBase": Boolean, "bds": "23.0", "limit": 100}]
/// bds fehlt: Die Version der Delphi-Installation folgt aus der ProjectVersion des ersten Projekts. Antwort:
///   { columns: [{ project, config, platform, caption, base }], bds, total,
///     hits: [{ name, known, display, otherDisplay, page, pageLeaf: [Sprache, andere], pageGroup: [Sprache, andere],
///              kind, switch, longSwitch, match, differs, set,
///              cells: [{ present, value, origin, differs, onlyHere: [Eintrag] }] }] }
/// total ist die Zahl aller Treffer, hits die ersten limit (Vorgabe 100). Ohne Eintrag im Katalog sind page, pageLeaf,
/// pageGroup, kind, switch und longSwitch leer; display ist dann der Name der Eigenschaft.</remarks>
unit Lsp.Adapters.ProjectOptionSearch;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract.Projects,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspProjectOptionSearch = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.projectOptionSearch';
    cDefaultLimit = 100;
  private
    FReadText: TLspProjectTextReader;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Liest die Projektdateien über AReadText.</summary>
    constructor Create(const AReadText: TLspProjectTextReader);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError ohne Projekt, bei fehlenden Dateien oder ungültigem
    /// XML. Der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AReadText: TLspProjectTextReader): TJSONObject; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.DelphiVersions,
  Atlas.Common.Projects.Options,
  Lsp.Internals.ProjectOptions.Catalog,
  Lsp.Internals.ProjectOptions.Search,
  Lsp.Internals.ProjectOptionsJson;

const
  cMatchNames: array[TProjectOptionMatch] of string = ('listed', 'name', 'switch', 'value');

function OtherLanguage: TTextLanguage;
begin
  Result := TTextLanguage.German;
  if TAtlasLocale.Language = TTextLanguage.German then
  begin
    Result := TTextLanguage.English;
  end;
end;

/// <summary>„$R“ für „R“; '' ohne Schalter.</summary>
function SwitchText(const AName: string): string;
begin
  Result := '';
  if AName <> '' then
  begin
    Result := '$' + AName;
  end;
end;

procedure AddCatalogFields(const AHit: TProjectOptionHit; AJson: TJSONObject);
var
  mInfo: TProjectOptionInfo;
begin
  mInfo := AHit.Info;
  AJson.AddPair('display', mInfo.Display.Text);
  AJson.AddPair('otherDisplay', mInfo.DisplayIn(OtherLanguage));
  AJson.AddPair('page', TProjectOptionCatalog.PagePath(mInfo.Page, TAtlasLocale.Language));
  AJson.AddPair('pageLeaf', TJsonBuild.Strings([TProjectOptionCatalog.PageLeaf(mInfo.Page, TAtlasLocale.Language),
    TProjectOptionCatalog.PageLeaf(mInfo.Page, OtherLanguage)]));
  AJson.AddPair('pageGroup', TJsonBuild.Strings([TProjectOptionCatalog.PageGroup(mInfo.Page, TAtlasLocale.Language),
    TProjectOptionCatalog.PageGroup(mInfo.Page, OtherLanguage)]));
  AJson.AddPair('kind', TProjectOptionCatalog.KindName(mInfo.Kind));
  AJson.AddPair('switch', SwitchText(mInfo.Switch));
  AJson.AddPair('longSwitch', SwitchText(mInfo.LongSwitch));
end;

procedure AddUnknownFields(const AHit: TProjectOptionHit; AJson: TJSONObject);
begin
  AJson.AddPair('display', AHit.Name);
  AJson.AddPair('otherDisplay', '');
  AJson.AddPair('page', '');
  AJson.AddPair('pageLeaf', TJsonBuild.Strings(['', '']));
  AJson.AddPair('pageGroup', TJsonBuild.Strings(['', '']));
  AJson.AddPair('kind', '');
  AJson.AddPair('switch', '');
  AJson.AddPair('longSwitch', '');
end;

function HitJson(const AHit: TProjectOptionHit): TJSONObject;
var
  mCells: TJSONArray;
  mCell: TProjectOptionCell;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AHit.Name);
  Result.AddPair('known', TJSONBool.Create(AHit.Known));
  if AHit.Known then
  begin
    AddCatalogFields(AHit, Result);
  end
  else
  begin
    AddUnknownFields(AHit, Result);
  end;
  Result.AddPair('match', cMatchNames[AHit.Match]);
  Result.AddPair('differs', TJSONBool.Create(AHit.Differs));
  Result.AddPair('set', TJSONBool.Create(AHit.IsSet));
  mCells := TJSONArray.Create;
  for mCell in AHit.Cells do
  begin
    mCells.AddElement(TProjectOptionsJson.CellJson(mCell));
  end;
  Result.AddPair('cells', mCells);
end;

/// <summary>Hauptversion der Installation: das Argument bds, sonst aus der ProjectVersion der ersten Projektdatei.
/// </summary>
function BdsOf(const AOptions: TJSONObject; const AFirstProject: string;
  const AReadText: TLspProjectTextReader): string;
var
  mText: string;
begin
  Result := Trim(TJsonRead.Text(AOptions, 'bds'));
  if (Result = '') and AReadText(TDocumentUris.PathOrSelf(AFirstProject), mText) then
  begin
    Result := TDelphiVersions.BdsForProjectVersion(TDelphiVersions.ProjectVersionOf(mText));
  end;
end;

{ TLspProjectOptionSearch }

constructor TLspProjectOptionSearch.Create(const AReadText: TLspProjectTextReader);
begin
  inherited Create;
  FReadText := AReadText;
end;

function TLspProjectOptionSearch.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments, FReadText);
end;

procedure TLspProjectOptionSearch.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspProjectOptionSearch.Run(const AArguments: TJSONArray;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mProjects: TArray<string>;
  mBds: string;
  mHits: TProjectOptionHits;
  mShown: TJSONArray;
  mIndex, mLimit: Integer;
  mTable: TProjectOptionsTable;
begin
  mProjects := TProjectOptionsJson.ProjectsOf(AArguments, mOptions);
  mTable := TProjectOptions.Table(TProjectOptionsJson.Infos(mProjects, TJsonRead.Flag(mOptions, 'withBase'),
    AReadText));
  mBds := BdsOf(mOptions, mProjects[0], AReadText);
  mHits := TProjectOptionSearch.Find(mTable, TJsonRead.Text(mOptions, 'query'), TProjectOptionCatalog.BdsMajor(mBds));
  mLimit := TJsonRead.IntOr(mOptions, 'limit', cDefaultLimit);
  mShown := TJSONArray.Create;
  for mIndex := 0 to Min(mLimit, Length(mHits)) - 1 do
  begin
    mShown.AddElement(HitJson(mHits[mIndex]));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('columns', TProjectOptionsJson.ColumnsJson(mTable.Columns));
  Result.AddPair('bds', mBds);
  Result.AddPair('total', TJSONNumber.Create(Length(mHits)));
  Result.AddPair('hits', mShown);
end;

end.
