unit Shell.Composition.DocBrowser;

// Anfragen des Doku-Browsers (#2429) über das Doku-Modell (TDocBrowser) der Projektdateien:
// - atlas/docTree {textDocument?}: Units mit Doku-Abdeckung.
// - atlas/docPage {unit, path?}: Seite der Unit, eines Typs ("TTyp"), Mitglieds ("TTyp.Name") oder einer Routine;
//   null, wenn es sie nicht gibt.
// - atlas/docSearch {query, limit?}: Namen und Kurzdoku, Vorgabe 50 Treffer.
// textDocument wählt die Einstellungen (hints.xmlDocAtBody); ohne gelten die Vorgaben.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Shell.Composition.AffectedTests;

type
  TShellDocBrowserRequest = class
  public const
    cTreeMethod = 'atlas/docTree';
    cPageMethod = 'atlas/docPage';
    cSearchMethod = 'atlas/docSearch';
    cDefaultLimit = 50;
  public
    /// <summary>Meldet die drei Anfragen nebenläufig am Verteiler an.</summary>
    class procedure Attach(ADispatcher: TJsonRpcDispatcher; const AServices: TShellAffectedTestsServices); static;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer übernimmt sie.</summary>
    class function Handle(const AServices: TShellAffectedTestsServices; const AMethod: string;
      const AParams: TJSONValue): TJSONValue; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.DocBrowser.Model;

type
{$SCOPEDENUMS ON}
  TDocBrowserRequestText = (FieldMissing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TDocBrowserRequestText] of TAtlasText = (
    (De: 'Feld "%s" fehlt in %s'; En: 'Field "%s" is missing in %s'));

/// <summary>Handler für AMethod; eigene Routine, damit jeder Handler seinen eigenen Methodennamen fängt.</summary>
function Responder(const AServices: TShellAffectedTestsServices; const AMethod: string): TJsonRpcRequestHandler;
var
  mServices: TShellAffectedTestsServices;
  mMethod: string;
begin
  mServices := AServices;
  mMethod := AMethod;
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    begin
      Result := TShellDocBrowserRequest.Handle(mServices, mMethod, AParams);
    end;
end;

{ TShellDocBrowserRequest }

class procedure TShellDocBrowserRequest.Attach(ADispatcher: TJsonRpcDispatcher;
  const AServices: TShellAffectedTestsServices);
var
  mMethod: string;
begin
  for mMethod in TArray<string>.Create(cTreeMethod, cPageMethod, cSearchMethod) do
  begin
    ADispatcher.RegisterConcurrentPlain(mMethod, Responder(AServices, mMethod));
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

/// <summary>Text AName aus AParams; '' ohne.</summary>
function Optional(const AParams: TJSONValue; const AName: string): string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>(AName, Result)) then
  begin
    Result := '';
  end;
end;

function Browser(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue): TDocBrowser;
var
  mInput: TDocBrowserInput;
  mUri: string;
begin
  mUri := Optional(AParams, 'textDocument.uri');
  mInput := Default(TDocBrowserInput);
  mInput.Index := AServices.Index;
  mInput.Files := AServices.ProjectFiles();
  mInput.ReadText := AServices.ReadText;
  mInput.BodyDocs := AServices.Settings.SettingsFor(mUri).Hints.XmlDocAtBody;
  Result := TDocBrowser.Create(mInput);
end;

function OrNull(AValue: TJSONObject): TJSONValue;
begin
  Result := AValue;
  if Result = nil then
  begin
    Result := TJSONNull.Create;
  end;
end;

class function TShellDocBrowserRequest.Handle(const AServices: TShellAffectedTestsServices; const AMethod: string;
  const AParams: TJSONValue): TJSONValue;
var
  mBrowser: TDocBrowser;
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
  mPath := Optional(AParams, 'path');
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<Integer>('limit', mLimit)) or (mLimit < 1) then
  begin
    mLimit := cDefaultLimit;
  end;
  mBrowser := Browser(AServices, AParams);
  try
    if AMethod = cTreeMethod then
    begin
      Result := mBrowser.Tree;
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
  TAtlasTextTables.Add('Shell.Composition.DocBrowser', cTexts);

end.
