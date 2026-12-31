unit Mcp.Internals.Tools.Corpus.Tests;

// Tests des Werkzeugs run_corpus (#3857) über eine Attrappe des Hosts: Argumente kommen als Anfrage an, Liste, Vorlauf
// und Projektordner außerhalb des Arbeitsbereichs sind Fehler, die Liste muss im Arbeitsordner selbst liegen, und ein
// gescheiterter Lauf ist ein Fehler des Werkzeugs.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Mcp.Contract.Corpus;

type
  [TestFixture]
  TMcpCorpusToolTests = class
  private
    FFolder: string;
    /// <summary>Arbeitsordner unter FFolder.</summary>
    FRoot: string;
    /// <summary>Lesbarer Bibliothekspfad neben dem Arbeitsordner.</summary>
    FLibrary: string;
    FCalls: Integer;
    FQuery: TMcpCorpusQuery;
    FFailed: Boolean;
    /// <summary>Lässt CheckFolder einen Ordner im Arbeitsordner und einen daneben zu?</summary>
    FAllowsInside: Boolean;
    FAllowsOutside: Boolean;
    /// <summary>Ruft run_corpus mit AArguments (JSON-Text) auf; False bei einem Fehler des Werkzeugs.</summary>
    function Invoke(const AArguments: string; out AText: string): Boolean;
    /// <summary>AFileName als JSON-Text.</summary>
    function Quoted(const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Pfade kommen aufgelöst an, status und cancel sind ohne Angabe False.</summary>
    [Test]
    procedure PassesArguments;
    /// <summary>Außerhalb des Arbeitsbereichs: Fehler, der Host wird nicht gefragt.</summary>
    [Test]
    procedure RejectsPathsOutside;
    /// <summary>Ein Bibliothekspfad ist lesbar, aber kein Ort für die Liste: Der Lauf schreibt neben sie.</summary>
    [Test]
    procedure RejectsListInLibraryPath;
    /// <summary>Die Prüfung der Projektordner lässt nur den Arbeitsbereich zu.</summary>
    [Test]
    procedure ChecksProjectFolders;
    [Test]
    procedure FailedRunIsAToolError;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  Atlas.Tests.Files,
  Mcp.Contract.Errors,
  Mcp.Internals.Server,
  Mcp.Internals.Paths,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.Corpus;

type
  TFakeRun = reference to function(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string;

  /// <summary>Attrappe des Hosts: reicht die Anfrage an den Test.</summary>
  TFakeCorpus = class(TInterfacedObject, IMcpCorpus)
  private
    FOnRun: TFakeRun;
  public
    constructor Create(const AOnRun: TFakeRun);
    function Run(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string;
  end;

constructor TFakeCorpus.Create(const AOnRun: TFakeRun);
begin
  inherited Create;
  FOnRun := AOnRun;
end;

function TFakeCorpus.Run(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string;
begin
  Result := FOnRun(AQuery, AFailed);
end;

/// <summary>True, wenn ACheck AFolder ohne Werkzeugfehler annimmt.</summary>
function Allows(const ACheck: TProc<string>; const AFolder: string): Boolean;
begin
  try
    ACheck(AFolder);
    Result := True;
  except
    on EMcpToolError do
      Result := False;
  end;
end;

{ TMcpCorpusToolTests }

procedure TMcpCorpusToolTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCorpusTool' + IntToStr(Random(1000000)));
  FRoot := TPath.Combine(FFolder, 'Arbeit');
  FLibrary := TPath.Combine(FFolder, 'Bibliothek');
  TDirectory.CreateDirectory(FRoot);
  TDirectory.CreateDirectory(FLibrary);
  FCalls := 0;
  FFailed := False;
end;

procedure TMcpCorpusToolTests.TearDown;
begin
  FQuery := Default(TMcpCorpusQuery);
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
  FRoot := '';
  FLibrary := '';
end;

function TMcpCorpusToolTests.Quoted(const AFileName: string): string;
begin
  Result := '"' + AFileName.Replace('\', '\\') + '"';
end;

function TMcpCorpusToolTests.Invoke(const AArguments: string; out AText: string): Boolean;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mArguments: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Root := FRoot;
    mContext.Guard := TMcpPathGuard.Create(FRoot,
      function: TArray<string>
      begin
        Result := TArray<string>.Create(FLibrary);
      end);
    try
      mContext.Adapters.Corpus := TFakeCorpus.Create(
        function(const AQuery: TMcpCorpusQuery; out AFailed: Boolean): string
        begin
          Inc(FCalls);
          FQuery := AQuery;
          FAllowsInside := Allows(AQuery.CheckFolder, TPath.Combine(FRoot, 'Eigen'));
          FAllowsOutside := Allows(AQuery.CheckFolder, TPath.Combine(FFolder, 'Fremd'));
          AFailed := FFailed;
          Result := 'Antwort';
        end);
      RegisterCorpusTool(mContext);
      mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
      try
        Result := mServer.InvokeTool('run_corpus', mArguments, AText);
      finally
        mArguments.Free;
      end;
    finally
      mContext.Guard.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TMcpCorpusToolTests.PassesArguments;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{"list":"korpus.json","compare":' + Quoted(TPath.Combine(FLibrary, 'alt.run.json')) + '}',
    mText), mText);
  Assert.AreEqual('Antwort', mText);
  Assert.AreEqual(TPath.Combine(FRoot, 'korpus.json'), FQuery.ListFile);
  Assert.AreEqual(TPath.Combine(FLibrary, 'alt.run.json'), FQuery.CompareFile);
  Assert.IsFalse(FQuery.StatusOnly, 'status');
  Assert.IsFalse(FQuery.Cancel, 'cancel');
  Assert.IsTrue(Invoke('{"status":true}', mText), mText);
  Assert.IsTrue(FQuery.StatusOnly);
  Assert.AreEqual('', FQuery.ListFile);
  Assert.IsTrue(Invoke('{"cancel":true}', mText), mText);
  Assert.IsTrue(FQuery.Cancel);
end;

procedure TMcpCorpusToolTests.RejectsPathsOutside;
var
  mText: string;
begin
  Assert.IsFalse(Invoke('{"list":' + Quoted(TPath.Combine(FFolder, 'korpus.json')) + '}', mText));
  Assert.Contains(mText, 'korpus.json');
  Assert.IsFalse(Invoke('{"list":"korpus.json","compare":"../alt.run.json"}', mText));
  Assert.Contains(mText, 'alt.run.json');
  Assert.AreEqual(0, FCalls);
end;

procedure TMcpCorpusToolTests.RejectsListInLibraryPath;
var
  mText: string;
begin
  Assert.IsFalse(Invoke('{"list":' + Quoted(TPath.Combine(FLibrary, 'korpus.json')) + '}', mText));
  Assert.Contains(mText, FRoot);
  Assert.AreEqual(0, FCalls);
end;

procedure TMcpCorpusToolTests.ChecksProjectFolders;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{"list":"korpus.json"}', mText), mText);
  Assert.IsTrue(FAllowsInside, 'im Arbeitsordner');
  Assert.IsFalse(FAllowsOutside, 'daneben');
end;

procedure TMcpCorpusToolTests.FailedRunIsAToolError;
var
  mText: string;
begin
  FFailed := True;
  Assert.IsFalse(Invoke('{"status":true}', mText));
  Assert.AreEqual('Antwort', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCorpusToolTests);

end.
