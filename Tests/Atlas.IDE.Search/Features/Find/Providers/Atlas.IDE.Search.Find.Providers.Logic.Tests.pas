unit Atlas.IDE.Search.Find.Providers.Logic.Tests;

// Tests für die Logik der Atlas-Suche hinter IAtlasFindLogic (#893): Die Liste
// zum Ersetzen plant und wendet den Plan über die Funktion der Komposition an,
// Ersetzen in einer Datei ebenso; ohne Funktion kommt ein Fehler zurück.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasFindLogicTests = class
  public
    [Test]
    procedure ReplaceListAppliesItsLastPlan;
    [Test]
    procedure ReplaceInFileAppliesOneStep;
    [Test]
    procedure WithoutApplyFunctionReportsError;
    /// <summary>Modus „Wert“ (#2607): Treffer aus der Antwort des Servers statt aus dem Text.</summary>
    [Test]
    procedure ValueModeAsksServer;
    /// <summary>Suche über Dateien mit „Wert“ (#2607): je Datei die Antwort des Servers.</summary>
    [Test]
    procedure ValueModeAcrossFiles;
    /// <summary>Die Trefferliste nennt die Schreibweise eines Werts (#2607).</summary>
    [Test]
    procedure ValueEntriesShowForm;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Providers.ValueHits,
  Atlas.IDE.Search.Find.Providers.Logic;

const
  cValueLines: array[0..2] of string = ('  C := $F0F0F0;', '  C := RGB(240,', '    240, 240);');
  cValueAnswer = '{"value":15790320,"display":"15790320 ($F0F0F0)","hits":[' +
    '{"line":0,"character":7,"endLine":0,"endCharacter":14,"form":"hex","text":"$F0F0F0"},' +
    '{"line":1,"character":7,"endLine":2,"endCharacter":13,"form":"rgb","text":"RGB(240, 240, 240)"}]}';

function ValueLines: TArray<string>;
begin
  Result := TArray<string>.Create(cValueLines[0], cValueLines[1], cValueLines[2]);
end;

/// <summary>Server zum Schein: zählt die Anfragen in ACalls und antwortet immer cValueAnswer.</summary>
function ValueServer(ACalls: PInteger): TAtlasValueRequest;
begin
  Result :=
    function(const ACommand: string; AArguments: TJSONArray; ATimeoutMs: Cardinal): string
    begin
      AArguments.Free;
      Inc(ACalls^);
      Result := cValueAnswer;
    end;
end;

/// <summary>Suche nach Werten über ValueServer.</summary>
function ValueSearch(ACalls: PInteger): IAtlasValueSearch;
begin
  Result := TAtlasValueHits.Create(ValueServer(ACalls), nil);
end;

type
  /// <summary>Merkt sich, was die Logik anwenden will.</summary>
  TAppliedEdit = class
  public
    Edit: TLspWorkspaceEdit;
    Action: string;
    Calls: Integer;
    function Apply: TAtlasFindApplyEdit;
  end;

function TAppliedEdit.Apply: TAtlasFindApplyEdit;
var
  mSelf: TAppliedEdit;
begin
  mSelf := Self;
  Result :=
    function(const AEdit: TLspWorkspaceEdit; const AAction: string): string
    begin
      mSelf.Edit := AEdit;
      mSelf.Action := AAction;
      Inc(mSelf.Calls);
      Result := '';
    end;
end;

function TextQuery(const AText: string): TAtlasSearchQuery;
begin
  Result := Default(TAtlasSearchQuery);
  Result.Text := AText;
  Result.Options := TAtlasSearchOptions.Create(True, False, False);
end;

{ TAtlasFindLogicTests }

procedure TAtlasFindLogicTests.ReplaceListAppliesItsLastPlan;
var
  mApplied: TAppliedEdit;
  mLogic: IAtlasFindLogic;
  mList: IAtlasReplaceList;
  mQuery: TAtlasSearchQuery;
  mSummary: TAtlasReplaceSummary;
begin
  mApplied := TAppliedEdit.Create;
  try
    mLogic := TAtlasFindLogic.Create(mApplied.Apply(), nil);
    mQuery := TextQuery('a');
    mList := mLogic.NewReplaceList(mQuery, 'b');
    mList.Add(mLogic.SearchText('C:\P\Eins.pas', 'a a a', mQuery));
    mList.Add(mLogic.SearchText('C:\P\Zwei.pas', 'a', mQuery));
    mList.SetHitChecked(0, 1, False);
    mSummary := mList.Plan(nil, nil);
    Assert.AreEqual(3, mSummary.Replacements);
    Assert.AreEqual(2, mSummary.Files);
    Assert.AreEqual(0, mApplied.Calls, 'Planen wendet nichts an');
    Assert.AreEqual('', mList.Apply('a → b'));
    Assert.AreEqual(1, mApplied.Calls);
    Assert.AreEqual('a → b', mApplied.Action);
    Assert.AreEqual(2, Integer(Length(mApplied.Edit.Files)));
    Assert.AreEqual('b a b', TLspEdits.Apply('a a a', mApplied.Edit.Files[0].Edits));
    mList := nil;
    mLogic := nil;
  finally
    mApplied.Free;
  end;
end;

procedure TAtlasFindLogicTests.ReplaceInFileAppliesOneStep;
var
  mApplied: TAppliedEdit;
  mLogic: IAtlasFindLogic;
  mQuery: TAtlasSearchQuery;
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
begin
  mApplied := TAppliedEdit.Create;
  try
    mLogic := TAtlasFindLogic.Create(mApplied.Apply(), nil);
    mQuery := TextQuery('x');
    mLines := TArray<string>.Create('x y x');
    mHits := mLogic.FindAll(mLines, 'x', mQuery.Options, TAtlasSearchArea.Whole(mLines));
    Assert.AreEqual('', mLogic.ReplaceInFile('C:\P\Eins.pas', mLines, mHits, mQuery, 'z', 'x → z'));
    Assert.AreEqual(1, mApplied.Calls);
    Assert.AreEqual('C:\P\Eins.pas', mApplied.Edit.Files[0].FileName);
    Assert.AreEqual('z y z', TLspEdits.Apply('x y x', mApplied.Edit.Files[0].Edits));
    Assert.AreEqual('z', mLogic.ReplacementText(mLines, mHits[0], mQuery, 'z'));
    mLogic := nil;
  finally
    mApplied.Free;
  end;
end;

procedure TAtlasFindLogicTests.WithoutApplyFunctionReportsError;
var
  mLogic: IAtlasFindLogic;
  mList: IAtlasReplaceList;
  mQuery: TAtlasSearchQuery;
begin
  mLogic := TAtlasFindLogic.Create(nil, nil);
  mQuery := TextQuery('a');
  mList := mLogic.NewReplaceList(mQuery, 'b');
  mList.Add(mLogic.SearchText('C:\P\Eins.pas', 'a', mQuery));
  mList.Plan(nil, nil);
  Assert.AreNotEqual('', mList.Apply('a → b'));
end;

procedure TAtlasFindLogicTests.ValueModeAsksServer;
var
  mLogic: IAtlasFindLogic;
  mOptions: TAtlasSearchOptions;
  mHits: TArray<TAtlasSearchHit>;
  mCalls: Integer;
  mValues: IAtlasValueSearch;
begin
  mCalls := 0;
  mValues := ValueSearch(@mCalls);
  mLogic := TAtlasFindLogic.Create(nil, mValues);
  mOptions := TAtlasSearchOptions.Create(False, False, False);
  mHits := mLogic.FindAll(ValueLines, '240', mOptions, TAtlasSearchArea.Whole(ValueLines));
  Assert.AreEqual(3, Integer(Length(mHits)), 'Text: dreimal 240');
  Assert.AreEqual(0, mCalls);
  mOptions.Value := True;
  mHits := mLogic.FindAll(ValueLines, '240', mOptions, TAtlasSearchArea.Whole(ValueLines));
  Assert.AreEqual(2, Integer(Length(mHits)), 'Wert: die Antwort des Servers');
  Assert.AreEqual(1, mCalls);
  Assert.AreEqual('15790320 ($F0F0F0)', mValues.Display('240'));
end;

procedure TAtlasFindLogicTests.ValueModeAcrossFiles;
var
  mLogic: IAtlasFindLogic;
  mQuery: TAtlasSearchQuery;
  mFound: TArray<TAtlasFileHits>;
  mSummary: TAtlasFileSearchSummary;
  mCalls: Integer;
  mTextKey: string;
begin
  mCalls := 0;
  mLogic := TAtlasFindLogic.Create(nil, ValueSearch(@mCalls));
  mQuery := Default(TAtlasSearchQuery);
  mQuery.Text := '$F0F0F0';
  mQuery.Options.Value := True;
  mQuery.Scope := TAtlasSearchScope.Project;
  mFound := nil;
  mSummary := mLogic.RunFiles(
    TArray<TAtlasSearchSource>.Create(TAtlasSearchSource.FromBuffer('C:\P\A.pas',
      cValueLines[0] + #13#10 + cValueLines[1] + #13#10 + cValueLines[2])), mQuery, nil, nil,
    procedure(AHits: TAtlasFileHits)
    begin
      mFound := mFound + [AHits];
    end);
  Assert.AreEqual(2, mSummary.Hits);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('hex', mFound[0].Hits[0].Note);
  mTextKey := mQuery.FilesKey;
  mQuery.Options.Value := False;
  Assert.AreNotEqual(mTextKey, mQuery.FilesKey, 'Wert gehört zum Schlüssel der Suche über Dateien');
end;

procedure TAtlasFindLogicTests.ValueEntriesShowForm;
var
  mLogic: IAtlasFindLogic;
  mOptions: TAtlasSearchOptions;
  mEntries: TArray<TAtlasSearchEntry>;
  mCalls: Integer;
  mHits: TArray<TAtlasSearchHit>;
begin
  mCalls := 0;
  mLogic := TAtlasFindLogic.Create(nil, ValueSearch(@mCalls));
  mOptions := TAtlasSearchOptions.Create(False, False, False);
  mOptions.Value := True;
  mHits := mLogic.FindAll(ValueLines, '1', mOptions, TAtlasSearchArea.Whole(ValueLines));
  mEntries := mLogic.Entries(ValueLines, mHits, 2);
  Assert.AreEqual('C := $F0F0F0;   (hex)', mEntries[0].Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFindLogicTests);

end.
