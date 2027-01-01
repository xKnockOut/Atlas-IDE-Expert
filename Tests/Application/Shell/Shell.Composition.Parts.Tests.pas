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
    /// <summary>Beim Beenden enden die Prüfthreads, bevor der Kern und mit ihm die Quelle des Parsers freigegeben
    /// wird: Sonst läse eine Prüfung Symbole und Declared aus freigegebenem Speicher.</summary>
    [Test]
    procedure ChecksEndBeforeTheCoreIsFreed;
    /// <summary>Dasselbe für die Zählung der Auflösungsgüte, die ihre Zahlen ebenfalls speichert.</summary>
    [Test]
    procedure ResolutionCountEndsBeforeTheCoreIsFreed;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.SyncObjs,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.Extractor,
  Shell.Composition.TestSupport,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Editing.Contract,
  Editing.Contract.TestUnits,
  Shell.Composition.ProtocolWiring,
  Core.StatusReports,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Hält einen Hintergrund-Thread der Komposition fest, bis sie abgebaut wird, und beobachtet dabei, ob der
  /// Kern bleibt: Ihm gehört die Quelle, aus der Parser und Baum-Cache Symbole und Declared lesen.</summary>
  TCoreWatch = class
  private
    FParts: TShellParts;
    FStarted: TEvent;
    FLost: Integer;
  public
    constructor Create(AParts: TShellParts);
    destructor Destroy; override;
    /// <summary>Im Hintergrund-Thread: meldet beim ersten Aufruf den Start und beobachtet den Kern kurze Zeit. Im
    /// Hauptthread ohne Wirkung.</summary>
    procedure Hold;
    /// <summary>Wartet, bis ein Hintergrund-Thread in Hold ist.</summary>
    function Started: Boolean;
    /// <summary>True, wenn der Kern fehlte, während der Hintergrund-Thread noch lief.</summary>
    function Lost: Boolean;
  end;

constructor TCoreWatch.Create(AParts: TShellParts);
begin
  inherited Create;
  FParts := AParts;
  FStarted := TEvent.Create(nil, True, False, '');
end;

destructor TCoreWatch.Destroy;
begin
  FStarted.Free;
  inherited Destroy;
end;

procedure TCoreWatch.Hold;
const
  cSteps = 40;
var
  mStep: Integer;
begin
  if (TThread.CurrentThread.ThreadID = MainThreadID) or (FStarted.WaitFor(0) = wrSignaled) then
  begin
    Exit;
  end;
  FStarted.SetEvent;
  for mStep := 1 to cSteps do
  begin
    TThread.Sleep(10);
    // Destroy der Komposition wartet auf diesen Thread, ihr Speicher lebt hier also noch.
    if FParts.Core = nil then
    begin
      TInterlocked.Exchange(FLost, 1);
      Exit;
    end;
  end;
end;

function TCoreWatch.Started: Boolean;
begin
  Result := FStarted.WaitFor(10000) = wrSignaled;
end;

function TCoreWatch.Lost: Boolean;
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

procedure TShellPartsTests.ChecksEndBeforeTheCoreIsFreed;
var
  mWatch: TCoreWatch;
begin
  mWatch := TCoreWatch.Create(FParts);
  try
    TShellTest.WireAll(FParts);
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
    Assert.IsFalse(mWatch.Lost, 'Kern fehlte während der Prüfung');
  finally
    // Vor der Beobachtung: Bei einem Fehlschlag läuft der Prüfthread noch.
    FreeAndNil(FParts);
    mWatch.Free;
  end;
end;

procedure TShellPartsTests.ResolutionCountEndsBeforeTheCoreIsFreed;
const
  cFile = 'C:\Projekt\A.pas';
  cText = 'unit A;'#10'interface'#10'implementation'#10'end.';
var
  mWatch: TCoreWatch;
  mArguments: TJSONArray;
begin
  mWatch := TCoreWatch.Create(FParts);
  mArguments := TJSONArray.Create;
  try
    // Die Zählung fragt das Dokumentenlager nach jeder Unit. A.pas bleibt geschlossen: Nach dem Öffnen stünde ihr
    // Schlüssel schon fest, und das Lager riefe die Funktion nicht mehr auf.
    TShellTest.WireAll(FParts, TDocumentStore.Create(
      function(const AFileName: string): string
      begin
        mWatch.Hold;
        Result := AFileName;
      end));
    FParts.Index.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
    mArguments.AddElement(TJSONObject.Create.AddPair('section', 'resolution'));
    FParts.CommandArea.Commands.Execute(TCoreStatusReports.cIndexCoverageCommand, mArguments).Free;
    Assert.IsTrue(mWatch.Started, 'Zählung läuft');
    FreeAndNil(FParts);
    Assert.IsFalse(mWatch.Lost, 'Kern fehlte während der Zählung');
  finally
    FreeAndNil(FParts);
    mArguments.Free;
    mWatch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellPartsTests);

end.
