/// <summary>Anfragen atlas/coveredBy (#1778), atlas/untestedMethods (#1783) und atlas/testProfile (#2627): Tests je
/// Methode einer Unit, ungetestete Methoden des Projekts und was ein Test erreicht.</summary>
unit Lsp.Adapters.CoveredBy;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References,
  Lsp.Contract,
  Lsp.Internals.CoveredBy;

type
  /// <summary>Worin Tests gesucht werden.</summary>
  TLspTestScope = record
    /// <summary>Projektdateien aller Projekte.</summary>
    Files: TArray<string>;
    /// <summary>Treffersicherheit, Testunits und Zeitlimit; die Tiefe kommt aus der Anfrage.</summary>
    Options: TImpactOptions;
  end;

  /// <summary>Suchraum zu AUri.</summary>
  TLspTestScopeFunc = reference to function(const AUri: string): TLspTestScope;

  /// <summary>Was die Anfragen vom Host brauchen.</summary>
  TLspCoveredByServices = record
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensräume der Projekte für die Namensauflösung.</summary>
    Namespaces: TDocumentNamesFunc;
    /// <summary>Text mit ungespeicherten Puffern des Editors.</summary>
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    ScopeFor: TLspTestScopeFunc;
    /// <summary>Vor atlas/coveredBy: erst die offene Datei prüfen lassen; nil = nicht warten.</summary>
    AwaitBackground: TLspAwaitBackground;
  end;

  TLspCoveredByProtocol = class(TInterfacedObject, IJsonRpcFeature)
  private
    FServices: TLspCoveredByServices;
    /// <summary>Text der Unit aus der Anfrage (Puffer des Editors) oder wie jede andere Datei gelesen; sonst Fehler
    /// RequestFailed.</summary>
    function SourceOf(AParams: TJSONObject; const AFileName: string): string;
    /// <summary>Suchraum zu AUri mit Tiefe und privaten Methoden aus AParams.</summary>
    function RequestFor(const AUri: string; AParams: TJSONObject): TCoveredRequest;
  public
    /// <summary>Anfragen über die Dienste AServices; der Record wird kopiert.</summary>
    constructor Create(const AServices: TLspCoveredByServices);
    /// <summary>Meldet die drei Anfragen nebenläufig an.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Beantwortet atlas/coveredBy mit den Parametern AParams; ACancellation bricht ab.</summary>
    function Covered(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>atlas/untestedMethods: Units des Projekts der Datei textDocument.</summary>
    function Untested(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>atlas/testProfile: was die Testmethode an textDocument/position erreicht.</summary>
    function Profile(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.TestProfile,
  System.Diagnostics,
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TCoveredByRequestText = (UriMissing, NotReadable, PositionMissing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCoveredByRequestText] of TAtlasText = (
    (De: 'Feld "textDocument.uri" fehlt in %s'; En: 'Field "textDocument.uri" is missing in %s'),
    (De: '%s nicht lesbar'; En: '%s not readable'),
    (De: 'Feld "position" (line, character) fehlt in %s'; En: 'Field "position" (line, character) is missing in %s'));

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

{ TLspCoveredByProtocol }

constructor TLspCoveredByProtocol.Create(const AServices: TLspCoveredByServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TLspCoveredByProtocol.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(TCoveredBy.cMethod, Covered);
  ARegistrar.RegisterConcurrentRequest(TCoveredBy.cProjectMethod, Untested);
  ARegistrar.RegisterConcurrentRequest(TTestProfile.cMethod, Profile);
end;

function TLspCoveredByProtocol.SourceOf(AParams: TJSONObject; const AFileName: string): string;
begin
  // Der Puffer des Editors kann ungespeichert sein: Die Zeilen der Marken passen nur zu seinem Text.
  if not AParams.TryGetValue<string>('text', Result) and not FServices.ReadText(AFileName, Result) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
      cTexts[TCoveredByRequestText.NotReadable].Fmt([ExtractFileName(AFileName)]));
  end;
end;

function TLspCoveredByProtocol.RequestFor(const AUri: string; AParams: TJSONObject): TCoveredRequest;
var
  mScope: TLspTestScope;
  mDepth: Integer;
  mPrivate: Boolean;
begin
  mScope := FServices.ScopeFor(AUri);
  Result := Default(TCoveredRequest);
  Result.Files := mScope.Files;
  Result.ReadText := FServices.ReadText;
  Result.SourceOf := FServices.SourceOf;
  Result.Options := mScope.Options;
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

function TLspCoveredByProtocol.Covered(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri, mFileName, mText: string;
  mRequest: TCoveredRequest;
  mResolver: TNameResolver;
  mFound: TCoveredResult;
  mWaited: TStopwatch;
begin
  mUri := UriOf(AParams, TCoveredBy.cMethod);
  mFileName := TDocumentUris.ToPath(mUri);
  mText := SourceOf(TJSONObject(AParams), mFileName);
  // Das Plugin fragt nach jeder Änderung neu; die Anfrage rechnete bis zu 10 s gleichzeitig mit der Prüfung der
  // offenen Datei und verzögerte deren Befunde. Erst die Prüfung, dann die Marken.
  mWaited := TStopwatch.StartNew;
  if Assigned(FServices.AwaitBackground) then
  begin
    FServices.AwaitBackground(ACancellation);
  end;
  mRequest := RequestFor(mUri, TJSONObject(AParams));
  // Die Wartezeit zählt zum Zeitlimit der Anfrage.
  mRequest.Options.TimeoutMs := LeftAfter(mRequest.Options.TimeoutMs, mWaited.ElapsedMilliseconds);
  mResolver := TNameResolver.Create(FServices.Index, FServices.EnsureUnit);
  try
    mResolver.Namespaces := FServices.Namespaces();
    mFound := TCoveredBy.Determine(mResolver, FServices.Index, mFileName, mText, mRequest, ACancellation);
  finally
    mResolver.Free;
  end;
  Result := TCoveredBy.ToJson(mFound);
end;

function TLspCoveredByProtocol.Untested(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mRequest: TCoveredRequest;
  mResolver: TNameResolver;
  mFound: TUntestedResult;
begin
  mRequest := RequestFor(UriOf(AParams, TCoveredBy.cProjectMethod), TJSONObject(AParams));
  mResolver := TNameResolver.Create(FServices.Index, FServices.EnsureUnit);
  try
    mResolver.Namespaces := FServices.Namespaces();
    mFound := TCoveredBy.Project(mResolver, FServices.Index, mRequest, ACancellation, TCoveredBy.cProjectTimeoutMs);
  finally
    mResolver.Free;
  end;
  Result := TCoveredBy.ProjectToJson(mFound);
end;

function TLspCoveredByProtocol.Profile(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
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
  mText := SourceOf(TJSONObject(AParams), mFileName);
  mRequest := RequestFor(mUri, TJSONObject(AParams));
  mProfile := Default(TTestProfileRequest);
  mProfile.Depth := mRequest.Options.Depth;
  mProfile.Tests := mRequest.Options.Tests;
  mProfile.ReadText := FServices.ReadText;
  mProfile.SourceOf := FServices.SourceOf;
  mProfile.TimeoutMs := TTestProfile.cDefaultTimeoutMs;
  mResolver := TNameResolver.Create(FServices.Index, FServices.EnsureUnit);
  try
    mResolver.Namespaces := FServices.Namespaces();
    mFound := TTestProfile.Determine(mResolver, FServices.Index, mFileName, mText, mLine, mCharacter, mProfile,
      ACancellation);
  finally
    mResolver.Free;
  end;
  Result := TTestProfile.ToJson(mFound);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.CoveredBy', cTexts);

end.
