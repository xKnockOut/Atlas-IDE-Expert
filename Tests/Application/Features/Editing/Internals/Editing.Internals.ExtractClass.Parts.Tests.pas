unit Editing.Internals.ExtractClass.Parts.Tests;

// Die Teile von „Klasse herauslösen“ (#3096): Hilfen (Shared), Kandidaten (Candidates), Prüfungen (Checks) und
// neuer Text (Builder) einzeln. Das Zusammenspiel prüft Editing.Internals.ExtractClass.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExtractClassPartsTests = class
  public
    [Test]
    procedure AccessorNameDropsFieldPrefix;
    [Test]
    procedure CandidatesListMembers;
    [Test]
    procedure ChecksRejectEmptyChoice;
    [Test]
    procedure BuilderWritesNewClass;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.Destructors,
  Editing.Internals.ExtractClass,
  Editing.Internals.ExtractClass.Types,
  Editing.Internals.ExtractClass.Shared,
  Editing.Internals.ExtractClass.Candidates,
  Editing.Internals.ExtractClass.Checks,
  Editing.Internals.ExtractClass.Builder;

const
  cKunde =
    'unit Kunden;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKunde = class'#10 +
    '  private'#10 +
    '    FName: string;'#10 +
    '    FStrasse, FOrt: string;'#10 +
    '  public'#10 +
    '    function Adresse: string;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    #10 +
    'function TKunde.Adresse: string;'#10 +
    'begin'#10 +
    '  Result := FStrasse + FOrt;'#10 +
    'end;'#10 +
    #10 +
    'end.'#10;

function IdOf(const ACandidates: TArray<TExtractClassCandidate>; const AName: string): Integer;
var
  mItem: TExtractClassCandidate;
begin
  for mItem in ACandidates do
  begin
    if SameText(mItem.Item.Name, AName) then
    begin
      Exit(mItem.Item.Id);
    end;
  end;
  Result := -1;
end;

function Request(const ACandidates: TArray<TExtractClassCandidate>; const ANames: array of string):
  TExtractClassRequest;
var
  mName: string;
begin
  Result := Default(TExtractClassRequest);
  Result.Name := 'TAdresse';
  Result.Field := 'FAdresse';
  Result.SameUnit := True;
  Result.FreeStyle := TFreeFieldsStyle.Free;
  for mName in ANames do
  begin
    Result.Members := Result.Members + [IdOf(ACandidates, mName)];
  end;
end;

{ TExtractClassPartsTests }

procedure TExtractClassPartsTests.AccessorNameDropsFieldPrefix;
begin
  Assert.AreEqual('Adresse', AccessorName('FAdresse'));
  Assert.AreEqual('WertPart', AccessorName('Wert'));
end;

procedure TExtractClassPartsTests.CandidatesListMembers;
var
  mTree: TSyntaxTree;
  mLayout: TClassLayout;
  mCandidates: TArray<TExtractClassCandidate>;
begin
  mTree := TSyntaxTreeCache.Parse(cKunde);
  try
    mLayout := TClassLayout.Read(mTree, cKunde, TExtractClass.ClassAt(mTree, 3));
    try
      mCandidates := CandidatesOf(mLayout);
      Assert.IsTrue(HasEnabled(mCandidates));
      Assert.IsTrue(IdOf(mCandidates, 'FStrasse') >= 0);
      Assert.IsTrue(IsEnabled(mCandidates, IdOf(mCandidates, 'Adresse')));
    finally
      mLayout.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TExtractClassPartsTests.ChecksRejectEmptyChoice;
var
  mTree: TSyntaxTree;
  mLayout: TClassLayout;
  mCandidates: TArray<TExtractClassCandidate>;
  mChecks: TClassExtractionChecks;
begin
  mTree := TSyntaxTreeCache.Parse(cKunde);
  try
    mLayout := TClassLayout.Read(mTree, cKunde, TExtractClass.ClassAt(mTree, 3));
    try
      mCandidates := CandidatesOf(mLayout);
      mChecks := TClassExtractionChecks.Create(mLayout, Request(mCandidates, []));
      try
        Assert.AreNotEqual('', mChecks.Check(mCandidates, nil));
      finally
        mChecks.Free;
      end;
    finally
      mLayout.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TExtractClassPartsTests.BuilderWritesNewClass;
var
  mTree: TSyntaxTree;
  mLayout: TClassLayout;
  mCandidates: TArray<TExtractClassCandidate>;
  mBuilder: TClassExtractionBuilder;
  mPlan: TExtractClassPlan;
begin
  mTree := TSyntaxTreeCache.Parse(cKunde);
  try
    mLayout := TClassLayout.Read(mTree, cKunde, TExtractClass.ClassAt(mTree, 3));
    try
      mCandidates := CandidatesOf(mLayout);
      mBuilder := TClassExtractionBuilder.Create(mLayout, Request(mCandidates, ['FStrasse', 'FOrt']));
      try
        Assert.AreEqual('', mBuilder.Check(mCandidates, nil));
        mPlan := Default(TExtractClassPlan);
        Assert.AreEqual('', mBuilder.Build(mPlan));
        Assert.Contains(mPlan.Text, '  TAdresse = class');
        Assert.Contains(mPlan.Text, 'FAdresse');
      finally
        mBuilder.Free;
      end;
    finally
      mLayout.Free;
    end;
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TExtractClassPartsTests);

end.
