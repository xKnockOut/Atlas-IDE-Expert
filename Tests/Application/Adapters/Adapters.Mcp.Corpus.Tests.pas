unit Adapters.Mcp.Corpus.Tests;

// Tests des Adapters von run_corpus (#3857): Anfrage an den Hintergrundlauf und Ende eines Laufs beim Freigeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCorpusAdapterTests = class
  public
    /// <summary>Liste, Vorlauf, Stand und Ordnerprüfung kommen beim Host an.</summary>
    [Test]
    procedure PassesQuery;
    /// <summary>Mit dem Adapter endet der laufende Korpuslauf.</summary>
    [Test]
    procedure DestroyCancelsTheRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.SyncObjs,
  Atlas.Tests.Files,
  Atlas.Common.Compiler.Contract,
  Mcp.Contract.Corpus,
  Core.Linter.CorpusJob,
  Adapters.Mcp.Corpus;

type
  /// <summary>Gestellter Prozess, der bis zum Abbruch läuft.</summary>
  TEndlessProcess = class(TInterfacedObject, ICompilerProcess)
  private
    FCancelled: TEvent;
    FOnEnd: TProc;
  public
    constructor Create(const AOnEnd: TProc);
    destructor Destroy; override;
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    procedure Cancel;
  end;

constructor TEndlessProcess.Create(const AOnEnd: TProc);
begin
  inherited Create;
  FOnEnd := AOnEnd;
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor TEndlessProcess.Destroy;
begin
  FCancelled.Free;
  inherited Destroy;
end;

function TEndlessProcess.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
begin
  FCancelled.WaitFor(10000);
  FOnEnd();
  Result := 0;
end;

procedure TEndlessProcess.Cancel;
begin
  FCancelled.SetEvent;
end;

function Host(const AOnEnd: TProc): TCorpusJobHost;
begin
  Result.Server := 'AtlasServer';
  Result.NewProcess :=
    function: ICompilerProcess
    begin
      Result := TEndlessProcess.Create(AOnEnd);
    end;
end;

procedure TMcpCorpusAdapterTests.PassesQuery;
var
  mCorpus: IMcpCorpus;
  mQuery: TMcpCorpusQuery;
  mFailed: Boolean;
begin
  mCorpus := TMcpCorpusAdapter.New(Host(nil));
  mQuery := Default(TMcpCorpusQuery);
  mQuery.ListFile := 'fehlt.json';
  Assert.Contains(mCorpus.Run(mQuery, mFailed), 'fehlt.json');
  Assert.IsTrue(mFailed);
  mQuery.StatusOnly := True;
  Assert.Contains(mCorpus.Run(mQuery, mFailed), 'fehlt.json');
  Assert.IsFalse(mFailed, 'Stand ohne Lauf ist kein Fehler');
end;

procedure TMcpCorpusAdapterTests.DestroyCancelsTheRun;
var
  mCorpus: IMcpCorpus;
  mQuery: TMcpCorpusQuery;
  mFolder: string;
  mFailed, mEnded: Boolean;
begin
  mEnded := False;
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMcpCorpus' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(mFolder);
  try
    mQuery := Default(TMcpCorpusQuery);
    mQuery.ListFile := TPath.Combine(mFolder, 'korpus.json');
    TFile.WriteAllText(mQuery.ListFile, '{"projects": [{"name": "Indy", "repo": "IndySockets/Indy"}]}');
    mCorpus := TMcpCorpusAdapter.New(Host(
      procedure
      begin
        mEnded := True;
      end));
    mCorpus.Run(mQuery, mFailed);
    Assert.IsFalse(mFailed);
    Assert.IsFalse(mEnded, 'läuft im Hintergrund');
    mCorpus := nil;
    Assert.IsTrue(mEnded, 'Freigeben wartet auf das Ende');
  finally
    TTestData.DeleteFolder(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCorpusAdapterTests);

end.
