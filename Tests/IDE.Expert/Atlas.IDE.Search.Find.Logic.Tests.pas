unit Atlas.IDE.Search.Find.Logic.Tests;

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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Logic;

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
    mLogic := TAtlasFindLogic.Create(mApplied.Apply);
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
    mLogic := TAtlasFindLogic.Create(mApplied.Apply);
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
  mLogic := TAtlasFindLogic.Create(nil);
  mQuery := TextQuery('a');
  mList := mLogic.NewReplaceList(mQuery, 'b');
  mList.Add(mLogic.SearchText('C:\P\Eins.pas', 'a', mQuery));
  mList.Plan(nil, nil);
  Assert.AreNotEqual('', mList.Apply('a → b'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFindLogicTests);

end.
