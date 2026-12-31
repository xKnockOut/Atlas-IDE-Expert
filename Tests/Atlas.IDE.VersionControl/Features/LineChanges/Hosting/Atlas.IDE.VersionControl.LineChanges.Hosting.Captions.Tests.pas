unit Atlas.IDE.VersionControl.LineChanges.Hosting.Captions.Tests;

// Texte der Änderungsmarken und Zeilenhistorie ohne VCL und Open Tools API (#3990): Alter, Zeile der Historie,
// Commit im Hinweis, Spalte hinter dem Zeilenende und alter Stand einer Änderung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineChangesCaptionsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AgeTextPerUnit;
    [Test]
    procedure AgeTextSingular;
    [Test]
    procedure EntryCaptionWithAndWithoutSummary;
    [Test]
    procedure CommitTextShowsLocalDate;
    /// <summary>Hinter einem Merge zeigt der Hover den Commit, der die Zeile geändert hat (#2588).</summary>
    [Test]
    procedure OriginEntryReplacesMerge;
    /// <summary>Git nennt den Commit schon in blame: Der Eintrag bleibt.</summary>
    [Test]
    procedure OriginEntryKeepsCommitFromBlame;
    /// <summary>Kurzer Hash bei Git, „r…“ bei SVN, nichts ohne Merge.</summary>
    [Test]
    procedure MergeNotePerKind;
    [Test]
    procedure EndColumnCountsTabsWithoutTrailingSpace;
    [Test]
    procedure OldTextOfAddedChange;
    [Test]
    procedure OldTextKeepsEmptyLinesVisible;
    [Test]
    procedure OldTextCutsLongChanges;
    /// <summary>Vergleichsbasis in Worten (#898): Namen des Stands je System, Hauptbranch nur unter Git.</summary>
    [TestCase('Git, letzter Stand', 'workingCopy,False,,Letzter Stand der Arbeitskopie (HEAD)')]
    [TestCase('SVN, letzter Stand', 'workingCopy,True,,Letzter Stand der Arbeitskopie (BASE)')]
    [TestCase('Git, neuester Stand', 'upstream,False,,Neuester Stand im Repository (@{upstream})')]
    [TestCase('SVN, neuester Stand', 'upstream,True,,Neuester Stand im Repository (HEAD)')]
    [TestCase('Git, Hauptbranch geraten', 'branchPoint,False,,Abzweigpunkt vom Hauptbranch')]
    [TestCase('SVN, Abzweigpunkt', 'branchPoint,True,trunk,Abzweigpunkt vom Hauptbranch')]
    procedure BaseTextPerSystem(const ABase: string; ASvn: Boolean; const AMainBranch, AExpected: string);
    [Test]
    procedure BaseTextNamesBranches;
    [Test]
    procedure OldTitleNamesTheBase;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions;

function Age(AUnit: TAtlasAgeUnit; ACount: Integer): TAtlasAge;
begin
  Result.Unit_ := AUnit;
  Result.Count := ACount;
end;

function Entry(const AAuthor, ASummary: string; ADate: TDateTime): TAtlasVcsBlameLine;
begin
  Result := Default(TAtlasVcsBlameLine);
  Result.Line := 1;
  Result.Revision := 'abc1234';
  Result.Author := AAuthor;
  Result.Summary := ASummary;
  Result.Date := ADate;
end;

function Change(AKind: TAtlasLineChangeKind; const AOldLines: TArray<string>): TAtlasLineChange;
begin
  Result := Default(TAtlasLineChange);
  Result.Kind := AKind;
  Result.OldLines := AOldLines;
end;

{ TAtlasLineChangesCaptionsTests }

procedure TAtlasLineChangesCaptionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasLineChangesCaptionsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasLineChangesCaptionsTests.AgeTextPerUnit;
begin
  Assert.AreEqual('gerade eben', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.JustNow, 0)));
  Assert.AreEqual('vor 5 Min.', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Minutes, 5)));
  Assert.AreEqual('vor 3 Std.', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Hours, 3)));
  Assert.AreEqual('gestern', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Yesterday, 0)));
  Assert.AreEqual('vor 4 Tagen', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Days, 4)));
  Assert.AreEqual('vor 2 Monaten', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Months, 2)));
  Assert.AreEqual('vor 7 Jahren', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Years, 7)));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('4 days ago', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Days, 4)));
end;

procedure TAtlasLineChangesCaptionsTests.AgeTextSingular;
begin
  Assert.AreEqual('vor 1 Monat', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Months, 1)));
  Assert.AreEqual('vor 1 Jahr', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Years, 1)));
  Assert.AreEqual('vor 1 Min.', TAtlasLineChangesCaptions.AgeText(Age(TAtlasAgeUnit.Minutes, 1)),
    'abgekürzt ohne Mehrzahl');
end;

procedure TAtlasLineChangesCaptionsTests.EntryCaptionWithAndWithoutSummary;
var
  mNow: TDateTime;
begin
  mNow := EncodeDateTime(2026, 12, 16, 12, 0, 0, 0);
  Assert.AreEqual('Eva, vor 3 Std. · Bon drucken', TAtlasLineChangesCaptions.EntryCaption(Entry('Eva',
    'Bon drucken', IncHour(mNow, -3)), '', mNow));
  Assert.AreEqual('Eva, vor 3 Std. (KASSE-42) · Bon drucken', TAtlasLineChangesCaptions.EntryCaption(Entry('Eva',
    'Bon drucken', IncHour(mNow, -3)), ' (KASSE-42)', mNow), 'Kennungen hinter der Zeit');
  Assert.AreEqual('Eva, gestern', TAtlasLineChangesCaptions.EntryCaption(Entry('Eva', '', IncDay(mNow, -1)), '',
    mNow), 'SVN ohne Betreff');
end;

procedure TAtlasLineChangesCaptionsTests.CommitTextShowsLocalDate;
begin
  Assert.AreEqual('Autor: Eva'#10'Datum: 03.02.2026 09:05'#10#10'Bon drucken',
    TAtlasLineChangesCaptions.CommitText(Entry('Eva', 'Bon drucken', 0), EncodeDateTime(2026, 2, 3, 9, 5, 0, 0)));
end;

procedure TAtlasLineChangesCaptionsTests.OriginEntryReplacesMerge;
var
  mOrigin: TAtlasVcsLineOrigin;
  mEntry: TAtlasVcsBlameLine;
begin
  mOrigin := Default(TAtlasVcsLineOrigin);
  mOrigin.Revision := '48291';
  mOrigin.Author := 'anna';
  mOrigin.Date := EncodeDateTime(2026, 12, 20, 8, 0, 0, 0);
  mOrigin.Message := #10'  Beleg: Kopie je Drucker '#13#10#13#10'Closes #412';
  mOrigin.Merge := '48302';
  mOrigin.Path := '/branches/beleg/src/Druck.pas';
  mEntry := TAtlasLineChangesCaptions.OriginEntry(Entry('bert', '', EncodeDateTime(2026, 12, 21, 8, 0, 0, 0)),
    mOrigin);
  Assert.AreEqual('48291', mEntry.Revision);
  Assert.AreEqual('/branches/beleg/src/Druck.pas', mEntry.RepositoryPath);
  Assert.AreEqual('anna', mEntry.Author);
  Assert.AreEqual('Beleg: Kopie je Drucker', mEntry.Summary);
  Assert.IsTrue(SameDateTime(mOrigin.Date, mEntry.Date));
  Assert.AreEqual(1, mEntry.Line);
end;

procedure TAtlasLineChangesCaptionsTests.OriginEntryKeepsCommitFromBlame;
var
  mOrigin: TAtlasVcsLineOrigin;
  mEntry: TAtlasVcsBlameLine;
begin
  mOrigin := Default(TAtlasVcsLineOrigin);
  mOrigin.Merge := '66dfddce01';
  mEntry := TAtlasLineChangesCaptions.OriginEntry(Entry('bert', 'Betreff', EncodeDate(2026, 12, 21)), mOrigin);
  Assert.AreEqual('abc1234', mEntry.Revision);
  Assert.AreEqual('bert', mEntry.Author);
  Assert.AreEqual('Betreff', mEntry.Summary);
end;

procedure TAtlasLineChangesCaptionsTests.MergeNotePerKind;
begin
  Assert.AreEqual('Merge 66dfddce übersprungen', TAtlasLineChangesCaptions.MergeNote(TAtlasVcsKind.Git,
    '66dfddce0b1c2d3e4f5061728394a5b6c7d8e9f0'));
  Assert.AreEqual('Merge r48302 übersprungen', TAtlasLineChangesCaptions.MergeNote(TAtlasVcsKind.Svn, '48302'));
  Assert.AreEqual('', TAtlasLineChangesCaptions.MergeNote(TAtlasVcsKind.Svn, ''));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Merge r48302 skipped', TAtlasLineChangesCaptions.MergeNote(TAtlasVcsKind.Svn, '48302'));
end;

procedure TAtlasLineChangesCaptionsTests.EndColumnCountsTabsWithoutTrailingSpace;
begin
  Assert.AreEqual(4, TAtlasLineChangesCaptions.EndColumn('abc   ', 4), 'hinter dem letzten Zeichen');
  Assert.AreEqual(6, TAtlasLineChangesCaptions.EndColumn(#9'x', 4), 'Tab bis zur nächsten Tabstelle');
  Assert.AreEqual(1, TAtlasLineChangesCaptions.EndColumn('', 4), 'leere Zeile');
end;

procedure TAtlasLineChangesCaptionsTests.OldTextOfAddedChange;
begin
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.ChangeAddedTitle), TAtlasLineChangesCaptions.OldText(Change(
    TAtlasLineChangeKind.Added, nil)));
end;

procedure TAtlasLineChangesCaptionsTests.OldTextKeepsEmptyLinesVisible;
begin
  Assert.AreEqual('a' + sLineBreak + ' ' + sLineBreak + 'b', TAtlasLineChangesCaptions.OldText(Change(
    TAtlasLineChangeKind.Modified, ['a', '', 'b'])));
  Assert.AreEqual('x', TAtlasLineChangesCaptions.OldText(Change(TAtlasLineChangeKind.Deleted, ['x'])));
end;

procedure TAtlasLineChangesCaptionsTests.OldTextCutsLongChanges;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mText: TArray<string>;
begin
  SetLength(mLines, TAtlasLineChangesCaptions.cMaxOldLines + 3);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := 'Zeile ' + IntToStr(mIndex + 1);
  end;
  mText := TAtlasLineChangesCaptions.OldText(Change(TAtlasLineChangeKind.Deleted, mLines)).Split([sLineBreak]);
  Assert.AreEqual(TAtlasLineChangesCaptions.cMaxOldLines + 1, Integer(Length(mText)));
  Assert.AreEqual('Zeile ' + IntToStr(TAtlasLineChangesCaptions.cMaxOldLines), mText[High(mText) - 1]);
  Assert.AreEqual('… 3 weitere Zeilen', mText[High(mText)]);
  SetLength(mLines, TAtlasLineChangesCaptions.cMaxOldLines);
  Assert.IsFalse(TAtlasLineChangesCaptions.OldText(Change(TAtlasLineChangeKind.Deleted, mLines)).Contains('…'),
    'genau so viele, wie gezeigt werden');
end;

procedure TAtlasLineChangesCaptionsTests.BaseTextPerSystem(const ABase: string; ASvn: Boolean;
  const AMainBranch, AExpected: string);
const
  cKinds: array[Boolean] of TAtlasVcsKind = (TAtlasVcsKind.Git, TAtlasVcsKind.Svn);
begin
  Assert.AreEqual(AExpected, TAtlasLineChangesCaptions.BaseText(TAtlasVcsBase.FromText(ABase), cKinds[ASvn],
    AMainBranch));
end;

procedure TAtlasLineChangesCaptionsTests.BaseTextNamesBranches;
begin
  Assert.AreEqual('Branch „develop“', TAtlasLineChangesCaptions.BaseText(TAtlasVcsBase.FromText('branch:develop'),
    TAtlasVcsKind.Git, 'main'), 'der Hauptbranch gehört nur zum Abzweigpunkt');
  Assert.AreEqual('Abzweigpunkt von „main“', TAtlasLineChangesCaptions.BaseText(TAtlasVcsBase.FromText('branchPoint'),
    TAtlasVcsKind.Git, 'main'));
end;

procedure TAtlasLineChangesCaptionsTests.OldTitleNamesTheBase;
begin
  Assert.AreEqual('Stand im Repository', TAtlasLineChangesCaptions.OldTitle(TAtlasVcsBase.FromText('workingCopy'),
    TAtlasVcsKind.Git, 'main'), 'wie ohne Vergleichsbasis');
  Assert.AreEqual('Stand: Abzweigpunkt von „main“', TAtlasLineChangesCaptions.OldTitle(TAtlasVcsBase.FromText(
    'branchPoint'), TAtlasVcsKind.Git, 'main'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineChangesCaptionsTests);

end.
