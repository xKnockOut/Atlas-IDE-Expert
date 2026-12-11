unit Rules.Builtin.PublicMembers.Files.Tests;

// Kandidaten von unused-public-member aus dem Wortindex (TPublicMemberFiles): nur Dateien mit dem Namen, dazu
// immer die, über die der Index nichts sagt; ohne Index oder bei nicht gezählten Wörtern alle. Bäume anderer
// Dateien je Lauf einmal geparst, höchstens cMaxTrees Stück (TPublicMemberTrees).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TPublicMemberFilesTests = class
  private
    FIndex: ISymbolIndex;
    procedure AddUnit(const AFileName, ABody: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OnlyFilesNamingTheSymbol;
    [Test]
    procedure UnknownFilesStayCandidates;
    [Test]
    procedure WithoutIndexAllFiles;
    [Test]
    procedure UncountedWordAllFiles;
    [Test]
    procedure TreesParsedOncePerFile;
    [Test]
    procedure OldestTreeFallsAway;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Builtin.PublicMembers.Files;

/// <summary>Suchbereich der Tests: Eins, Zwei, Drei.</summary>
function Files: TArray<string>;
begin
  Result := TArray<string>.Create('C:\P\Eins.pas', 'C:\P\Zwei.pas', 'C:\P\Drei.pas');
end;

function UnitText(const AName, ABody: string): string;
begin
  Result := 'unit ' + AName + ';'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure Lauf(AListe: TStringList);'#13#10'begin'#13#10 + ABody + #13#10'end;'#13#10'end.';
end;

function Joined(const APlaces: TArray<Integer>): string;
var
  mPlace: Integer;
begin
  Result := '';
  for mPlace in APlaces do
  begin
    Result := Result + IntToStr(mPlace) + ';';
  end;
end;

{ TPublicMemberFilesTests }

procedure TPublicMemberFilesTests.AddUnit(const AFileName, ABody: string);
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(UnitText(ChangeFileExt(ExtractFileName(AFileName), ''), ABody),
    AFileName, nil, nil, True));
end;

procedure TPublicMemberFilesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
end;

procedure TPublicMemberFilesTests.TearDown;
begin
  FIndex := nil;
end;

procedure TPublicMemberFilesTests.OnlyFilesNamingTheSymbol;
var
  mFiles: TPublicMemberFiles;
  mPlaces: TArray<Integer>;
begin
  AddUnit(Files[0], '  AListe.Add(''a'');');
  AddUnit(Files[1], '  AListe.Clear;');
  AddUnit(Files[2], '  AListe.Add(''b''); AListe.Sort;');
  mFiles := TPublicMemberFiles.Create(FIndex, Files);
  try
    Assert.IsTrue(mFiles.Candidates(['Add'], mPlaces));
    Assert.AreEqual('0;2;', Joined(mPlaces));
    Assert.IsTrue(mFiles.Candidates(['Clear', 'Sort'], mPlaces));
    Assert.AreEqual('1;2;', Joined(mPlaces));
    Assert.IsTrue(mFiles.Candidates(['Delete', ''], mPlaces));
    Assert.AreEqual('', Joined(mPlaces));
  finally
    mFiles.Free;
  end;
end;

procedure TPublicMemberFilesTests.UnknownFilesStayCandidates;
var
  mFiles: TPublicMemberFiles;
  mPlaces: TArray<Integer>;
begin
  // Eins ohne gezählte Verwendungen, Drei gar nicht im Index: beide immer Kandidaten.
  FIndex.AddUnit(TIndexExtractor.ExtractText(UnitText('Eins', '  AListe.Clear;'), Files[0], nil));
  AddUnit(Files[1], '  AListe.Clear;');
  mFiles := TPublicMemberFiles.Create(FIndex, Files);
  try
    Assert.IsTrue(mFiles.Candidates(['Add'], mPlaces));
    Assert.AreEqual('0;2;', Joined(mPlaces));
  finally
    mFiles.Free;
  end;
end;

procedure TPublicMemberFilesTests.WithoutIndexAllFiles;
var
  mFiles: TPublicMemberFiles;
  mPlaces: TArray<Integer>;
begin
  mFiles := TPublicMemberFiles.Create(nil, Files);
  try
    Assert.IsFalse(mFiles.Candidates(['Add'], mPlaces));
  finally
    mFiles.Free;
  end;
end;

procedure TPublicMemberFilesTests.UncountedWordAllFiles;
var
  mFiles: TPublicMemberFiles;
  mPlaces: TArray<Integer>;
begin
  AddUnit(Files[0], '  AListe.Add(''a'');');
  mFiles := TPublicMemberFiles.Create(FIndex, Files);
  try
    // Direktiven wie "platform" zählt der Index nicht als Verwendung.
    Assert.IsFalse(mFiles.Candidates(['Add', 'Platform'], mPlaces));
  finally
    mFiles.Free;
  end;
end;

procedure TPublicMemberFilesTests.TreesParsedOncePerFile;
var
  mTrees: TPublicMemberTrees;
  mFirst: TSyntaxTree;
begin
  mTrees := TPublicMemberTrees.Create;
  try
    mFirst := mTrees.Get(Files[0], UnitText('Eins', ''));
    Assert.IsNotNull(mFirst);
    Assert.AreSame(mFirst, mTrees.Get('c:\p\eins.pas', UnitText('Eins', '')), 'neu geparst');
    Assert.AreEqual(1, Integer(mTrees.Count));
  finally
    mTrees.Free;
  end;
end;

procedure TPublicMemberFilesTests.OldestTreeFallsAway;
var
  mTrees: TPublicMemberTrees;
  mIndex: Integer;
  mFirst: TSyntaxTree;
begin
  mTrees := TPublicMemberTrees.Create;
  try
    mFirst := mTrees.Get('C:\P\U0.pas', UnitText('U0', ''));
    for mIndex := 1 to TPublicMemberTrees.cMaxTrees do
    begin
      mTrees.Get(Format('C:\P\U%d.pas', [mIndex]), UnitText(Format('U%d', [mIndex]), ''));
      if mIndex = 1 then
      begin
        // U0 zuletzt gebraucht: Danach fällt U1 als ältester weg, nicht U0.
        Assert.AreSame(mFirst, mTrees.Get('C:\P\U0.pas', UnitText('U0', '')));
      end;
    end;
    Assert.AreEqual(TPublicMemberTrees.cMaxTrees, mTrees.Count);
    Assert.AreSame(mFirst, mTrees.Get('C:\P\U0.pas', UnitText('U0', '')), 'zuletzt gebrauchter Baum fiel weg');
  finally
    mTrees.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPublicMemberFilesTests);

end.
