unit Atlas.Common.Compiler.TrapCatalog.Tests;

// Tests für den Fallenkatalog eines Projekts (#2618): Lesen, Texte in beiden Sprachen, Hinweise statt Absturz bei
// Fehlern in der Datei und das Merkmal an der Stelle über TCompilerPitfalls.EvidenceOf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectTrapCatalogTests = class
  public
    [Test]
    procedure ReadsATrapWithBothLanguages;
    [Test]
    procedure PlainTextCountsForBothLanguages;
    [Test]
    procedure OneLanguageCountsForTheOther;
    [Test]
    procedure EntriesWithoutRequiredFieldsAreDroppedWithANote;
    [Test]
    procedure BrokenFilesGiveNotesAndNoException;
    [Test]
    procedure DuplicateIdsKeepTheFirst;
    [Test]
    procedure TooManyEntriesAreCut;
    [Test]
    procedure LoadReportsUnreadableFiles;
    [Test]
    procedure LoadWithoutNameIsEmpty;
    [Test]
    procedure SettingPathIsRelativeToTheConfigFolder;
    [Test]
    procedure LoadSettingReadsTheResolvedFile;
    [Test]
    procedure AppendKeepsOwnIdsAndAddsNotes;
    [Test]
    procedure PatternMarksTheLineWithTheName;
    [Test]
    procedure PatternWithoutNamesAndLineHasNoEvidence;
    /// <summary>#4613: dcc meldet auch Nummern mit X (X1008).</summary>
    [Test]
    procedure MessageNumbersWithXCount;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Compiler.Pitfalls,
  Atlas.Common.Compiler.TrapCatalog;

const
  cOneTrap =
    '{"traps": [{"id": "style-book", "codes": ["e2003", "E2018"], "names": ["TStyleBook*"], "line": ["StyleBook."],' +
    ' "lineAlso": ["Load"], "lineNot": ["//"], "rule": "uses-order-hides-type",' +
    ' "title": {"de": "StyleBook fehlt", "en": "StyleBook missing"},' +
    ' "reason": {"de": "FMX.Styles fehlt in uses.", "en": "FMX.Styles is missing from uses."},' +
    ' "fix": {"de": "FMX.Styles ergänzen.", "en": "Add FMX.Styles."}}]}';

procedure TProjectTrapCatalogTests.ReadsATrapWithBothLanguages;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Parse(cOneTrap, 'traps.json');
  Assert.AreEqual(0, Integer(Length(mCatalog.Notes)));
  Assert.AreEqual(1, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual('style-book', mCatalog.Traps[0].Id);
  Assert.AreEqual('E2003|E2018', mCatalog.Traps[0].Pattern.Codes);
  Assert.AreEqual('TStyleBook*', mCatalog.Traps[0].Pattern.Names);
  Assert.AreEqual('StyleBook.', mCatalog.Traps[0].Pattern.Line);
  Assert.AreEqual('Load', mCatalog.Traps[0].Pattern.LineAlso);
  Assert.AreEqual('//', mCatalog.Traps[0].Pattern.LineNot);
  Assert.AreEqual('uses-order-hides-type', mCatalog.Traps[0].Rule);
  Assert.AreEqual('StyleBook fehlt', mCatalog.Traps[0].Title.De);
  Assert.AreEqual('StyleBook missing', mCatalog.Traps[0].Title.En);
  Assert.AreEqual('Add FMX.Styles.', mCatalog.Traps[0].Fix.En);
end;

procedure TProjectTrapCatalogTests.PlainTextCountsForBothLanguages;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Parse(
    '{"traps": [{"id": "a", "codes": ["W1000"], "title": "Titel", "reason": "Grund"}]}', 'traps.json');
  Assert.AreEqual(1, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual('Titel', mCatalog.Traps[0].Title.De);
  Assert.AreEqual('Titel', mCatalog.Traps[0].Title.En);
  Assert.AreEqual('', mCatalog.Traps[0].Fix.De);
end;

procedure TProjectTrapCatalogTests.OneLanguageCountsForTheOther;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Parse(
    '{"traps": [{"id": "a", "codes": ["W1000"], "title": {"en": "Title"}, "reason": {"de": "Grund"}}]}',
    'traps.json');
  Assert.AreEqual('Title', mCatalog.Traps[0].Title.De);
  Assert.AreEqual('Grund', mCatalog.Traps[0].Reason.En);
end;

procedure TProjectTrapCatalogTests.EntriesWithoutRequiredFieldsAreDroppedWithANote;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Parse(
    '{"traps": [{"codes": ["E2003"], "title": "T", "reason": "R"},' +
    ' {"id": "bad id", "codes": ["E2003"], "title": "T", "reason": "R"},' +
    ' {"id": "b", "title": "T", "reason": "R"},' +
    ' {"id": "c", "codes": ["X12"], "title": "T", "reason": "R"},' +
    ' {"id": "d", "codes": ["E2003"], "reason": "R"},' +
    ' {"id": "e", "codes": ["E2003"], "title": "T"},' +
    ' 42,' +
    ' {"id": "ok", "codes": ["E2003"], "title": "T", "reason": "R"}]}', 'traps.json');
  Assert.AreEqual(1, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual('ok', mCatalog.Traps[0].Id);
  Assert.AreEqual(7, Integer(Length(mCatalog.Notes)));
  Assert.IsTrue(mCatalog.Notes[0].Contains('traps.json'));
end;

procedure TProjectTrapCatalogTests.BrokenFilesGiveNotesAndNoException;
var
  mText: string;
  mCatalog: TProjectTrapCatalog;
begin
  for mText in TArray<string>.Create('', 'nicht json', '[1, 2]', '{"traps": 5}', '{}') do
  begin
    mCatalog := TProjectTrapCatalogs.Parse(mText, 'traps.json');
    Assert.AreEqual(0, Integer(Length(mCatalog.Traps)), mText);
    Assert.AreEqual(1, Integer(Length(mCatalog.Notes)), mText);
  end;
end;

procedure TProjectTrapCatalogTests.DuplicateIdsKeepTheFirst;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Parse(
    '{"traps": [{"id": "A", "codes": ["E2003"], "title": "Erste", "reason": "R"},' +
    ' {"id": "a", "codes": ["E2003"], "title": "Zweite", "reason": "R"}]}', 'traps.json');
  Assert.AreEqual(1, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual('Erste', mCatalog.Traps[0].Title.De);
  Assert.AreEqual(1, Integer(Length(mCatalog.Notes)));
end;

procedure TProjectTrapCatalogTests.TooManyEntriesAreCut;
var
  mText: string;
  mIndex: Integer;
  mCatalog: TProjectTrapCatalog;
begin
  mText := '';
  for mIndex := 1 to TProjectTrapCatalogs.cMaxTraps + 3 do
  begin
    if mText <> '' then
    begin
      mText := mText + ',';
    end;
    mText := mText + Format('{"id": "t%d", "codes": ["E2003"], "title": "T", "reason": "R"}', [mIndex]);
  end;
  mCatalog := TProjectTrapCatalogs.Parse('{"traps": [' + mText + ']}', 'traps.json');
  Assert.AreEqual(TProjectTrapCatalogs.cMaxTraps, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual(1, Integer(Length(mCatalog.Notes)));
end;

procedure TProjectTrapCatalogTests.LoadReportsUnreadableFiles;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Load('C:\Projekt\fallen.json',
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end);
  Assert.AreEqual(0, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual(1, Integer(Length(mCatalog.Notes)));
  Assert.IsTrue(mCatalog.Notes[0].Contains('fallen.json'));
end;

procedure TProjectTrapCatalogTests.LoadWithoutNameIsEmpty;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Load('', nil);
  Assert.AreEqual(0, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual(0, Integer(Length(mCatalog.Notes)));
end;

procedure TProjectTrapCatalogTests.SettingPathIsRelativeToTheConfigFolder;
begin
  Assert.AreEqual('', TProjectTrapCatalogs.PathOf('', 'C:\Projekt'));
  Assert.AreEqual('', TProjectTrapCatalogs.PathOf('  ', 'C:\Projekt'));
  Assert.AreEqual(TPath.Combine('C:\Projekt', 'Docs\fallen.json'),
    TProjectTrapCatalogs.PathOf(' Docs\fallen.json ', 'C:\Projekt'));
  Assert.AreEqual('fallen.json', TProjectTrapCatalogs.PathOf('fallen.json', ''), 'ohne Ordner unverändert');
  Assert.AreEqual(TPath.DirectorySeparatorChar + 'abs' + TPath.DirectorySeparatorChar + 'fallen.json',
    TProjectTrapCatalogs.PathOf(TPath.DirectorySeparatorChar + 'abs' + TPath.DirectorySeparatorChar + 'fallen.json',
    'C:\Projekt'), 'absolut bleibt');
end;

procedure TProjectTrapCatalogTests.LoadSettingReadsTheResolvedFile;
var
  mCatalog: TProjectTrapCatalog;
  mAsked: string;
begin
  mAsked := '';
  mCatalog := TProjectTrapCatalogs.LoadSetting('fallen.json', 'Projekt',
    function(const AFileName: string; out AText: string): Boolean
    begin
      mAsked := AFileName;
      AText := cOneTrap;
      Result := True;
    end);
  Assert.AreEqual(TPath.Combine('Projekt', 'fallen.json'), mAsked);
  Assert.AreEqual(1, Integer(Length(mCatalog.Traps)));
  mCatalog := TProjectTrapCatalogs.LoadSetting('', 'Projekt', nil);
  Assert.AreEqual(0, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual(0, Integer(Length(mCatalog.Notes)), 'ohne Einstellung kein Hinweis');
end;

procedure TProjectTrapCatalogTests.AppendKeepsOwnIdsAndAddsNotes;
var
  mFirst, mSecond: TProjectTrapCatalog;
begin
  mFirst := TProjectTrapCatalogs.Parse(cOneTrap, 'a.json');
  mSecond := TProjectTrapCatalogs.Parse(cOneTrap, 'b.json');
  mSecond.Notes := mSecond.Notes + ['Hinweis'];
  mFirst.Append(mSecond);
  Assert.AreEqual(1, Integer(Length(mFirst.Traps)));
  Assert.AreEqual(1, Integer(Length(mFirst.Notes)));
end;

procedure TProjectTrapCatalogTests.PatternMarksTheLineWithTheName;
var
  mCatalog: TProjectTrapCatalog;
  mMessage: TPitfallMessage;
begin
  mCatalog := TProjectTrapCatalogs.Parse(cOneTrap, 'traps.json');
  mMessage := TPitfallMessage.Create('E2003', 'Undeklarierter Bezeichner: ''TStyleBookEx''', 1);
  Assert.IsTrue(TCompilerPitfalls.PatternApplies(mCatalog.Traps[0].Pattern, 'e2003'));
  Assert.IsFalse(TCompilerPitfalls.PatternApplies(mCatalog.Traps[0].Pattern, 'E2010'));
  Assert.AreEqual('StyleBook.',
    TCompilerPitfalls.EvidenceOf(mCatalog.Traps[0].Pattern, mMessage, 'begin'#10'  StyleBook.Load(A);'));
  Assert.AreEqual('', TCompilerPitfalls.EvidenceOf(mCatalog.Traps[0].Pattern, mMessage,
    'begin'#10'  StyleBook.Load(A); // Hinweis'), 'lineNot');
  Assert.AreEqual('', TCompilerPitfalls.EvidenceOf(mCatalog.Traps[0].Pattern, mMessage,
    'begin'#10'  StyleBook.Free;'), 'lineAlso');
  Assert.AreEqual('', TCompilerPitfalls.EvidenceOf(mCatalog.Traps[0].Pattern, mMessage, ''), 'ohne Quelltext');
end;

procedure TProjectTrapCatalogTests.PatternWithoutNamesAndLineHasNoEvidence;
var
  mPattern: TPitfallPattern;
begin
  mPattern := Default(TPitfallPattern);
  mPattern.Codes := 'E2003';
  Assert.AreEqual('', TCompilerPitfalls.EvidenceOf(mPattern, TPitfallMessage.Create('E2003', 'x', 0), 'abc'));
end;

procedure TProjectTrapCatalogTests.MessageNumbersWithXCount;
var
  mCatalog: TProjectTrapCatalog;
begin
  mCatalog := TProjectTrapCatalogs.Parse(
    '{"traps": [{"id": "a", "codes": ["X1008"], "title": "Titel", "reason": "Grund"}]}', 'traps.json');
  Assert.AreEqual(0, Integer(Length(mCatalog.Notes)));
  Assert.AreEqual(1, Integer(Length(mCatalog.Traps)));
  Assert.AreEqual('X1008', mCatalog.Traps[0].Pattern.Codes);
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectTrapCatalogTests);

end.
