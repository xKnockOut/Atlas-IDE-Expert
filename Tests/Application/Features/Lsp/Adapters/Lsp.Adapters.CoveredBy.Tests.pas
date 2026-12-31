unit Lsp.Adapters.CoveredBy.Tests;

// Anfragen atlas/coveredBy (#1778), atlas/untestedMethods (#1783) und atlas/testProfile (#2627), wie sie nach der
// Anmeldung laufen: fehlende Angaben, Text aus Anfrage oder Datei, Tiefe und private Methoden, Warten auf die Prüfung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Tests.LspRequests,
  Lsp.Adapters.CoveredBy;

type
  [TestFixture]
  TLspCoveredByProtocolTests = class
  private
    FBench: TLspRequestBench;
    FFeature: IJsonRpcFeature;
    FAwaited: Integer;
    /// <summary>Suchraum: alle Dateien der Prüfbank, Vorgaben der Auswirkungsanalyse.</summary>
    function ScopeFor(const AUri: string): TLspTestScope;
    /// <summary>Zählt das Warten auf die Prüfung.</summary>
    procedure CountAwait(const ACancellation: IJsonRpcCancellationToken);
    function NoNames: TArray<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne textDocument.uri: Fehler InvalidParams bei allen drei Anfragen.</summary>
    [Test]
    procedure MissingUriInvalidParams;
    /// <summary>Ohne Text in der Anfrage und ohne lesbare Datei: Fehler RequestFailed.</summary>
    [Test]
    procedure UnreadableFileRequestFailed;
    /// <summary>Ohne Angaben Tiefe 1 und nur öffentliche Methoden; mit Angaben die der Anfrage.</summary>
    [Test]
    procedure DepthAndPrivateFromParams;
    /// <summary>Der Text der Anfrage gilt vor der Datei.</summary>
    [Test]
    procedure TextOfRequestWins;
    /// <summary>Nur atlas/coveredBy wartet auf die Prüfung der offenen Datei.</summary>
    [Test]
    procedure OnlyCoveredByAwaitsCheck;
    /// <summary>atlas/untestedMethods nennt die Methoden ohne Test je Unit.</summary>
    [Test]
    procedure UntestedNamesMethods;
    /// <summary>atlas/testProfile ohne Position: Fehler InvalidParams.</summary>
    [Test]
    procedure ProfileNeedsPosition;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.Impact;

const
  cFile = 'C:\P\Kasse.pas';
  cMissing = 'C:\P\Fehlt.pas';
  cText =
    'unit Kasse;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    procedure Intern;'#10 +
    '  public'#10 +
    '    procedure Buche;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKasse.Intern;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TKasse.Buche;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;

/// <summary>Parameter mit textDocument.uri von AFileName; AMore sind weitere Felder oder ''.</summary>
function Params(const AFileName, AMore: string): string;
begin
  Result := '{"textDocument":{"uri":"' + TDocumentUris.FromPath(AFileName) + '"}' + AMore + '}';
end;

{ TLspCoveredByProtocolTests }

function TLspCoveredByProtocolTests.ScopeFor(const AUri: string): TLspTestScope;
begin
  Result := Default(TLspTestScope);
  Result.Files := FBench.Files;
  Result.Options := TImpactOptions.Default;
end;

procedure TLspCoveredByProtocolTests.CountAwait(const ACancellation: IJsonRpcCancellationToken);
begin
  Inc(FAwaited);
end;

function TLspCoveredByProtocolTests.NoNames: TArray<string>;
begin
  Result := nil;
end;

procedure TLspCoveredByProtocolTests.Setup;
var
  mServices: TLspCoveredByServices;
begin
  FAwaited := 0;
  FBench := TLspRequestBench.Create;
  FBench.AddUnit(cFile, cText);
  mServices := Default(TLspCoveredByServices);
  mServices.Index := FBench.Index;
  mServices.Namespaces := NoNames;
  mServices.ReadText := FBench.Reader();
  mServices.ScopeFor := ScopeFor;
  mServices.AwaitBackground := CountAwait;
  FFeature := TLspCoveredByProtocol.Create(mServices);
  FFeature.Attach(FBench.Dispatcher);
end;

procedure TLspCoveredByProtocolTests.TearDown;
begin
  FBench.Free;
  FFeature := nil;
end;

procedure TLspCoveredByProtocolTests.MissingUriInvalidParams;
var
  mMethod: string;
begin
  for mMethod in TArray<string>.Create('atlas/coveredBy', 'atlas/untestedMethods', 'atlas/testProfile') do
  begin
    Assert.AreEqual(TLspRequestBench.ErrorText(TJsonRpcErrorCode.cInvalidParams), FBench.ResultOf(mMethod, '{}'),
      mMethod);
  end;
end;

procedure TLspCoveredByProtocolTests.UnreadableFileRequestFailed;
begin
  Assert.AreEqual(TLspRequestBench.ErrorText(TJsonRpcErrorCode.cRequestFailed),
    FBench.ResultOf('atlas/coveredBy', Params(cMissing, '')));
end;

procedure TLspCoveredByProtocolTests.DepthAndPrivateFromParams;
var
  mAnswer: string;
begin
  mAnswer := FBench.ResultOf('atlas/coveredBy', Params(cFile, ''));
  Assert.Contains(mAnswer, '"depth":1');
  Assert.Contains(mAnswer, 'TKasse.Buche');
  Assert.DoesNotContain(mAnswer, 'TKasse.Intern');
  mAnswer := FBench.ResultOf('atlas/coveredBy', Params(cFile, ',"depth":3,"includePrivate":true'));
  Assert.Contains(mAnswer, '"depth":3');
  Assert.Contains(mAnswer, 'TKasse.Intern');
end;

procedure TLspCoveredByProtocolTests.TextOfRequestWins;
begin
  Assert.DoesNotContain(FBench.ResultOf('atlas/coveredBy',
    Params(cFile, ',"text":"unit Kasse; interface implementation end."')), 'TKasse.Buche');
end;

procedure TLspCoveredByProtocolTests.OnlyCoveredByAwaitsCheck;
begin
  FBench.ResultOf('atlas/untestedMethods', Params(cFile, ''));
  FBench.ResultOf('atlas/testProfile', Params(cFile, ',"position":{"line":13,"character":20}'));
  Assert.AreEqual(0, FAwaited);
  FBench.ResultOf('atlas/coveredBy', Params(cFile, ''));
  Assert.AreEqual(1, FAwaited);
end;

procedure TLspCoveredByProtocolTests.UntestedNamesMethods;
var
  mAnswer: string;
begin
  mAnswer := FBench.ResultOf('atlas/untestedMethods', Params(cFile, ''));
  Assert.Contains(mAnswer, 'TKasse.Buche');
  Assert.Contains(mAnswer, '"skipped":0');
end;

procedure TLspCoveredByProtocolTests.ProfileNeedsPosition;
begin
  Assert.AreEqual(TLspRequestBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.ResultOf('atlas/testProfile', Params(cFile, '')));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCoveredByProtocolTests);

end.
