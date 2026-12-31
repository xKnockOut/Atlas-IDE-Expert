unit Rules.Internals.Builtin.PublicMembers.Files.Tests;

// Kandidaten von unused-public-member aus dem Wortindex (TPublicMemberFiles): nur Dateien mit dem Namen, dazu
// immer die, über die der Index nichts sagt; ohne Index oder bei nicht gezählten Wörtern alle. Bäume anderer
// Dateien je Lauf einmal geparst, höchstens cMaxTrees Stück (TPublicMemberTrees). String-Literale und
// Formularnamen je Datei einmal ausgewertet, neu nur bei geändertem Text (TPublicMemberNames).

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

  [TestFixture]
  TPublicMemberNamesTests = class
  public
    [Test]
    procedure LiteralsIgnoreCase;
    [Test]
    procedure LiteralsFollowChangedText;
    [Test]
    procedure LiteralsEvaluatedOncePerText;
    [Test]
    procedure FormNamesAreObjectsAndEvents;
    [Test]
    procedure BinaryFormHasNoNames;
    [Test]
    procedure StartsAgainAboveMaxFiles;
    /// <summary>P-06: Ein Lauf liest jede Datei einmal, egal für wie viele Mitglieder er fragt; auch eine nicht
    /// lesbare.</summary>
    [Test]
    procedure RunReadsEachFileOnce;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.PublicMembers.Files;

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
  mFiles := TPublicMemberFiles.Create(Files);
  try
    Assert.IsTrue(mFiles.Candidates(FIndex, ['Add'], mPlaces));
    Assert.AreEqual('0;2;', Joined(mPlaces));
    Assert.IsTrue(mFiles.Candidates(FIndex, ['Clear', 'Sort'], mPlaces));
    Assert.AreEqual('1;2;', Joined(mPlaces));
    Assert.IsTrue(mFiles.Candidates(FIndex, ['Delete', ''], mPlaces));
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
  mFiles := TPublicMemberFiles.Create(Files);
  try
    Assert.IsTrue(mFiles.Candidates(FIndex, ['Add'], mPlaces));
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
  mFiles := TPublicMemberFiles.Create(Files);
  try
    Assert.IsFalse(mFiles.Candidates(nil, ['Add'], mPlaces));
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
  mFiles := TPublicMemberFiles.Create(Files);
  try
    // Direktiven wie "platform" zählt der Index nicht als Verwendung.
    Assert.IsFalse(mFiles.Candidates(FIndex, ['Add', 'Platform'], mPlaces));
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

{ TPublicMemberNamesTests }

const
  cForm = 'object Form1: TForm1'#13#10'  Caption = ''Speichern'''#13#10'  object Button1: TButton'#13#10 +
    '    OnClick = Button1Click'#13#10'  end'#13#10'end';

procedure TPublicMemberNamesTests.LiteralsIgnoreCase;
var
  mNames: TPublicMemberNames;
  mFound: IPublicMemberNames;
begin
  mNames := TPublicMemberNames.Create;
  try
    mFound := mNames.Literals(Files[0], UnitText('Eins', '  AListe.Add(''Speichern''); Lauf;'));
    Assert.IsTrue(mFound.Contains(UpperCase('''speichern''')));
    // Bezeichner und Teile eines Literals zählen nicht.
    Assert.IsFalse(mFound.Contains(UpperCase('''Lauf''')));
    Assert.IsFalse(mFound.Contains(UpperCase('''Speicher''')));
  finally
    mNames.Free;
  end;
end;

procedure TPublicMemberNamesTests.LiteralsFollowChangedText;
var
  mNames: TPublicMemberNames;
begin
  mNames := TPublicMemberNames.Create;
  try
    Assert.IsTrue(mNames.Literals(Files[0], UnitText('Eins', '  AListe.Add(''Alt'');')).Contains('''ALT'''));
    Assert.IsFalse(mNames.Literals(Files[0], UnitText('Eins', '  AListe.Add(''Neu'');')).Contains('''ALT'''));
    Assert.IsTrue(mNames.Literals(Files[0], UnitText('Eins', '  AListe.Add(''Neu'');')).Contains('''NEU'''));
    Assert.AreEqual(1, mNames.Count);
  finally
    mNames.Free;
  end;
end;

procedure TPublicMemberNamesTests.LiteralsEvaluatedOncePerText;
var
  mNames: TPublicMemberNames;
  mFirst, mSecond: IPublicMemberNames;
begin
  mNames := TPublicMemberNames.Create;
  try
    mFirst := mNames.Literals(Files[0], UnitText('Eins', '  AListe.Add(''a'');'));
    mSecond := mNames.Literals('c:\p\eins.pas', UnitText('Eins', '  AListe.Add(''a'');'));
    Assert.AreSame(mFirst, mSecond, 'neu ausgewertet');
    // Unit und Formular derselben Datei sind zwei Einträge.
    mNames.FormNames(Files[0], cForm);
    Assert.AreEqual(2, mNames.Count);
  finally
    mNames.Free;
  end;
end;

procedure TPublicMemberNamesTests.FormNamesAreObjectsAndEvents;
var
  mNames: TPublicMemberNames;
  mFound: IPublicMemberNames;
begin
  mNames := TPublicMemberNames.Create;
  try
    mFound := mNames.FormNames('C:\P\Eins.dfm', cForm);
    Assert.IsTrue(mFound.Contains('FORM1'));
    Assert.IsTrue(mFound.Contains('BUTTON1'));
    Assert.IsTrue(mFound.Contains('BUTTON1CLICK'));
    // Wie TFormModel.Occurrences: Texte von Eigenschaften und Klassennamen sind keine Verwendung.
    Assert.IsFalse(mFound.Contains('SPEICHERN'));
    Assert.IsFalse(mFound.Contains('TBUTTON'));
    Assert.IsFalse(mFound.Contains('CLICK'));
  finally
    mNames.Free;
  end;
end;

procedure TPublicMemberNamesTests.BinaryFormHasNoNames;
var
  mNames: TPublicMemberNames;
begin
  mNames := TPublicMemberNames.Create;
  try
    Assert.IsFalse(mNames.FormNames('C:\P\Eins.dfm', 'TPF0'#6'TForm1'#5'Form1').Contains('FORM1'));
  finally
    mNames.Free;
  end;
end;

procedure TPublicMemberNamesTests.StartsAgainAboveMaxFiles;
var
  mNames: TPublicMemberNames;
  mIndex: Integer;
begin
  mNames := TPublicMemberNames.Create;
  try
    for mIndex := 1 to TPublicMemberNames.cMaxFiles do
    begin
      mNames.Literals(Format('C:\P\U%d.pas', [mIndex]), '');
    end;
    Assert.AreEqual(TPublicMemberNames.cMaxFiles, mNames.Count);
    mNames.Literals('C:\P\Neu.pas', '');
    Assert.AreEqual(1, mNames.Count);
  finally
    mNames.Free;
  end;
end;

procedure TPublicMemberNamesTests.RunReadsEachFileOnce;
var
  mNames: TPublicMemberNames;
  mRun: TPublicMemberRunNames;
  mReads: Integer;
begin
  mReads := 0;
  mNames := TPublicMemberNames.Create;
  try
    mRun := TPublicMemberRunNames.Create(mNames,
      function(const AFile: string; out AText: string): Boolean
      begin
        Inc(mReads);
        AText := '';
        Result := AFile <> Files[2];
        if AFile = Files[0] then
        begin
          AText := UnitText('Eins', '  AListe.Add(''Speichern'');');
        end
        else if Result then
        begin
          AText := cForm;
        end;
      end);
    try
      Assert.IsTrue(mRun.InLiterals(Files[0], '''SPEICHERN'''));
      Assert.IsFalse(mRun.InLiterals(Files[0], '''LADEN'''));
      Assert.AreEqual(1, mReads, 'Unit einmal gelesen');
      Assert.IsTrue(mRun.InForm(Files[1], 'BUTTON1CLICK'));
      Assert.IsFalse(mRun.InForm(Files[1], 'LADEN'));
      Assert.AreEqual(2, mReads, 'Formular einmal gelesen');
      Assert.IsFalse(mRun.InLiterals(Files[2], '''SPEICHERN'''));
      Assert.IsFalse(mRun.InLiterals(Files[2], '''LADEN'''));
      Assert.AreEqual(3, mReads, 'nicht lesbare Datei einmal versucht');
    finally
      mRun.Free;
    end;
  finally
    mNames.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPublicMemberFilesTests);
  TDUnitX.RegisterTestFixture(TPublicMemberNamesTests);

end.
