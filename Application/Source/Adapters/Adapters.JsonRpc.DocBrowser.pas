/// <summary>Anfragen des Doku-Browsers über das Doku-Modell der Projektdateien.</summary>
/// <remarks>
/// Host-Adapter der Anfragen des Doku-Browsers (IJsonRpcFeature, #2429) über das Doku-Modell (TDocBrowser):
/// - atlas/docTree {textDocument?}: Units mit Doku-Abdeckung, im Server im Hintergrund gerechnet
///   (Core.DocBrowser.Tree).
/// - atlas/docPage {unit, path?}: Seite der Unit, eines Typs ("TTyp"), Mitglieds ("TTyp.Name") oder einer Routine;
///   null, wenn es sie nicht gibt.
/// - atlas/docSearch {query, limit?}: Namen und Kurzdoku, Vorgabe 50 Treffer.
/// - atlas/docServe {textDocument?}: Webseiten des Doku-Browsers (Core.DocBrowser.Server) als
///   {"url": "http://127.0.0.1:&lt;Port&gt;/"} (#2430); null, wenn sich kein Port öffnen lässt.
/// textDocument und "visibility" wertet Core.DocBrowser.Source aus.</remarks>
unit Adapters.JsonRpc.DocBrowser;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Core.DocBrowser.Server,
  Core.DocBrowser.Source,
  Core.DocBrowser.Tree;

type
  /// <summary>Beantwortet die Anfragen des Doku-Browsers.</summary>
  TDocBrowserRequest = class(TInterfacedObject, IJsonRpcFeature)
  public const
    cTreeMethod = 'atlas/docTree';
    cPageMethod = 'atlas/docPage';
    cSearchMethod = 'atlas/docSearch';
    cServeMethod = 'atlas/docServe';
    cDefaultLimit = 50;
  private
    FSource: TCoreDocSource;
    FTree: TCoreDocTree;
    FServer: TCoreDocServer;
  public
    /// <summary>Anfragen über ASource, atlas/docTree über ATree (nil = ohne Hintergrund), dazu atlas/docServe über
    /// AServer (nil = ohne). ATree und AServer gehören dem Aufrufer und leben länger als die Anmeldung.</summary>
    constructor Create(const ASource: TCoreDocSource; ATree: TCoreDocTree; AServer: TCoreDocServer);
    /// <summary>Meldet die Anfragen nebenläufig an; die Handler halten nicht dieses Objekt.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer übernimmt sie.</summary>
    class function Handle(const ASource: TCoreDocSource; const AMethod: string;
      const AParams: TJSONValue): TJSONValue; static;
  end;

implementation

uses
  Atlas.Common.DocBrowser.Model,
  Atlas.Common.Localization.Texts,
  Core.DocBrowser.Projects;

type
{$SCOPEDENUMS ON}
  TDocBrowserRequestText = (FieldMissing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TDocBrowserRequestText] of TAtlasText = (
    (De: 'Feld "%s" fehlt in %s'; En: 'Field "%s" is missing in %s'));

/// <summary>Handler für AMethod; eigene Routine, damit jeder Handler seinen eigenen Methodennamen fängt.</summary>
function Responder(const ASource: TCoreDocSource; const AMethod: string): TJsonRpcRequestHandler;
var
  mSource: TCoreDocSource;
  mMethod: string;
begin
  mSource := ASource;
  mMethod := AMethod;
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    begin
      Result := TDocBrowserRequest.Handle(mSource, mMethod, AParams);
    end;
end;

/// <summary>Antwort auf atlas/docServe über AServer; eigene Routine, damit der Handler nur AServer fängt.</summary>
function ServeResponder(AServer: TCoreDocServer): TJsonRpcRequestHandler;
begin
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    var
      mUrl: string;
      mAnswer: TJSONObject;
    begin
      mUrl := AServer.Url;
      if mUrl = '' then
      begin
        Exit(TJSONNull.Create);
      end;
      mAnswer := TJSONObject.Create;
      mAnswer.AddPair('url', mUrl);
      Result := mAnswer;
    end;
end;

/// <summary>Antwort auf atlas/docTree über ATree; eigene Routine, damit der Handler nur ATree fängt.</summary>
function TreeResponder(ATree: TCoreDocTree): TJsonRpcRequestHandler;
begin
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    begin
      Result := ATree.Answer(AParams);
    end;
end;

{ TDocBrowserRequest }

constructor TDocBrowserRequest.Create(const ASource: TCoreDocSource; ATree: TCoreDocTree; AServer: TCoreDocServer);
begin
  inherited Create;
  FSource := ASource;
  FTree := ATree;
  FServer := AServer;
end;

procedure TDocBrowserRequest.Attach(const ARegistrar: IJsonRpcRegistrar);
var
  mMethod: string;
begin
  for mMethod in TArray<string>.Create(cPageMethod, cSearchMethod) do
  begin
    ARegistrar.RegisterConcurrentPlain(mMethod, Responder(FSource, mMethod));
  end;
  if FTree <> nil then
  begin
    ARegistrar.RegisterConcurrentPlain(cTreeMethod, TreeResponder(FTree));
  end
  else
  begin
    ARegistrar.RegisterConcurrentPlain(cTreeMethod, Responder(FSource, cTreeMethod));
  end;
  if FServer <> nil then
  begin
    ARegistrar.RegisterConcurrentPlain(cServeMethod, ServeResponder(FServer));
  end;
end;

/// <summary>Text AName aus AParams; sonst Fehler InvalidParams für AMethod.</summary>
function Required(const AParams: TJSONValue; const AName, AMethod: string): string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>(AName, Result)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TDocBrowserRequestText.FieldMissing].Fmt([AName, AMethod]));
  end;
end;

function OrNull(AValue: TJSONObject): TJSONValue;
begin
  Result := AValue;
  if Result = nil then
  begin
    Result := TJSONNull.Create;
  end;
end;

class function TDocBrowserRequest.Handle(const ASource: TCoreDocSource; const AMethod: string;
  const AParams: TJSONValue): TJSONValue;
var
  mBrowser: TDocBrowser;
  mTree: TJSONObject;
  mUnit, mPath, mQuery: string;
  mLimit: Integer;
begin
  mUnit := '';
  mQuery := '';
  if AMethod = cPageMethod then
  begin
    mUnit := Required(AParams, 'unit', AMethod);
  end
  else if AMethod = cSearchMethod then
  begin
    mQuery := Required(AParams, 'query', AMethod);
  end;
  mPath := TCoreDocSource.Field(AParams, 'path');
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<Integer>('limit', mLimit)) or (mLimit < 1) then
  begin
    mLimit := cDefaultLimit;
  end;
  mBrowser := ASource.Browser(AParams, nil);
  try
    if AMethod = cTreeMethod then
    begin
      mTree := mBrowser.Tree;
      TDocTreeProjects.AddTo(mTree, ASource.ProjectList);
      Result := mTree;
    end
    else if AMethod = cSearchMethod then
    begin
      Result := mBrowser.Search(mQuery, mLimit);
    end
    else if mPath = '' then
    begin
      Result := OrNull(mBrowser.UnitPage(mUnit));
    end
    else
    begin
      Result := OrNull(mBrowser.SymbolPage(mUnit, mPath));
    end;
  finally
    mBrowser.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Adapters.JsonRpc.DocBrowser', cTexts);

end.
