/// <summary>Anfrage atlas/coveredBy der Komposition: Tests je Methode einer Unit.</summary>
/// <remarks>
/// Anfrage atlas/coveredBy der Komposition (#1778): Tests je Methode einer Unit. Projektdateien, Testprogramme,
/// Testunits und Optionen wie atlas/affectedTests; Tiefe und private Methoden aus der Anfrage, der Text der Unit aus
/// der Anfrage (Puffer des Editors) oder wie jede andere Datei gelesen.
/// Anfrage atlas/untestedMethods (#1783): ungetestete Methoden aller Units des Projekts der Datei textDocument.
/// Anfrage atlas/testProfile (#2627): Units und Methoden, die eine Testmethode bis zur Tiefe erreicht.</remarks>
unit Shell.Composition.CoveredBy;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.CoveredBy,
  Shell.Composition.AffectedTests;

type
  /// <summary>Beantwortet atlas/coveredBy.</summary>
  TShellCoveredByRequest = class
  public
    /// <summary>Meldet die Anfrage nebenläufig am Verteiler an.</summary>
    class procedure Attach(ADispatcher: TJsonRpcDispatcher; const AServices: TShellAffectedTestsServices); static;
    /// <summary>Beantwortet atlas/coveredBy mit den Parametern AParams; ACancellation bricht ab.</summary>
    class function Handle(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue; static;
    /// <summary>atlas/untestedMethods: Units des Projekts der Datei textDocument.</summary>
    class function HandleProject(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue; static;
    /// <summary>atlas/testProfile: was die Testmethode an textDocument/position erreicht.</summary>
    class function HandleProfile(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue; static;
    /// <summary>Projektdateien, Testunits und Optionen zu AUri; Tiefe und private Methoden aus AParams.</summary>
    class function RequestFor(const AServices: TShellAffectedTestsServices; const AUri: string;
      AParams: TJSONObject): TCoveredRequest; static;
  end;

implementation

uses
  System.Diagnostics,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Testing.AffectedTests.Types,
  Atlas.Common.Localization.Texts,
  Lsp.TestProfile;

type
{$SCOPEDENUMS ON}
  TCoveredByRequestText = (UriMissing, NotReadable, PositionMissing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCoveredByRequestText] of TAtlasText = (
    (De: 'Feld "textDocument.uri" fehlt in %s'; En: 'Field "textDocument.uri" is missing in %s'),
    (De: '%s nicht lesbar'; En: '%s not readable'),
    (De: 'Feld "position" (line, character) fehlt in %s'; En: 'Field "position" (line, character) is missing in %s'));

{ TShellCoveredByRequest }

class procedure TShellCoveredByRequest.Attach(ADispatcher: TJsonRpcDispatcher;
  const AServices: TShellAffectedTestsServices);
var
  mServices: TShellAffectedTestsServices;
begin
  mServices := AServices;
  ADispatcher.RegisterConcurrentRequest(TCoveredBy.cMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := Handle(mServices, AParams, ACancellation);
    end);
  ADispatcher.RegisterConcurrentRequest(TCoveredBy.cProjectMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := HandleProject(mServices, AParams, ACancellation);
    end);
  ADispatcher.RegisterConcurrentRequest(TTestProfile.cMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := HandleProfile(mServices, AParams, ACancellation);
    end);
end;

/// <summary>textDocument.uri aus AParams; sonst Fehler InvalidParams für AMethod.</summary>
function UriOf(const AParams: TJSONValue; const AMethod: string): string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', Result)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TCoveredByRequestText.UriMissing].Fmt([AMethod]));
  end;
end;

/// <summary>Zeitlimit ATimeoutMs nach AWaitedMs Warten, wenigstens cMinTimeoutMs; 0 (ohne Limit) bleibt 0.</summary>
function LeftAfter(ATimeoutMs: Integer; AWaitedMs: Int64): Integer;
const
  cMinTimeoutMs = 1000;
begin
  Result := ATimeoutMs;
  if Result <= 0 then
  begin
    Exit;
  end;
  Result := Result - Integer(AWaitedMs);
  if Result < cMinTimeoutMs then
  begin
    Result := cMinTimeoutMs;
  end;
end;

class function TShellCoveredByRequest.Handle(const AServices: TShellAffectedTestsServices;
  const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri, mFileName, mText: string;
  mRequest: TCoveredRequest;
  mResolver: TNameResolver;
  mFound: TCoveredResult;
  mWaited: TStopwatch;
begin
  mUri := UriOf(AParams, TCoveredBy.cMethod);
  mFileName := TDocumentUris.ToPath(mUri);
  // Der Puffer des Editors kann ungespeichert sein: Die Zeilen der Marken passen nur zu seinem Text.
  if not TJSONObject(AParams).TryGetValue<string>('text', mText) and not AServices.ReadText(mFileName, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
      cTexts[TCoveredByRequestText.NotReadable].Fmt([ExtractFileName(mFileName)]));
  end;
  // Das Plugin fragt nach jeder Änderung neu; die Anfrage rechnete bis zu 10 s gleichzeitig mit der Prüfung der
  // offenen Datei und verzögerte deren Befunde. Erst die Prüfung, dann die Marken.
  mWaited := TStopwatch.StartNew;
  if Assigned(AServices.AwaitBackground) then
  begin
    AServices.AwaitBackground(ACancellation);
  end;
  mRequest := RequestFor(AServices, mUri, TJSONObject(AParams));
  // Die Wartezeit zählt zum Zeitlimit der Anfrage.
  mRequest.Options.TimeoutMs := LeftAfter(mRequest.Options.TimeoutMs, mWaited.ElapsedMilliseconds);
  mResolver := TNameResolver.Create(AServices.Index, AServices.EnsureUnit);
  try
    mResolver.Namespaces := AServices.Namespaces();
    mFound := TCoveredBy.Determine(mResolver, AServices.Index, mFileName, mText, mRequest, ACancellation);
  finally
    mResolver.Free;
  end;
  Result := TCoveredBy.ToJson(mFound);
end;

class function TShellCoveredByRequest.HandleProfile(const AServices: TShellAffectedTestsServices;
  const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri, mFileName, mText: string;
  mLine, mCharacter: Integer;
  mRequest: TCoveredRequest;
  mProfile: TTestProfileRequest;
  mResolver: TNameResolver;
  mFound: TTestProfileResult;
begin
  mUri := UriOf(AParams, TTestProfile.cMethod);
  mFileName := TDocumentUris.ToPath(mUri);
  if not (TJSONObject(AParams).TryGetValue<Integer>('position.line', mLine) and
    TJSONObject(AParams).TryGetValue<Integer>('position.character', mCharacter)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TCoveredByRequestText.PositionMissing].Fmt([TTestProfile.cMethod]));
  end;
  // Der Puffer des Editors kann ungespeichert sein: Die Zeilen passen nur zu seinem Text.
  if not TJSONObject(AParams).TryGetValue<string>('text', mText) and not AServices.ReadText(mFileName, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
      cTexts[TCoveredByRequestText.NotReadable].Fmt([ExtractFileName(mFileName)]));
  end;
  mRequest := RequestFor(AServices, mUri, TJSONObject(AParams));
  mProfile := Default(TTestProfileRequest);
  mProfile.Depth := mRequest.Options.Depth;
  mProfile.Tests := mRequest.Options.Tests;
  mProfile.ReadText := AServices.ReadText;
  mProfile.TimeoutMs := TTestProfile.cDefaultTimeoutMs;
  mResolver := TNameResolver.Create(AServices.Index, AServices.EnsureUnit);
  try
    mResolver.Namespaces := AServices.Namespaces();
    mFound := TTestProfile.Determine(mResolver, AServices.Index, mFileName, mText, mLine, mCharacter, mProfile,
      ACancellation);
  finally
    mResolver.Free;
  end;
  Result := TTestProfile.ToJson(mFound);
end;

class function TShellCoveredByRequest.HandleProject(const AServices: TShellAffectedTestsServices;
  const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mRequest: TCoveredRequest;
  mResolver: TNameResolver;
  mFound: TUntestedResult;
begin
  mRequest := RequestFor(AServices, UriOf(AParams, TCoveredBy.cProjectMethod), TJSONObject(AParams));
  mResolver := TNameResolver.Create(AServices.Index, AServices.EnsureUnit);
  try
    mResolver.Namespaces := AServices.Namespaces();
    mFound := TCoveredBy.Project(mResolver, AServices.Index, mRequest, ACancellation, TCoveredBy.cProjectTimeoutMs);
  finally
    mResolver.Free;
  end;
  Result := TCoveredBy.ProjectToJson(mFound);
end;

class function TShellCoveredByRequest.RequestFor(const AServices: TShellAffectedTestsServices; const AUri: string;
  AParams: TJSONObject): TCoveredRequest;
var
  mAffected: TAffectedRequest;
  mDepth: Integer;
  mPrivate: Boolean;
begin
  // Dieselben Projektdateien, Testprogramme und Testunits wie die betroffenen Tests (#1353).
  mAffected := TShellAffectedTestsRequest.RequestFor(AServices, AUri, AServices.Settings.SettingsFor(AUri));
  Result := Default(TCoveredRequest);
  Result.Files := mAffected.Files;
  Result.ReadText := AServices.ReadText;
  Result.Options := mAffected.Options;
  if not AParams.TryGetValue<Integer>('depth', mDepth) then
  begin
    mDepth := TCoveredBy.cDefaultDepth;
  end;
  Result.Options.Depth := mDepth;
  if not AParams.TryGetValue<Boolean>('includePrivate', mPrivate) then
  begin
    mPrivate := False;
  end;
  Result.IncludePrivate := mPrivate;
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.CoveredBy', cTexts);

end.
