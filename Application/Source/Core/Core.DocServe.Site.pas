/// <summary>Adressen des Doku-Servers (--doc-serve): gleicht vor jeder Anfrage den Index ab und liefert die
/// Seiten.</summary>
/// <remarks>
/// Host-Rolle Core: Adressen des Doku-Servers (--doc-serve, #2429). Vor jeder Anfrage gleicht Refresh den Index mit den
/// Dateien ab; hat sich etwas geändert, baut die Seite das Doku-Modell neu. Alle Anfragen kommen aus dem einen Thread
/// des HTTP-Servers.
///   /                     Übersicht mit Abdeckung
///   /doc/&lt;Unit&gt;           Unit
///   /doc/&lt;Unit&gt;/&lt;Typ&gt;[/&lt;Mitglied&gt;]  Typ, Mitglied oder freie Routine
///   /search?q=&lt;Text&gt;      Suche über Namen und Kurzdoku
/// Der Baum links gruppiert nach Projekten wie das Doku-Fenster (Source.Projects, #3701); "?p=&lt;Projekt&gt;" öffnet
/// eines.</remarks>
unit Core.DocServe.Site;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Http.Messages,
  Atlas.Common.Http.Server,
  Atlas.Common.DocBrowser.Model,
  Core.DocBrowser.Projects;

type
  TDocServeSource = record
    /// <summary>Name des Projekts für Titel und Übersicht.</summary>
    Title: string;
    /// <summary>Neues Doku-Modell zum aktuellen Index; die Seite gibt es frei.</summary>
    NewBrowser: TFunc<TDocBrowser>;
    /// <summary>Übernimmt Dateiänderungen in den Index; True, wenn sich etwas geändert hat.</summary>
    Refresh: TFunc<Boolean>;
    /// <summary>Projekte des Arbeitsbereichs mit ihren Dateien für den Baum nach Projekten; nil = flacher Baum.
    /// </summary>
    Projects: TFunc<TArray<TDocTreeProject>>;
  end;

  TDocServeSite = class
  public const
    cSearchLimit = 100;
  private
    FSource: TDocServeSource;
    FBrowser: TDocBrowser;
    FTree: TJSONObject;
    FScope: string;
    FCurrentUnit: string;
    FOpenProject: string;
    /// <summary>Baut Baum und Doku-Modell neu, wenn sich Dateien geändert haben oder es sie noch nicht gibt.</summary>
    procedure EnsureModel;
    /// <summary>HTML-Antwort mit Status AStatus: Seite mit Titel ATitle, Inhalt ABody und Suchtext AQuery im
    /// Rahmen.</summary>
    function Respond(AStatus: Integer; const ATitle, ABody, AQuery: string): THttpResponse;
    /// <summary>Seite zu Unit bzw. Symbol aus der Adresse APath.</summary>
    function DocPage(const APath: string): THttpResponse;
    /// <summary>Seite mit den Suchtreffern zu AQuery.</summary>
    function SearchPage(const AQuery: string): THttpResponse;
  public
    /// <summary>Seiten zur Quelle ASource.</summary>
    constructor Create(const ASource: TDocServeSource);
    destructor Destroy; override;
    /// <summary>Antwort auf ARequest (HTML).</summary>
    function Handle(const ARequest: THttpRequest): THttpResponse;
    /// <summary>Handle als Handler für THttpServer.</summary>
    function Handler: THttpHandler;
  end;

implementation

uses
  Core.DocServe.Pages;

const
  cDocPrefix = '/doc/';

constructor TDocServeSite.Create(const ASource: TDocServeSource);
begin
  inherited Create;
  FSource := ASource;
end;

destructor TDocServeSite.Destroy;
begin
  FTree.Free;
  FBrowser.Free;
  inherited;
end;

function TDocServeSite.Handler: THttpHandler;
begin
  Result :=
    function(const ARequest: THttpRequest): THttpResponse
    begin
      Result := Handle(ARequest);
    end;
end;

procedure TDocServeSite.EnsureModel;
var
  mProjects: TArray<TDocTreeProject>;
  mScope: string;
begin
  if Assigned(FSource.Refresh) and FSource.Refresh() then
  begin
    FreeAndNil(FTree);
    FreeAndNil(FBrowser);
  end;
  if FBrowser = nil then
  begin
    FBrowser := FSource.NewBrowser();
    FreeAndNil(FTree);
  end;
  // Projektwechsel ändert nur die Gruppen, nicht das Doku-Modell: Baum neu mit den neuen Projekten.
  mProjects := nil;
  mScope := '';
  if Assigned(FSource.Projects) then
  begin
    mProjects := FSource.Projects();
    mScope := TDocTreeProjects.Scope(mProjects);
  end;
  if (FTree = nil) or (mScope <> FScope) then
  begin
    FreeAndNil(FTree);
    FTree := FBrowser.Tree;
    FScope := mScope;
    if Assigned(FSource.Projects) then
    begin
      TDocTreeProjects.AddTo(FTree, mProjects);
    end;
  end;
end;

function TDocServeSite.Respond(AStatus: Integer; const ATitle, ABody, AQuery: string): THttpResponse;
begin
  Result := THttpResponse.Text(AStatus, 'text/html', TDocServePages.Page(ATitle, FSource.Title, FTree, ABody,
    AQuery, FCurrentUnit, FOpenProject));
end;

function TDocServeSite.DocPage(const APath: string): THttpResponse;
var
  mParts: TArray<string>;
  mUnit, mSymbol: string;
  mPage: TJSONObject;
begin
  mParts := Copy(APath, Length(cDocPrefix) + 1, MaxInt).Split(['/']);
  mUnit := '';
  if Length(mParts) > 0 then
  begin
    mUnit := mParts[0];
  end;
  mSymbol := string.Join('.', Copy(mParts, 1, MaxInt));
  FCurrentUnit := mUnit;
  if mSymbol = '' then
  begin
    mPage := FBrowser.UnitPage(mUnit);
  end
  else
  begin
    mPage := FBrowser.SymbolPage(mUnit, mSymbol);
  end;
  if mPage = nil then
  begin
    Exit(Respond(404, '404', TDocServePages.NotFoundBody(APath), ''));
  end;
  try
    if mSymbol = '' then
    begin
      Result := Respond(200, mUnit, TDocServePages.UnitBody(mPage), '');
    end
    else
    begin
      Result := Respond(200, mSymbol, TDocServePages.SymbolBody(mPage), '');
    end;
  finally
    mPage.Free;
  end;
end;

function TDocServeSite.SearchPage(const AQuery: string): THttpResponse;
var
  mResults: TJSONObject;
begin
  mResults := FBrowser.Search(AQuery, cSearchLimit);
  try
    Result := Respond(200, AQuery, TDocServePages.SearchBody(AQuery, mResults), AQuery);
  finally
    mResults.Free;
  end;
end;

function TDocServeSite.Handle(const ARequest: THttpRequest): THttpResponse;
begin
  EnsureModel;
  FCurrentUnit := '';
  FOpenProject := ARequest.QueryValue('p');
  if ARequest.Path = '/' then
  begin
    Result := Respond(200, FSource.Title, TDocServePages.IndexBody(FSource.Title, FTree, FOpenProject), '');
  end
  else if ARequest.Path = '/search' then
  begin
    Result := SearchPage(Trim(ARequest.QueryValue('q')));
  end
  else if ARequest.Path.StartsWith(cDocPrefix) then
  begin
    Result := DocPage(ARequest.Path);
  end
  else
  begin
    Result := Respond(404, '404', TDocServePages.NotFoundBody(ARequest.Path), '');
  end;
end;

end.
