unit Atlas.IDE.Debugger.Debug.Hosting.ServerRequests.Tests;

// Anfragen des Debuggers an den Server (#4713): über Base statt in eigenen Threads, Antwort nur, solange der Teil lebt.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.ServerRequests;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugServerRequestsTests = class
  private
    FRequests: TAtlasIdeDebugRequests;
    FAccept: Boolean;
    FSent: string;
    FDone: TProc<string>;
    FCancelled: TFunc<Boolean>;
    FAnswers: string;
    /// <summary>Statt Base: merkt sich die Anfrage.</summary>
    function Runner: TAtlasDebugRequestRunner;
    /// <summary>Schickt eine Anfrage und schreibt ihre Antwort nach FAnswers.</summary>
    function Ask: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswerArrivesAsJson;
    [Test]
    procedure NoAnswerIsNil;
    [Test]
    procedure NothingArrivesAfterFree;
    [Test]
    procedure WithoutServerNotStarted;
    /// <summary>Wächter: Kein Teil des Debuggers startet einen eigenen Thread, das Anhalten des Servers wüsste nichts
    /// von ihm.</summary>
    [Test]
    procedure NoOwnThreadsInDebugger;
  end;

implementation

uses
  System.JSON,
  System.IOUtils;

{ TAtlasDebugServerRequestsTests }

procedure TAtlasDebugServerRequestsTests.Setup;
begin
  FAccept := True;
  FRequests := TAtlasIdeDebugRequests.Create(Runner());
end;

procedure TAtlasDebugServerRequestsTests.TearDown;
begin
  FreeAndNil(FRequests);
  FDone := nil;
  FCancelled := nil;
  FSent := '';
  FAnswers := '';
end;

function TAtlasDebugServerRequestsTests.Runner: TAtlasDebugRequestRunner;
begin
  Result :=
    function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean
    begin
      FSent := AMethod + ' ' + AParamsJson + ' ' + IntToStr(ATimeoutMs);
      FCancelled := ACancelled;
      FDone := ADone;
      Result := FAccept;
    end;
end;

function TAtlasDebugServerRequestsTests.Ask: Boolean;
begin
  Result := FRequests.Ask('atlas/x', TJSONObject.Create(TJSONPair.Create('name', 'Ä')), 50,
    procedure(const AAnswer: TJSONValue)
    begin
      if AAnswer = nil then
      begin
        FAnswers := FAnswers + '(nil)';
      end
      else
      begin
        FAnswers := FAnswers + AAnswer.ToJSON([]);
      end;
    end);
end;

procedure TAtlasDebugServerRequestsTests.AnswerArrivesAsJson;
begin
  Assert.IsTrue(Ask);
  Assert.AreEqual('atlas/x {"name":"Ä"} 50', FSent);
  Assert.IsFalse(FCancelled());
  FDone('{"a":1}');
  Assert.AreEqual('{"a":1}', FAnswers);
end;

procedure TAtlasDebugServerRequestsTests.NoAnswerIsNil;
begin
  Assert.IsTrue(Ask);
  FDone('');
  Assert.AreEqual('(nil)', FAnswers);
end;

procedure TAtlasDebugServerRequestsTests.NothingArrivesAfterFree;
begin
  Assert.IsTrue(Ask);
  FreeAndNil(FRequests);
  Assert.IsTrue(FCancelled(), 'der Server muss nicht weiterrechnen');
  FDone('{"a":1}');
  Assert.AreEqual('', FAnswers);
end;

procedure TAtlasDebugServerRequestsTests.WithoutServerNotStarted;
begin
  FAccept := False;
  Assert.IsFalse(Ask);
  FreeAndNil(FRequests);
  FRequests := TAtlasIdeDebugRequests.Create(nil);
  Assert.IsFalse(Ask, 'ohne Dienst von Base');
  Assert.AreEqual('', FAnswers);
end;

/// <summary>Ordner mit den Quelltexten des Debuggers über dem Testprogramm; '' ohne.</summary>
function DebuggerSources: string;
const
  cFolder = 'Packages' + PathDelim + 'Atlas.IDE.Debugger' + PathDelim + 'Source';
var
  mFolder: string;
begin
  mFolder := ExtractFileDir(ParamStr(0));
  while not TDirectory.Exists(TPath.Combine(mFolder, cFolder)) do
  begin
    if ExtractFileDir(mFolder) = mFolder then
    begin
      Result := '';
      Exit;
    end;
    mFolder := ExtractFileDir(mFolder);
  end;
  Result := TPath.Combine(mFolder, cFolder);
end;

procedure TAtlasDebugServerRequestsTests.NoOwnThreadsInDebugger;
var
  mFolder, mFileName, mOffenders: string;
begin
  mFolder := DebuggerSources;
  if mFolder = '' then
  begin
    // Quelltexte nicht gefunden; Prüfung übersprungen
    Exit;
  end;
  mOffenders := '';
  for mFileName in TDirectory.GetFiles(mFolder, '*.pas', TSearchOption.soAllDirectories) do
  begin
    if TFile.ReadAllText(mFileName, TEncoding.UTF8).Contains('CreateAnonymousThread') then
    begin
      mOffenders := mOffenders + ' ' + ExtractFileName(mFileName);
    end;
  end;
  Assert.AreEqual('', mOffenders, 'Serveranfragen über TAtlasIdeDebugRequests stellen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugServerRequestsTests);

end.
