unit Shell.Composition.Parts.Tests;

// Teile der Komposition ohne Verdrahtung und nach einem abgebrochenen Aufbau: Vorgaben, Benachrichtigung an
// den Client und Freigeben.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Parts;

type
  [TestFixture]
  TShellPartsTests = class
  private
    FParts: TShellParts;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Teilwurzeln: kein Index, Zeitlimit der Vorgabe, keine Testunits und kein uses-Kontext.</summary>
    [Test]
    procedure EmptyPartsHaveDefaults;
    /// <summary>Eine Benachrichtigung geht über den Transport hinaus.</summary>
    [Test]
    procedure NotifyClientWritesToTransport;
    /// <summary>Nach einem abgebrochenen Aufbau mit nur Protokoll und Dokumenten gibt Destroy alles frei.</summary>
    [Test]
    procedure FreesPartlyBuiltParts;
    /// <summary>Beim Beenden enden die Prüfthreads, bevor der Parser seine Anbieter verliert: Sonst prüfte eine Datei
    /// ohne Defines und Declared, und der Befund-Cache behielte das.</summary>
    [Test]
    procedure ChecksEndBeforeTheParserLosesItsProviders;
    /// <summary>Dasselbe für die Zählung der Auflösungsgüte, die ihre Zahlen ebenfalls speichert.</summary>
    [Test]
    procedure ResolutionCountEndsBeforeTheParserLosesItsProviders;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.SyncObjs,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.TreeCache,
  Shell.Composition.TestSupport,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Editing.Contract,
  Editing.Contract.TestUnits,
  Shell.Composition.ProtocolWiring,
  Shell.Composition.Status,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Hält einen Hintergrund-Thread der Komposition fest, bis sie abgebaut wird, und beobachtet dabei, ob der
  /// Parser seinen Anbieter für Declared behält.</summary>
  TProviderWatch = class
  private
    FStarted: TEvent;
    FLost: Integer;
    /// <summary>True, wenn der Parser Declared mit dem Anbieter aus Install beantwortet.</summary>
    function Answers: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Setzt einen Anbieter, der nur TProbe kennt.</summary>
    procedure Install;
    /// <summary>Im Hintergrund-Thread: meldet beim ersten Aufruf den Start und beobachtet den Anbieter kurze Zeit.
    /// </summary>
    procedure Hold;
    /// <summary>Wartet, bis ein Hintergrund-Thread in Hold ist.</summary>
    function Started: Boolean;
    /// <summary>True, wenn der Anbieter fehlte, während der Hintergrund-Thread noch lief.</summary>
    function Lost: Boolean;
  end;

constructor TProviderWatch.Create;
begin
  inherited Create;
  FStarted := TEvent.Create(nil, True, False, '');
end;

destructor TProviderWatch.Destroy;
begin
  FStarted.Free;
  inherited Destroy;
end;

procedure TProviderWatch.Install;
begin
  TPascalPreprocessor.SetDeclaredProvider(
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'TProbe');
    end);
end;

function TProviderWatch.Answers: Boolean;
var
  mError: string;
begin
  // Ohne Anbieter ist Declared unbekannt, und ein unbekannter Ausdruck gilt als True, auch hinter not.
  Result := not TPascalPreprocessor.Evaluate('not Declared(TProbe)', Default(TPreprocessorOptions), nil, mError);
end;

procedure TProviderWatch.Hold;
const
  cSteps = 40;
var
  mStep: Integer;
begin
  if FStarted.WaitFor(0) = wrSignaled then
  begin
    Exit;
  end;
  FStarted.SetEvent;
  for mStep := 1 to cSteps do
  begin
    TThread.Sleep(10);
    if not Answers then
    begin
      TInterlocked.Exchange(FLost, 1);
      Exit;
    end;
  end;
end;

function TProviderWatch.Started: Boolean;
begin
  Result := FStarted.WaitFor(10000) = wrSignaled;
end;

function TProviderWatch.Lost: Boolean;
begin
  Result := TInterlocked.CompareExchange(FLost, 0, 0) <> 0;
end;

{ TShellPartsTests }

procedure TShellPartsTests.Setup;
begin
  FParts := TShellParts.Create;
  FParts.Channel.Logger := TLogger.Create;
  FParts.Channel.Transport := TJsonRpcStreamTransport.Create(TMemoryStream.Create, TMemoryStream.Create, True);
end;

procedure TShellPartsTests.TearDown;
begin
  FreeAndNil(FParts);
end;

procedure TShellPartsTests.EmptyPartsHaveDefaults;
var
  mProgram: TEditingTestProgram;
  mTestUnit: TSlashTestUnit;
  mUsesContext: TUsesContext;
begin
  Assert.IsNull(FParts.Index);
  Assert.AreEqual(Cardinal(TShellParts.cRequestTimeoutMs), FParts.CurrentRequestTimeout);
  Assert.IsFalse(FParts.TestProgramOf('file:///C:/Projekt/A.pas', mProgram));
  Assert.IsFalse(FParts.TestUnitFor('file:///C:/Projekt/A.pas', '', mTestUnit));
  Assert.IsFalse(FParts.UsesContextFor('file:///C:/Projekt/A.pas', mUsesContext));
end;

procedure TShellPartsTests.NotifyClientWritesToTransport;
var
  mOutput: TMemoryStream;
begin
  mOutput := TMemoryStream.Create;
  try
    FParts.Channel.Transport := TJsonRpcStreamTransport.Create(nil, mOutput, False);
    FParts.NotifyClient('atlas/test', TJSONObject.Create);
    Assert.IsTrue(mOutput.Size > 0);
  finally
    FParts.Channel.Transport := nil;
    mOutput.Free;
  end;
end;

procedure TShellPartsTests.FreesPartlyBuiltParts;
begin
  TShellProtocolWiring.Protocol(FParts);
  TShellProtocolWiring.Documents(FParts);
  Assert.WillNotRaise(
    procedure
    begin
      FreeAndNil(FParts);
    end);
end;

procedure TShellPartsTests.ChecksEndBeforeTheParserLosesItsProviders;
var
  mWatch: TProviderWatch;
begin
  mWatch := TProviderWatch.Create;
  try
    TShellTest.WireAll(FParts);
    mWatch.Install;
    // Jeder Prüfthread fragt Busy vor jeder Datei, auch bei leerer Schlange.
    FParts.DiagnosticsArea.Pull.Busy :=
      function: Boolean
      begin
        mWatch.Hold;
        Result := False;
      end;
    FParts.DiagnosticsArea.Pull.Check.Want;
    Assert.IsTrue(mWatch.Started, 'Prüfthread läuft');
    FreeAndNil(FParts);
    Assert.IsFalse(mWatch.Lost, 'Anbieter fehlte während der Prüfung');
  finally
    // Vor der Beobachtung: Bei einem Fehlschlag läuft der Prüfthread noch.
    FreeAndNil(FParts);
    mWatch.Free;
  end;
end;

procedure TShellPartsTests.ResolutionCountEndsBeforeTheParserLosesItsProviders;
const
  cFile = 'C:\Projekt\A.pas';
  cText = 'unit A;'#10'interface'#10'implementation'#10'end.';
var
  mWatch: TProviderWatch;
  mArguments: TJSONArray;
begin
  mWatch := TProviderWatch.Create;
  mArguments := TJSONArray.Create;
  try
    TShellTest.WireAll(FParts);
    mWatch.Install;
    // Die Zählung fragt die Defines jeder Unit.
    TSyntaxTreeCache.SetDefinesProvider(
      function(const AUri: string; out ADefines: TArray<string>): Boolean
      begin
        ADefines := nil;
        mWatch.Hold;
        Result := False;
      end);
    FParts.Index.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
    FParts.Documents.Open(TDocumentUris.FromPath(cFile), 'delphi', 1, cText);
    mArguments.AddElement(TJSONObject.Create.AddPair('section', 'resolution'));
    FParts.CommandArea.Commands.Execute(TShellStatusReports.cIndexCoverageCommand, mArguments).Free;
    Assert.IsTrue(mWatch.Started, 'Zählung läuft');
    FreeAndNil(FParts);
    Assert.IsFalse(mWatch.Lost, 'Anbieter fehlte während der Zählung');
  finally
    FreeAndNil(FParts);
    TSyntaxTreeCache.SetDefinesProvider(nil);
    mArguments.Free;
    mWatch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellPartsTests);

end.
