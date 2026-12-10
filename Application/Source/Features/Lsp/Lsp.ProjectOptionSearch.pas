unit Lsp.ProjectOptionSearch;

// Befehl atlas.server.projectOptionSearch (#792): Suche über alle Projektoptionen. Das Plugin zeigt die Treffer im
// Fenster „Optionen suchen“ und öffnet von dort die Projektoptionen der IDE auf der passenden Seite. Gesucht wird
// nach Anzeigename (deutsch und englisch), Compilerschalter („$R“, „-$Q“) und Wert; die Logik liegt in
// Atlas.Common.Projects.OptionSearch, der Katalog in Atlas.Common.Projects.OptionCatalog. Argument:
//   [{"projects": [Pfad oder URI, …], "query": "range", "withBase": Boolean, "bds": "23.0", "limit": 100}]
// bds fehlt: Die Version der Delphi-Installation folgt aus der ProjectVersion des ersten Projekts. Antwort:
//   { columns: [{ project, config, platform, caption, base }], bds, total,
//     hits: [{ name, known, display, otherDisplay, page, pageLeaf: [Sprache, andere], pageGroup: [Sprache, andere],
//              kind, switch, longSwitch, match, differs, set,
//              cells: [{ present, value, origin, differs, onlyHere: [Eintrag] }] }] }
// total ist die Zahl aller Treffer, hits die ersten limit (Vorgabe 100). Ohne Eintrag im Katalog sind page, pageLeaf,
// pageGroup, kind, switch und longSwitch leer; display ist dann der Name der Eigenschaft.

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.ProjectOptions;

type
  TLspProjectOptionSearch = class
  public const
    cCommand = 'atlas.server.projectOptionSearch';
    cDefaultLimit = 100;
  public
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
  Atlas.Common.Projects.OptionCatalog,
  Atlas.Common.Projects.OptionSearch;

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

/// <summary>["Text in der Sprache des Servers", "Text in der anderen"].</summary>
function BothLanguages(const AText: TAtlasText): TJSONArray;
begin
  Result := TJsonBuild.Strings([AText.Text, AText.TextIn(OtherLanguage)]);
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
    mCells.AddElement(TLspProjectOptions.CellJson(mCell));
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
  mProjects := TLspProjectOptions.ProjectsOf(AArguments, mOptions);
  mTable := TProjectOptions.Table(TLspProjectOptions.Infos(mProjects, TJsonRead.Flag(mOptions, 'withBase'),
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
  Result.AddPair('columns', TLspProjectOptions.ColumnsJson(mTable.Columns));
  Result.AddPair('bds', mBds);
  Result.AddPair('total', TJSONNumber.Create(Length(mHits)));
  Result.AddPair('hits', mShown);
end;

end.
