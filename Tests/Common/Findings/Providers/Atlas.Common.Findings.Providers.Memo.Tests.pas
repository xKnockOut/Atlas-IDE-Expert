unit Atlas.Common.Findings.Providers.Memo.Tests;

// Treffer der Prüfregeln je Datei und Text (2.0-stable): Die Diagnose legt ab, die Code-Aktion liest am selben Text
// und rechnet die Regeln nicht noch einmal; ohne abgelegte Treffer rechnet sie nur für source.fixAll selbst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleFindingsMemoTests = class
  public
    [Test]
    procedure GivesFindingsForSameText;
    [Test]
    procedure MissesForOtherTextOrFile;
    [Test]
    procedure FileNameIgnoresCase;
    [Test]
    procedure DropsLeastRecentlyUsed;
    /// <summary>Die Projektprüfung legt die Treffer vieler ungeöffneter Dateien ab; die geöffnete Datei behält ihren
    /// Eintrag, sonst findet die Korrektur aus dem Befund-Hover nichts mehr.</summary>
    [Test]
    procedure KeepsOpenFileWhileClosedFilesFill;
    /// <summary>Sind alle Einträge geöffnet, fällt wieder der am längsten nicht benutzte heraus.</summary>
    [Test]
    procedure DropsOldestOpenFileWhenAllAreOpen;
    [Test]
    procedure HandsOutCopies;
    [Test]
    procedure DiagnosticsFillMemo;
    [Test]
    procedure CodeActionReadsMemo;
    /// <summary>Ohne abgelegte Treffer und ohne laufenden Lauf: kein eigener Lauf, keine Aktionen der Regeln.
    /// </summary>
    [Test]
    procedure CodeActionWithoutMemoRunsNoRules;
    /// <summary>source.fixAll rechnet selbst und legt ab.</summary>
    [Test]
    procedure FixAllFillsMemo;
    [Test]
    procedure AwaitGivesStoredFindings;
    [Test]
    procedure AwaitWithoutRunGivesNothing;
    [Test]
    procedure AwaitWaitsForRunningRun;
    [Test]
    procedure AwaitEndsWhenCancelled;
    /// <summary>#1761: Ein zweiter Aufrufer am selben Text wartet auf den laufenden Lauf, statt selbst zu rechnen.
    /// </summary>
    [Test]
    procedure ObtainWaitsForRunningRun;
    /// <summary>Das Warten endet mit ACancelled; der laufende Lauf legt trotzdem ab.</summary>
    [Test]
    procedure ObtainWaitEndsWhenCancelled;
    /// <summary>Scheitert ein Lauf, rechnet der nächste Aufrufer selbst.</summary>
    [Test]
    procedure ObtainAfterFailedRunComputes;
    /// <summary>Nach geänderten Einstellungen oder geändertem Index rechnet Obtain neu, obwohl der Text gleich blieb;
    /// Glühbirne und Hover (TryGet, Await) sehen bis dahin die alten Treffer.</summary>
    [Test]
    procedure ObtainComputesAgainAfterExpire;
    /// <summary>Ein Lauf, der bei Expire schon rechnet, hat noch den alten Stand gelesen.</summary>
    [Test]
    procedure RunStartedBeforeExpireIsOld;
    /// <summary>#4620: Endet der Lauf zum alten Text nach dem zum neuen, bleiben die neueren Treffer
    /// abgelegt.</summary>
    [Test]
    procedure LateRunKeepsNewerFindings;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Rules.Internals.Builtin,
  Lsp.Providers.SyntaxDiagnostics,
  Rules.Contract.CheckContext,
  Lsp.Adapters.CodeActions,
  Atlas.Tests.LspRules,
  Atlas.Common.Findings.Contract.Memo,
  Atlas.Common.Findings.Providers.Memo,
  Atlas.Common.Findings.Contract;

const
  cLB = #13#10;
  cFileName = 'C:\P\Haupt.pas';
  cText = 'program Haupt;' + cLB + 'begin' + cLB + '  A := 1;' + cLB + 'end.';

/// <summary>Ein Treffer der Regel ARuleId in Zeile ALine mit einer Korrektur ATitle.</summary>
function Finding(const ARuleId: string; ALine: Integer; const ATitle: string): TRuleFinding;
var
  mFix: TRuleFix;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Range := TTextRange.Create(ALine, 0, ALine, 4);
  Result.Message := 'Meldung';
  mFix := Default(TRuleFix);
  mFix.Title := ATitle;
  Result.Fixes := [mFix];
end;

/// <summary>Regelumfeld mit allen Regeln, Datei und AMemo.</summary>
function RulesWith(const AMemo: IRuleFindingsMemo): TRuleCheckContext;
begin
  Result := Default(TRuleCheckContext);
  Result.Rules := BuiltinRules;
  Result.Settings := TServerSettings.Default;
  Result.RelativePath := 'Haupt.pas';
  Result.FileName := cFileName;
  Result.Memo := AMemo;
end;

/// <summary>Titel aller Code-Aktionen in Zeile ALine von cText, mit "|" getrennt.</summary>
function ActionTitles(const AMemo: IRuleFindingsMemo; ALine: Integer; const AOnly: string): string; overload;
var
  mStore: IDocumentStore;
  mActions: TLspCodeActions;
  mDispatcher: TJsonRpcDispatcher;
  mUri: string;
  mRequest, mResponse: TJSONObject;
  mItem: TJSONValue;
  mProvider: TRuleContextProvider;
begin
  mStore := TDocumentStore.Create;
  mUri := TDocumentUris.FromPath(cFileName);
  mStore.Open(mUri, 'delphi', 1, cText);
  mProvider :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := RulesWith(AMemo);
      Result := True;
    end;
  mActions := nil;
  mDispatcher := nil;
  try
    mActions := TLspCodeActions.Create(mStore, nil, TTestLspRules.Actions(mProvider));
    mDispatcher := TJsonRpcDispatcher.Create;
    mActions.Attach(mDispatcher);
    mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":1,"method":"textDocument/codeAction",' +
      '"params":{"textDocument":{"uri":"' + mUri.Replace('\', '\\') + '"},"range":{"start":{"line":' +
      IntToStr(ALine) + ',"character":0},"end":{"line":' + IntToStr(ALine) +
      ',"character":0}},"context":{"diagnostics":[]' + AOnly + '}}}') as TJSONObject;
    try
      mResponse := mDispatcher.DispatchMessage(mRequest);
    finally
      mRequest.Free;
    end;
    try
      Result := '';
      for mItem in mResponse.GetValue('result') as TJSONArray do
      begin
        Result := Result + (mItem as TJSONObject).GetValue('title').Value + '|';
      end;
    finally
      mResponse.Free;
    end;
  finally
    mDispatcher.Free;
    mActions.Free;
  end;
end;

function ActionTitles(const AMemo: IRuleFindingsMemo; ALine: Integer): string; overload;
begin
  Result := ActionTitles(AMemo, ALine, '');
end;

{ TRuleFindingsMemoTests }

procedure TRuleFindingsMemoTests.GivesFindingsForSameText;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Put(cFileName, cText, [Finding('regel-a', 2, 'Korrektur A')]);
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('regel-a', mFound[0].RuleId);
end;

procedure TRuleFindingsMemoTests.MissesForOtherTextOrFile;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Put(cFileName, cText, [Finding('regel-a', 2, 'Korrektur A')]);
  Assert.IsFalse(mMemo.TryGet(cFileName, cText + ' ', mFound), 'anderer Text');
  Assert.AreEqual(0, Integer(Length(mFound)));
  Assert.IsFalse(mMemo.TryGet('C:\P\Andere.pas', cText, mFound), 'andere Datei');
end;

procedure TRuleFindingsMemoTests.FileNameIgnoresCase;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Put(cFileName, cText, [Finding('regel-a', 2, 'Korrektur A')]);
  Assert.IsTrue(mMemo.TryGet(UpperCase(cFileName), cText, mFound));
  // Ein neuer Lauf ersetzt den Eintrag derselben Datei.
  mMemo.Put(LowerCase(cFileName), cText, nil);
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound));
  Assert.AreEqual(0, Integer(Length(mFound)));
end;

procedure TRuleFindingsMemoTests.DropsLeastRecentlyUsed;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
  mIndex: Integer;
begin
  mMemo := TRuleFindingsMemo.Create;
  for mIndex := 1 to TRuleFindingsMemo.cMaxEntries do
  begin
    mMemo.Put(Format('C:\P\U%d.pas', [mIndex]), cText, nil);
  end;
  // U1 benutzt, U2 ist damit der älteste.
  Assert.IsTrue(mMemo.TryGet('C:\P\U1.pas', cText, mFound));
  mMemo.Put('C:\P\Neu.pas', cText, nil);
  Assert.IsTrue(mMemo.TryGet('C:\P\U1.pas', cText, mFound), 'zuletzt benutzt bleibt');
  Assert.IsFalse(mMemo.TryGet('C:\P\U2.pas', cText, mFound), 'ältester fällt heraus');
  Assert.IsTrue(mMemo.TryGet('C:\P\Neu.pas', cText, mFound));
end;

/// <summary>Nur cFileName ist geöffnet.</summary>
function OnlyMainOpen(const AFileName: string): Boolean;
begin
  Result := SameText(AFileName, cFileName);
end;

function AllOpen(const AFileName: string): Boolean;
begin
  Result := AFileName <> '';
end;

procedure TRuleFindingsMemoTests.KeepsOpenFileWhileClosedFilesFill;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
  mIndex: Integer;
begin
  mMemo := TRuleFindingsMemo.CreateForOpenFiles(OnlyMainOpen);
  mMemo.Put(cFileName, cText, [Finding('regel-a', 2, 'Korrektur A')]);
  for mIndex := 1 to 2 * TRuleFindingsMemo.cMaxEntries do
  begin
    mMemo.Put(Format('C:\P\U%d.pas', [mIndex]), cText, nil);
  end;
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound), 'geöffnete Datei bleibt');
  Assert.AreEqual('regel-a', mFound[0].RuleId);
  Assert.IsTrue(mMemo.TryGet(Format('C:\P\U%d.pas', [2 * TRuleFindingsMemo.cMaxEntries]), cText, mFound),
    'zuletzt abgelegte ungeöffnete Datei bleibt');
  Assert.IsFalse(mMemo.TryGet('C:\P\U1.pas', cText, mFound), 'älteste ungeöffnete fällt heraus');
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.DropsOldestOpenFileWhenAllAreOpen;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
  mIndex: Integer;
begin
  mMemo := TRuleFindingsMemo.CreateForOpenFiles(AllOpen);
  for mIndex := 1 to TRuleFindingsMemo.cMaxEntries + 1 do
  begin
    mMemo.Put(Format('C:\P\U%d.pas', [mIndex]), cText, nil);
  end;
  Assert.IsFalse(mMemo.TryGet('C:\P\U1.pas', cText, mFound), 'ältester fällt heraus');
  Assert.IsTrue(mMemo.TryGet('C:\P\U2.pas', cText, mFound));
end;

procedure TRuleFindingsMemoTests.HandsOutCopies;
var
  mMemo: IRuleFindingsMemo;
  mFound, mAgain: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Put(cFileName, cText, [Finding('regel-a', 2, 'Korrektur A')]);
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound));
  mFound[0].RuleId := 'geaendert';
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mAgain));
  Assert.AreEqual('regel-a', mAgain[0].RuleId);
end;

procedure TRuleFindingsMemoTests.DiagnosticsFillMemo;
var
  mStore: IDocumentStore;
  mDocument: ITextDocument;
  mMemo: IRuleFindingsMemo;
  mParams: TJSONObject;
  mFound: TArray<TRuleFinding>;
begin
  mStore := TDocumentStore.Create;
  mDocument := mStore.Open(TDocumentUris.FromPath(cFileName), 'objectpascal', 1, cText);
  mMemo := TRuleFindingsMemo.Create;
  mParams := TLspSyntaxDiagnostics.BuildParams(mDocument, nil, '', TTestLspRules.Document(RulesWith(mMemo)));
  try
    Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound), 'die Diagnose legt ihre Treffer ab');
  finally
    mParams.Free;
  end;
end;

procedure TRuleFindingsMemoTests.CodeActionReadsMemo;
var
  mMemo: IRuleFindingsMemo;
begin
  mMemo := TRuleFindingsMemo.Create;
  // Diesen Treffer meldet keine Regel; erscheint seine Korrektur, kam er aus dem Memo.
  mMemo.Put(cFileName, cText, [Finding('aus-dem-memo', 2, 'Korrektur aus dem Memo')]);
  Assert.Contains(ActionTitles(mMemo, 2), 'Korrektur aus dem Memo');
end;

procedure TRuleFindingsMemoTests.CodeActionWithoutMemoRunsNoRules;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  ActionTitles(mMemo, 2);
  Assert.IsFalse(mMemo.TryGet(cFileName, cText, mFound), 'die Code-Aktion rechnet keinen eigenen Lauf');
end;

procedure TRuleFindingsMemoTests.FixAllFillsMemo;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  ActionTitles(mMemo, 2, ',"only":["source.fixAll"]');
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound), 'source.fixAll legt seinen Lauf ab');
end;

procedure TRuleFindingsMemoTests.AwaitGivesStoredFindings;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Put(cFileName, cText, [Finding('regel-a', 1, 'Korrektur')]);
  Assert.IsTrue(mMemo.Await(cFileName, cText, nil, mFound));
  Assert.AreEqual('regel-a', mFound[0].RuleId);
  Assert.IsFalse(mMemo.Await(cFileName, cText + ' ', nil, mFound), 'anderer Text');
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.AwaitWithoutRunGivesNothing;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  Assert.IsFalse(mMemo.Await(cFileName, cText, nil, mFound));
  Assert.AreEqual(0, Integer(Length(mFound)));
end;

/// <summary>Lauf, der auf AGo wartet und dann einen Treffer der Regel ARuleId liefert.</summary>
function GatedRun(AGo: TEvent; const ARuleId: string): TRuleFindingsRun;
begin
  Result :=
    function: TArray<TRuleFinding>
    begin
      AGo.WaitFor(10000);
      Result := [Finding(ARuleId, 1, 'Korrektur')];
    end;
end;

/// <summary>Lauf, der AStarted setzt, auf AGo wartet und dann einen Treffer der Regel ARuleId liefert.</summary>
function ObtainInThread(const AMemo: IRuleFindingsMemo; AStarted, AGo: TEvent; const ARuleId: string): TThread;
begin
  Result := TThread.CreateAnonymousThread(
    procedure
    begin
      AMemo.Obtain(cFileName, cText,
        function: TArray<TRuleFinding>
        begin
          AStarted.SetEvent;
          AGo.WaitFor(10000);
          Result := [Finding(ARuleId, 1, 'Korrektur')];
        end, nil);
    end);
  Result.FreeOnTerminate := False;
  Result.Start;
end;

procedure TRuleFindingsMemoTests.AwaitWaitsForRunningRun;
var
  mMemo: IRuleFindingsMemo;
  mStarted, mGo: TEvent;
  mThread: TThread;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mStarted := nil;
  mGo := nil;
  try
    mStarted := TEvent.Create(nil, True, False, '');
    mGo := TEvent.Create(nil, True, False, '');
    mThread := ObtainInThread(mMemo, mStarted, mGo, 'erster-lauf');
    try
      Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(10000)));
      TThread.CreateAnonymousThread(
        procedure
        begin
          Sleep(100);
          mGo.SetEvent;
        end).Start;
      Assert.IsTrue(mMemo.Await(cFileName, cText, nil, mFound));
      Assert.AreEqual('erster-lauf', mFound[0].RuleId);
      mThread.WaitFor;
    finally
      mThread.Free;
    end;
  finally
    mGo.Free;
    mStarted.Free;
  end;
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.AwaitEndsWhenCancelled;
var
  mMemo: IRuleFindingsMemo;
  mStarted, mGo: TEvent;
  mThread: TThread;
begin
  mMemo := TRuleFindingsMemo.Create;
  mStarted := nil;
  mGo := nil;
  try
    mStarted := TEvent.Create(nil, True, False, '');
    mGo := TEvent.Create(nil, True, False, '');
    mThread := ObtainInThread(mMemo, mStarted, mGo, 'erster-lauf');
    try
      Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(10000)));
      Assert.WillRaise(
        procedure
        var
          mFound: TArray<TRuleFinding>;
        begin
          mMemo.Await(cFileName, cText,
            function: Boolean
            begin
              Result := True;
            end, mFound);
        end, ERuleCheckCancelled);
      mGo.SetEvent;
      mThread.WaitFor;
    finally
      mThread.Free;
    end;
  finally
    mGo.Free;
    mStarted.Free;
  end;
end;

procedure TRuleFindingsMemoTests.ObtainWaitsForRunningRun;
var
  mMemo: IRuleFindingsMemo;
  mStarted, mGo: TEvent;
  mThread: TThread;
  mOwnRuns: Integer;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mStarted := nil;
  mGo := nil;
  try
    mStarted := TEvent.Create(nil, True, False, '');
    mGo := TEvent.Create(nil, True, False, '');
    mThread := ObtainInThread(mMemo, mStarted, mGo, 'erster-lauf');
    try
      Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(10000)));
      mOwnRuns := 0;
      // Der erste Lauf endet erst nach einer Weile; der zweite Aufrufer rechnet nicht selbst.
      TThread.CreateAnonymousThread(
        procedure
        begin
          Sleep(100);
          mGo.SetEvent;
        end).Start;
      mFound := mMemo.Obtain(cFileName, cText,
        function: TArray<TRuleFinding>
        begin
          Inc(mOwnRuns);
          Result := nil;
        end, nil);
      Assert.AreEqual(0, mOwnRuns);
      Assert.AreEqual(1, Integer(Length(mFound)));
      Assert.AreEqual('erster-lauf', mFound[0].RuleId);
      mThread.WaitFor;
    finally
      mThread.Free;
    end;
  finally
    mGo.Free;
    mStarted.Free;
  end;
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.ObtainWaitEndsWhenCancelled;
var
  mMemo: IRuleFindingsMemo;
  mStarted, mGo: TEvent;
  mThread: TThread;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mStarted := nil;
  mGo := nil;
  try
    mStarted := TEvent.Create(nil, True, False, '');
    mGo := TEvent.Create(nil, True, False, '');
    mThread := ObtainInThread(mMemo, mStarted, mGo, 'erster-lauf');
    try
      Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(10000)));
      Assert.WillRaise(
        procedure
        begin
          mMemo.Obtain(cFileName, cText, GatedRun(mGo, 'zweiter-lauf'),
            function: Boolean
            begin
              Result := True;
            end);
        end, ERuleCheckCancelled);
      mGo.SetEvent;
      mThread.WaitFor;
    finally
      mThread.Free;
    end;
  finally
    mGo.Free;
    mStarted.Free;
  end;
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound), 'der laufende Lauf legt ab');
  Assert.AreEqual('erster-lauf', mFound[0].RuleId);
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.ObtainAfterFailedRunComputes;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  Assert.WillRaise(
    procedure
    begin
      mMemo.Obtain(cFileName, cText,
        function: TArray<TRuleFinding>
        begin
          raise ERuleCheckCancelled.Create('abgebrochen');
        end, nil);
    end, ERuleCheckCancelled);
  Assert.IsFalse(mMemo.TryGet(cFileName, cText, mFound), 'ein abgebrochener Lauf legt nichts ab');
  mFound := mMemo.Obtain(cFileName, cText,
    function: TArray<TRuleFinding>
    begin
      Result := [Finding('zweiter-lauf', 1, 'Korrektur')];
    end, nil);
  Assert.AreEqual('zweiter-lauf', mFound[0].RuleId);
  mFound := nil;
end;

/// <summary>Lauf mit einem Treffer ARuleId.</summary>
function RunWith(const ARuleId: string): TRuleFindingsRun;
begin
  Result :=
    function: TArray<TRuleFinding>
    begin
      Result := [Finding(ARuleId, 1, 'Korrektur')];
    end;
end;

procedure TRuleFindingsMemoTests.ObtainComputesAgainAfterExpire;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Put(cFileName, cText, [Finding('alt', 1, 'Korrektur')]);
  mMemo.Expire;
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound));
  Assert.AreEqual('alt', mFound[0].RuleId);
  Assert.IsTrue(mMemo.Await(cFileName, cText, nil, mFound));
  Assert.AreEqual('alt', mFound[0].RuleId);
  mFound := mMemo.Obtain(cFileName, cText, RunWith('neu'), nil);
  Assert.AreEqual('neu', mFound[0].RuleId);
  mFound := mMemo.Obtain(cFileName, cText, RunWith('noch einmal'), nil);
  Assert.AreEqual('neu', mFound[0].RuleId, 'gilt wieder bis zum nächsten Expire');
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.RunStartedBeforeExpireIsOld;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mMemo.Obtain(cFileName, cText,
    function: TArray<TRuleFinding>
    begin
      mMemo.Expire;
      Result := [Finding('alt', 1, 'Korrektur')];
    end, nil);
  mFound := mMemo.Obtain(cFileName, cText, RunWith('neu'), nil);
  Assert.AreEqual('neu', mFound[0].RuleId);
  mFound := nil;
end;

procedure TRuleFindingsMemoTests.LateRunKeepsNewerFindings;
var
  mMemo: IRuleFindingsMemo;
  mFound: TArray<TRuleFinding>;
begin
  mMemo := TRuleFindingsMemo.Create;
  mFound := mMemo.Obtain(cFileName, cText,
    function: TArray<TRuleFinding>
    begin
      mMemo.Obtain(cFileName, cText + ' ', RunWith('neu'), nil);
      Result := [Finding('alt', 1, 'Korrektur')];
    end, nil);
  Assert.AreEqual('alt', mFound[0].RuleId, 'der Aufrufer bekommt seine Treffer');
  Assert.IsTrue(mMemo.TryGet(cFileName, cText + ' ', mFound), 'neuerer Text bleibt abgelegt');
  Assert.AreEqual('neu', mFound[0].RuleId);
  // Ein später begonnener Lauf ersetzt ihn wieder.
  mMemo.Obtain(cFileName, cText, RunWith('wieder'), nil);
  Assert.IsTrue(mMemo.TryGet(cFileName, cText, mFound));
  mFound := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleFindingsMemoTests);

end.
