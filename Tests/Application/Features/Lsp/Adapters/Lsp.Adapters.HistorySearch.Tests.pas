unit Lsp.Adapters.HistorySearch.Tests;

// Tests der Befehle atlas.server.searchHistory und atlas.server.historyChange (#2289): Anfrage aus den Argumenten,
// Umfang (Unit oder ganzes Repository), Fortsetzen in Zeitscheiben, Antwort ohne Git und ohne Versionsverwaltung,
// Unterschied einer Datei in einem Commit mit der Stelle des Suchtexts, auch über eine Umbenennung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.History.Contract,
  Lsp.Adapters.HistorySearch;

type
  /// <summary>Versionsverwaltung der Tests: merkt die Anfrage und gibt feste Commits und Texte zurück.</summary>
  THistoryFakeVcs = class(TInterfacedObject, ISymbolHistoryVcs, ITextHistoryVcs)
  public
    FKind: THotspotVcsKind;
    FRoot: string;
    FQuery: TTextHistoryQuery;
    FResult: TTextHistoryResult;
    FFound: Boolean;
    FFiles: TArray<THotspotFileChange>;
    FBefore: string;
    FAfter: string;
    function Kind: THotspotVcsKind;
    function Root: string;
    function Head: string;
    function LineLog(const APath, ARevision: string; AFirstLine, ALastLine, AMaxCount: Integer;
      out ACommits: TArray<TSymbolLineCommit>): Boolean;
    function CommitFiles(const ARevision: string; out AFiles: TArray<THotspotFileChange>): Boolean;
    /// <summary>FBefore bzw. FAfter; Src/Neu.pas gibt es davor nicht, Fehlt.pas nie.</summary>
    function TextAt(const APath, ARevision: string; ABefore: Boolean; out AText: string): THotspotTextState;
    function TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
  end;

  [TestFixture]
  TLspHistorySearchTests = class
  private
    FFake: THistoryFakeVcs;
    FVcs: ISymbolHistoryVcs;
    FAsked: string;
    FReason: string;
    FTimeoutMs: Cardinal;
    function NewSearch: TLspHistorySearch;
    /// <summary>Antwort von atlas.server.searchHistory bzw. mit AChange von atlas.server.historyChange.</summary>
    function Run(const AArgument: string; AChange: Boolean): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnitScopeSearchesTheFile;
    [Test]
    procedure ProjectScopeSearchesTheRepository;
    [Test]
    procedure RequestCarriesOptionsAndContinuation;
    /// <summary>git endet, bevor der Server die Anfrage abbricht; ohne Zeitlimit gilt keine Grenze.</summary>
    [Test]
    procedure RequestEndsBeforeTheWatchdog;
    [Test]
    procedure MissingTextIsAnError;
    [Test]
    procedure WithoutVersionControlTheReasonAnswers;
    [Test]
    procedure SubversionIsNotSearched;
    [Test]
    procedure FailedSearchIsNamed;
    [Test]
    procedure ChangePointsAtTheText;
    [Test]
    procedure ChangeWithoutTextPointsAtTheFirstChange;
    [Test]
    procedure ChangeFollowsRename;
    [Test]
    procedure ChangeOfUnknownFileIsNotFound;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris;

const
  cRevision = 'a91c2f0a91c2f0a91c2f0a91c2f0a91c2f0a91c2';
  /// <summary>Zeile 1 und Zeile 5 ändern sich, der Suchtext steht in Zeile 5.</summary>
  cBefore = 'unit uAlt;'#10'eins'#10'zwei'#10'drei'#10'  Application.ProcessMessages;'#10'vier'#10;
  cAfter = 'unit uNeu;'#10'eins'#10'zwei'#10'drei'#10'  Sleep(1);'#10'vier'#10;

function RootFolder: string;
begin
  {$IFDEF MSWINDOWS}
  Result := 'C:\repo';
  {$ELSE}
  Result := '/repo';
  {$ENDIF}
end;

/// <summary>Uri der Datei APath ("/" als Trenner) unter der Wurzel der Tests.</summary>
function UriOf(const APath: string): string;
begin
  Result := TDocumentUris.FromPath(IncludeTrailingPathDelimiter(RootFolder) + APath.Replace('/', PathDelim));
end;

/// <summary>Voller Name der Datei AName im Ordner Src, wie er aus ihrer Uri entsteht (Laufwerksbuchstabe klein).
/// </summary>
function SourceFile(const AName: string): string;
begin
  Result := TDocumentUris.ToPath(UriOf('Src/' + AName));
end;

{ THistoryFakeVcs }

function THistoryFakeVcs.Kind: THotspotVcsKind;
begin
  Result := FKind;
end;

function THistoryFakeVcs.Root: string;
begin
  Result := FRoot;
end;

function THistoryFakeVcs.Head: string;
begin
  Result := cRevision;
end;

function THistoryFakeVcs.LineLog(const APath, ARevision: string; AFirstLine, ALastLine, AMaxCount: Integer;
  out ACommits: TArray<TSymbolLineCommit>): Boolean;
begin
  ACommits := nil;
  Result := False;
end;

function THistoryFakeVcs.CommitFiles(const ARevision: string; out AFiles: TArray<THotspotFileChange>): Boolean;
begin
  AFiles := FFiles;
  Result := True;
end;

function THistoryFakeVcs.TextAt(const APath, ARevision: string; ABefore: Boolean;
  out AText: string): THotspotTextState;
begin
  AText := '';
  Result := THotspotTextState.Missing;
  if (APath = 'Fehlt.pas') or (ABefore and (APath = 'Src/Neu.pas')) then
  begin
    Exit;
  end;
  Result := THotspotTextState.Found;
  AText := FAfter;
  if ABefore then
  begin
    AText := FBefore;
  end;
end;

function THistoryFakeVcs.TextLog(const AQuery: TTextHistoryQuery; out AResult: TTextHistoryResult): Boolean;
begin
  FQuery := AQuery;
  AResult := FResult;
  Result := FFound;
end;

{ TLspHistorySearchTests }

procedure TLspHistorySearchTests.Setup;
var
  mCommit: TTextHistoryCommit;
begin
  FFake := THistoryFakeVcs.Create;
  FVcs := FFake;
  FFake.FKind := THotspotVcsKind.Git;
  FFake.FRoot := RootFolder;
  FFake.FFound := True;
  mCommit := Default(TTextHistoryCommit);
  mCommit.Revision := cRevision;
  mCommit.Author := 'Anna';
  mCommit.Summary := 'Suche im Hintergrund';
  mCommit.Removed := 1;
  FFake.FResult.Commits := [mCommit];
  FFake.FResult.Start := cRevision;
  FFake.FResult.Checked := 50;
  FFake.FResult.Total := 80;
  FFake.FResult.Stop := TTextHistoryStop.TimeLimit;
  FFake.FBefore := cBefore;
  FFake.FAfter := cAfter;
  FTimeoutMs := 10000;
  FAsked := '';
  FReason := '';
end;

procedure TLspHistorySearchTests.TearDown;
begin
  FVcs := nil;
  FFake := nil;
  FAsked := '';
  FReason := '';
end;

function TLspHistorySearchTests.NewSearch: TLspHistorySearch;
var
  mSelf: TLspHistorySearchTests;
begin
  mSelf := Self;
  Result := TLspHistorySearch.Create(
    function(const AFileName: string; out AVcs: ISymbolHistoryVcs; out AError: string): Boolean
    begin
      mSelf.FAsked := AFileName;
      AVcs := mSelf.FVcs;
      AError := mSelf.FReason;
      Result := AError = '';
    end,
    function: Cardinal
    begin
      Result := mSelf.FTimeoutMs;
    end);
end;

function TLspHistorySearchTests.Run(const AArgument: string; AChange: Boolean): string;
var
  mSearch: TLspHistorySearch;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mAnswer := nil;
  mSearch := NewSearch;
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue(AArgument));
    if AChange then
    begin
      mAnswer := mSearch.Change(mArguments);
    end
    else
    begin
      mAnswer := mSearch.Execute(mArguments);
    end;
    Result := mAnswer.ToJSON([]);
  finally
    mAnswer.Free;
    mArguments.Free;
    mSearch.Free;
  end;
end;

procedure TLspHistorySearchTests.UnitScopeSearchesTheFile;
var
  mAnswer: string;
begin
  mAnswer := Run('{"text": "ProcessMessages", "scope": "unit", "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.AreEqual('Src/uMain.pas', FFake.FQuery.Path);
  Assert.AreEqual(SourceFile('uMain.pas'), FAsked);
  Assert.AreEqual('ProcessMessages', FFake.FQuery.Text);
  Assert.IsTrue(mAnswer.Contains('"vcs":true'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"checked":50'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"stop":"timeLimit"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"author":"Anna"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"lastRemoved":"' + cRevision + '"'), mAnswer);
end;

procedure TLspHistorySearchTests.ProjectScopeSearchesTheRepository;
begin
  Run('{"text": "ProcessMessages", "scope": "project", "uri": "' + UriOf('Src/App.dproj') + '"}', False);
  Assert.AreEqual('', FFake.FQuery.Path, 'Projekt: ganzes Repository');
  Assert.AreEqual(SourceFile('App.dproj'), FAsked);
end;

procedure TLspHistorySearchTests.RequestCarriesOptionsAndContinuation;
begin
  Run('{"text": "Queue\\(nil", "mode": "regex", "ignoreCase": true, "firstParent": true, "limit": 40, "start": "' +
    cRevision + '", "skip": 50, "part": 25, "timeLimitMs": 1500, "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.AreEqual(Ord(TTextHistoryMode.Regex), Ord(FFake.FQuery.Mode));
  Assert.IsTrue(FFake.FQuery.IgnoreCase);
  Assert.IsTrue(FFake.FQuery.FirstParent);
  Assert.AreEqual(40, FFake.FQuery.Limit);
  Assert.AreEqual(cRevision, FFake.FQuery.Start);
  Assert.AreEqual(50, FFake.FQuery.Skip);
  Assert.AreEqual(25, FFake.FQuery.PartSize);
  Assert.AreEqual(1500, FFake.FQuery.TimeLimitMs);
  Assert.IsTrue(Assigned(FFake.FQuery.Cancelled), 'Abbruch der Anfrage erreicht die Suche');
end;

procedure TLspHistorySearchTests.RequestEndsBeforeTheWatchdog;
begin
  Run('{"text": "x", "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.AreEqual(8000, FFake.FQuery.RequestLimitMs);
  FTimeoutMs := 0;
  Run('{"text": "x", "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.AreEqual(0, FFake.FQuery.RequestLimitMs);
end;

procedure TLspHistorySearchTests.MissingTextIsAnError;
var
  mSelf: TLspHistorySearchTests;
begin
  mSelf := Self;
  Assert.WillRaise(
    procedure
    begin
      mSelf.Run('{"uri": "' + UriOf('Src/uMain.pas') + '"}', False);
    end, EJsonRpcError);
end;

procedure TLspHistorySearchTests.WithoutVersionControlTheReasonAnswers;
var
  mAnswer: string;
begin
  FReason := 'liegt in keinem Git-Repository';
  mAnswer := Run('{"text": "x", "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.IsTrue(mAnswer.Contains('"vcs":false'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('liegt in keinem Git-Repository'), mAnswer);
end;

procedure TLspHistorySearchTests.SubversionIsNotSearched;
var
  mAnswer: string;
begin
  FFake.FKind := THotspotVcsKind.Svn;
  mAnswer := Run('{"text": "x", "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.IsTrue(mAnswer.Contains('"vcs":false'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('SVN'), mAnswer);
  Assert.AreEqual('', FFake.FQuery.Text, 'nicht gesucht');
end;

procedure TLspHistorySearchTests.FailedSearchIsNamed;
var
  mAnswer: string;
begin
  FFake.FFound := False;
  FFake.FResult := Default(TTextHistoryResult);
  FFake.FResult.Error := 'fatal: bad object';
  mAnswer := Run('{"text": "x", "uri": "' + UriOf('Src/uMain.pas') + '"}', False);
  Assert.IsTrue(mAnswer.Contains('"vcs":true'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"failed":true'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('fatal: bad object'), mAnswer);
end;

procedure TLspHistorySearchTests.ChangePointsAtTheText;
var
  mAnswer: TJSONObject;
  mLines: TArray<string>;
begin
  mAnswer := TJsonRead.ParseObject(Run('{"revision": "' + cRevision + '", "path": "Src/uMain.pas", "uri": "' +
    UriOf('Src/uMain.pas') + '", "text": "processmessages", "ignoreCase": true}', True));
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'found'));
    mLines := TJsonRead.Strings(mAnswer, 'lines');
    Assert.AreEqual('-  Application.ProcessMessages;', mLines[TJsonRead.Int(mAnswer, 'line')]);
    Assert.IsTrue(string.Join(#10, mLines).Contains('+  Sleep(1);'), 'neuer Text steht dabei');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspHistorySearchTests.ChangeWithoutTextPointsAtTheFirstChange;
var
  mAnswer: TJSONObject;
  mLines: TArray<string>;
begin
  mAnswer := TJsonRead.ParseObject(Run('{"revision": "' + cRevision + '", "path": "Src/uMain.pas", "uri": "' +
    UriOf('Src/uMain.pas') + '"}', True));
  try
    mLines := TJsonRead.Strings(mAnswer, 'lines');
    Assert.AreEqual('-unit uAlt;', mLines[TJsonRead.Int(mAnswer, 'line')]);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspHistorySearchTests.ChangeFollowsRename;
var
  mFile: THotspotFileChange;
  mAnswer: string;
begin
  mFile := Default(THotspotFileChange);
  mFile.Path := 'Src/Neu.pas';
  mFile.OldPath := 'Src/Alt.pas';
  FFake.FFiles := [mFile];
  mAnswer := Run('{"revision": "' + cRevision + '", "path": "Src/Neu.pas", "uri": "' + UriOf('Src/uMain.pas') + '"}',
    True);
  Assert.IsTrue(mAnswer.Contains('"oldPath":"Src/Alt.pas"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"-unit uAlt;"'), 'Text unter dem alten Namen: ' + mAnswer);
  Assert.IsFalse(mAnswer.Contains('"+eins"'), 'nicht alles neu: ' + mAnswer);
end;

procedure TLspHistorySearchTests.ChangeOfUnknownFileIsNotFound;
var
  mAnswer: string;
begin
  mAnswer := Run('{"revision": "' + cRevision + '", "path": "Fehlt.pas", "uri": "' + UriOf('Src/uMain.pas') + '"}',
    True);
  Assert.IsTrue(mAnswer.Contains('"found":false'), mAnswer);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspHistorySearchTests);

end.
