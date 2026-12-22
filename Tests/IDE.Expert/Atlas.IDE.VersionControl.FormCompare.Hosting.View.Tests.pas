unit Atlas.IDE.VersionControl.FormCompare.Hosting.View.Tests;

// Formularvergleich (#2583) ohne VCL: Antwort des Servers lesen, Positionen je Komponente zusammenfassen und
// aufklappen, suchen, Zellen, Statuszeile und Einzelheiten.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasFormCompareViewTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsCarryBothVersionsAsBase64;
    [Test]
    procedure ReadsChangesOfTheServer;
    [Test]
    procedure BrokenAnswerIsNoResult;
    [Test]
    procedure JoinsPositionsPerComponent;
    [Test]
    procedure SinglePositionStaysALine;
    [Test]
    procedure ExpandedGroupShowsItsPositions;
    [Test]
    procedure ToggleOpensAndCloses;
    [Test]
    procedure SearchFindsComponentPropertyAndValue;
    [Test]
    procedure CellsNameAddedRemovedAndRenamed;
    [Test]
    procedure CellsShowDataSizesInsteadOfHex;
    [Test]
    procedure CellsStayOnOneLine;
    [Test]
    procedure SummaryCountsLinesAndJoinedPositions;
    [Test]
    procedure DetailsShowWholeValuesAndPositions;
    [Test]
    procedure InheritedComponentsNeedTheNote;
    [Test]
    procedure BaseNeedsANameForBranchAndRevision;
    [Test]
    procedure HeadingNamesFileAndBase;
    [Test]
    procedure RowIsFoundAgainAfterRefresh;
    [Test]
    procedure EveryRowHasItsOwnKey;
    [Test]
    procedure FailureNamesTheReason;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Contract,
  Atlas.IDE.VersionControl.FormCompare.Hosting.View;

const
  cAnswer = '{"changes":[' +
    '{"kind":"added","component":"btnErneut","type":"TButton","object":"object","parent":"KundenFrame"},' +
    '{"kind":"propertyChanged","component":"lvKunden","type":"TListView","object":"object","parent":"KundenFrame",' +
    '"property":"OnSelectItem","old":"lvKundenClick","new":"lvKundenSelectItem","event":true},' +
    '{"kind":"propertyChanged","component":"pnlOben","type":"TPanel","object":"inherited","parent":"KundenFrame",' +
    '"property":"Left","old":"8","new":"16","position":true},' +
    '{"kind":"propertyChanged","component":"pnlOben","type":"TPanel","object":"inherited","parent":"KundenFrame",' +
    '"property":"Caption","old":"''Oben''","new":"''Kopf''"},' +
    '{"kind":"propertyAdded","component":"pnlOben","type":"TPanel","object":"inherited","parent":"KundenFrame",' +
    '"property":"Width","new":"200","position":true},' +
    '{"kind":"propertyChanged","component":"edtName","type":"TEdit","object":"object","parent":"pnlOben",' +
    '"property":"Top","old":"3","new":"5","position":true},' +
    '{"kind":"propertyChanged","component":"imgLogo","type":"TImage","object":"object","parent":"pnlOben",' +
    '"property":"Picture.Data","data":true,"oldSize":12288,"newSize":9216},' +
    '{"kind":"removed","component":"lblAlt","type":"TLabel","object":"object","parent":"KundenFrame"}]}';

function Changes: TAtlasFormChanges;
begin
  Assert.IsTrue(TAtlasFormCompareView.Parse(cAnswer, Result));
end;

/// <summary>Zeilen als Text: Komponente|Änderung|vorher|nachher.</summary>
function LinesOf(const ARows: TAtlasFormCompareRows): string;
var
  mLines: TArray<string>;
  mRow: TAtlasFormCompareRow;
begin
  mLines := nil;
  for mRow in ARows do
  begin
    mLines := mLines + [string.Join('|', TAtlasFormCompareView.Cells(mRow))];
  end;
  Result := string.Join(#10, mLines);
end;

/// <summary>Eine Änderung einer Eigenschaft von Memo1.</summary>
function PropertyChange(const AName, AOld, ANew: string): TAtlasFormChange;
begin
  Result := Default(TAtlasFormChange);
  Result.Kind := TAtlasFormChangeKind.PropertyChanged;
  Result.Component := 'Memo1';
  Result.TypeName := 'TMemo';
  Result.PropertyName := AName;
  Result.OldValue := AOld;
  Result.NewValue := ANew;
end;

{ TAtlasFormCompareViewTests }

procedure TAtlasFormCompareViewTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasFormCompareViewTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasFormCompareViewTests.ArgumentsCarryBothVersionsAsBase64;
begin
  Assert.AreEqual('[{"old":"QWx0","new":""}]', TAtlasFormCompareView.Arguments(TBytes.Create($41, $6C, $74), nil));
  // Länger als eine Zeile von MIME: trotzdem ohne Umbruch.
  Assert.IsFalse(TAtlasFormCompareView.Arguments(TEncoding.ASCII.GetBytes(StringOfChar(Char('a'), 200)), nil).Contains(
    '\n'));
end;

procedure TAtlasFormCompareViewTests.ReadsChangesOfTheServer;
var
  mChanges: TAtlasFormChanges;
begin
  mChanges := Changes;
  Assert.AreEqual(8, Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Kind = TAtlasFormChangeKind.Added);
  Assert.AreEqual('KundenFrame', mChanges[0].Parent);
  Assert.IsTrue(mChanges[1].IsEvent);
  Assert.IsTrue(mChanges[2].IsPosition and mChanges[2].IsInherited);
  Assert.IsTrue(mChanges[4].Kind = TAtlasFormChangeKind.PropertyAdded);
  Assert.AreEqual(Int64(12288), mChanges[6].OldSize);
  Assert.IsTrue(mChanges[7].Kind = TAtlasFormChangeKind.Removed);
end;

procedure TAtlasFormCompareViewTests.BrokenAnswerIsNoResult;
var
  mChanges: TAtlasFormChanges;
begin
  Assert.IsFalse(TAtlasFormCompareView.Parse('', mChanges));
  Assert.IsFalse(TAtlasFormCompareView.Parse('{"error":"x"}', mChanges));
  Assert.IsTrue(TAtlasFormCompareView.Parse('{"changes":[]}', mChanges));
  Assert.IsFalse(TAtlasFormCompareView.IsUnreadable('{"changes":[]}'));
  Assert.IsFalse(TAtlasFormCompareView.IsUnreadable(''));
  Assert.IsTrue(TAtlasFormCompareView.IsUnreadable('{"changes":[],"unreadable":true}'));
  Assert.AreEqual(0, Integer(Length(mChanges)));
end;

procedure TAtlasFormCompareViewTests.JoinsPositionsPerComponent;
begin
  Assert.AreEqual('btnErneut: TButton|neu||'#10 +
    'lvKunden|OnSelectItem|lvKundenClick|lvKundenSelectItem'#10 +
    'pnlOben|2 Positionen ▸|…|…'#10 +
    'pnlOben|Caption|''Oben''|''Kopf'''#10 +
    'edtName|Top|3|5'#10 +
    'imgLogo|Picture.Data|geändert (12 KB → 9,0 KB)|'#10 +
    'lblAlt: TLabel|entfernt||', LinesOf(TAtlasFormCompareView.Rows(Changes, nil, '')));
end;

procedure TAtlasFormCompareViewTests.SinglePositionStaysALine;
var
  mRows: TAtlasFormCompareRows;
begin
  mRows := TAtlasFormCompareView.Rows(Changes, nil, 'edtName');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].Kind = TAtlasFormRowKind.Change);
end;

procedure TAtlasFormCompareViewTests.ExpandedGroupShowsItsPositions;
var
  mRows: TAtlasFormCompareRows;
begin
  mRows := TAtlasFormCompareView.Rows(Changes, ['PNLOBEN'], 'pnlOben');
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].Kind = TAtlasFormRowKind.Group);
  Assert.IsTrue(mRows[0].Expanded);
  Assert.AreEqual('2 Positionen ▾', TAtlasFormCompareView.Cells(mRows[0])[1]);
  Assert.IsTrue(mRows[1].Kind = TAtlasFormRowKind.Position);
  Assert.AreEqual('    pnlOben|Left|8|16'#10 + '    pnlOben|Width||200'#10 + 'pnlOben|Caption|''Oben''|''Kopf''',
    LinesOf(Copy(mRows, 1, 3)));
end;

procedure TAtlasFormCompareViewTests.ToggleOpensAndCloses;
var
  mExpanded: TArray<string>;
begin
  mExpanded := TAtlasFormCompareView.Toggled(['Panel1'], 'pnlOben');
  Assert.AreEqual('Panel1,pnlOben', string.Join(',', mExpanded));
  mExpanded := TAtlasFormCompareView.Toggled(mExpanded, 'panel1');
  Assert.AreEqual('pnlOben', string.Join(',', mExpanded));
end;

procedure TAtlasFormCompareViewTests.SearchFindsComponentPropertyAndValue;
begin
  Assert.AreEqual(1, Integer(Length(TAtlasFormCompareView.Rows(Changes, nil, 'ERNEUT'))));
  Assert.AreEqual(1, Integer(Length(TAtlasFormCompareView.Rows(Changes, nil, 'picture'))));
  Assert.AreEqual(1, Integer(Length(TAtlasFormCompareView.Rows(Changes, nil, 'kopf'))));
  Assert.AreEqual(1, Integer(Length(TAtlasFormCompareView.Rows(Changes, nil, 'tlabel'))));
  Assert.AreEqual(0, Integer(Length(TAtlasFormCompareView.Rows(Changes, nil, 'gibtesnicht'))));
end;

procedure TAtlasFormCompareViewTests.CellsNameAddedRemovedAndRenamed;
var
  mRow: TAtlasFormCompareRow;
begin
  mRow := Default(TAtlasFormCompareRow);
  mRow.Change.Component := 'btnOk';
  mRow.Change.TypeName := 'TButton';
  mRow.Change.OldValue := 'Button1';
  mRow.Change.NewValue := 'btnOk';
  mRow.Change.Kind := TAtlasFormChangeKind.Renamed;
  Assert.AreEqual('btnOk|umbenannt|Button1|btnOk', LinesOf([mRow]));
  mRow.Change.Kind := TAtlasFormChangeKind.Moved;
  Assert.AreEqual('btnOk|verschoben|Button1|btnOk', LinesOf([mRow]));
  mRow.Change.Kind := TAtlasFormChangeKind.TypeChanged;
  Assert.AreEqual('btnOk|Klasse geändert|Button1|btnOk', LinesOf([mRow]));
end;

procedure TAtlasFormCompareViewTests.CellsShowDataSizesInsteadOfHex;
var
  mRow: TAtlasFormCompareRow;
begin
  mRow := Default(TAtlasFormCompareRow);
  mRow.Change := PropertyChange('Data', '', '');
  mRow.Change.IsData := True;
  mRow.Change.NewSize := 512;
  mRow.Change.Kind := TAtlasFormChangeKind.PropertyAdded;
  Assert.AreEqual('Memo1|Data||Binärdaten (512 B)', LinesOf([mRow]));
  mRow.Change.OldSize := 100;
  mRow.Change.Kind := TAtlasFormChangeKind.PropertyRemoved;
  Assert.AreEqual('Memo1|Data|Binärdaten (100 B)|', LinesOf([mRow]));
end;

procedure TAtlasFormCompareViewTests.CellsStayOnOneLine;
var
  mRow: TAtlasFormCompareRow;
  mCells: TArray<string>;
begin
  mRow := Default(TAtlasFormCompareRow);
  mRow.Change := PropertyChange('Lines.Strings', '('#13#10'      ''a'''#13#10'      ''b'')',
    StringOfChar(Char('x'), 1000));
  mCells := TAtlasFormCompareView.Cells(mRow);
  Assert.AreEqual('( ''a'' ''b'')', mCells[2]);
  Assert.IsTrue(mCells[3].Length <= TAtlasFormCompareView.cMaxCell);
  Assert.IsTrue(mCells[3].EndsWith('…'));
end;

procedure TAtlasFormCompareViewTests.SummaryCountsLinesAndJoinedPositions;
var
  mOne: TAtlasFormChanges;
begin
  Assert.AreEqual('7 Änderungen · 2 Positionszeilen zusammengefasst', TAtlasFormCompareView.Summary(Changes));
  mOne := Copy(Changes, 0, 1);
  Assert.AreEqual('1 Änderung', TAtlasFormCompareView.Summary(mOne));
  Assert.AreEqual('Keine Änderungen an Komponenten', TAtlasFormCompareView.Summary(nil));
end;

procedure TAtlasFormCompareViewTests.DetailsShowWholeValuesAndPositions;
var
  mRow: TAtlasFormCompareRow;
  mOld: string;
begin
  mRow := Default(TAtlasFormCompareRow);
  mOld := '(''a''' + sLineBreak + '''b'')';
  mRow.Change := PropertyChange('Lines.Strings', mOld, '(''c'')');
  Assert.AreEqual(string.Join(sLineBreak, ['Memo1: TMemo · Lines.Strings', 'Vorher:', mOld, 'Nachher:', '(''c'')']),
    TAtlasFormCompareView.Details([mRow.Change], mRow));
  mRow := TAtlasFormCompareView.Rows(Changes, nil, 'pnlOben')[0];
  Assert.AreEqual(string.Join(sLineBreak, ['pnlOben: TPanel · 2 Positionen', 'Left: 8 → 16', 'Width: – → 200']),
    TAtlasFormCompareView.Details(Changes, mRow));
end;

procedure TAtlasFormCompareViewTests.InheritedComponentsNeedTheNote;
begin
  Assert.IsTrue(TAtlasFormCompareView.HasInherited(Changes));
  Assert.IsFalse(TAtlasFormCompareView.HasInherited(Copy(Changes, 0, 2)));
end;

procedure TAtlasFormCompareViewTests.BaseNeedsANameForBranchAndRevision;
var
  mBase: TAtlasVcsBase;
begin
  Assert.IsTrue(TAtlasFormCompareView.BaseOf(TAtlasVcsBaseKind.WorkingCopy, '', mBase));
  Assert.IsTrue(mBase.Kind = TAtlasVcsBaseKind.WorkingCopy);
  Assert.IsFalse(TAtlasFormCompareView.BaseOf(TAtlasVcsBaseKind.Branch, ' ', mBase));
  Assert.IsTrue(TAtlasFormCompareView.BaseOf(TAtlasVcsBaseKind.Revision, ' r42 ', mBase));
  Assert.IsTrue(mBase.Kind = TAtlasVcsBaseKind.Revision);
  Assert.AreEqual('r42', mBase.Name);
end;

procedure TAtlasFormCompareViewTests.HeadingNamesFileAndBase;
begin
  Assert.AreEqual('KundenFrame.dfm · Arbeitskopie ↔ HEAD/BASE',
    TAtlasFormCompareView.Heading(TPath.Combine('Kasse', 'KundenFrame.dfm'), TAtlasVcsBase.FromText('')));
  Assert.AreEqual('KundenFrame.dfm · Arbeitskopie ↔ Branch feature/x',
    TAtlasFormCompareView.Heading(TPath.Combine('Kasse', 'KundenFrame.dfm'),
    TAtlasVcsBase.FromText('branch:feature/x')));
  Assert.AreEqual('KundenFrame.dfm · Arbeitskopie ↔ Revision 42',
    TAtlasFormCompareView.Heading(TPath.Combine('Kasse', 'KundenFrame.dfm'), TAtlasVcsBase.FromText('revision:42')));
end;

procedure TAtlasFormCompareViewTests.RowIsFoundAgainAfterRefresh;
var
  mClosed: TAtlasFormCompareRows;
  mOpen: TAtlasFormCompareRows;
begin
  mClosed := TAtlasFormCompareView.Rows(Changes, nil, '');
  mOpen := TAtlasFormCompareView.Rows(Changes, ['pnlOben'], '');
  // Aufgeklappt rutscht die Zeile um die Positionen nach unten.
  Assert.AreEqual(TAtlasFormCompareView.Key(mClosed[3]), TAtlasFormCompareView.Key(mOpen[5]));
  Assert.AreEqual(TAtlasFormCompareView.Key(mClosed[2]), TAtlasFormCompareView.Key(mOpen[2]));
end;

procedure TAtlasFormCompareViewTests.EveryRowHasItsOwnKey;
var
  mRow: TAtlasFormCompareRow;
  mKeys: TStringList;
begin
  mKeys := TStringList.Create;
  try
    mKeys.Sorted := True;
    mKeys.Duplicates := dupError;
    for mRow in TAtlasFormCompareView.Rows(Changes, ['pnlOben'], '') do
    begin
      mKeys.Add(TAtlasFormCompareView.Key(mRow));
    end;
    Assert.AreEqual(Integer(Length(TAtlasFormCompareView.Rows(Changes, ['pnlOben'], ''))), Integer(mKeys.Count));
  finally
    mKeys.Free;
  end;
end;

procedure TAtlasFormCompareViewTests.FailureNamesTheReason;
begin
  Assert.AreEqual('Das Formular gibt es in diesem Stand nicht: Branch release/2.', TAtlasFormCompareView.Failure(
    TAtlasVcsOutcome.Failed, TAtlasVcsBase.FromText('branch:release/2')));
  Assert.AreEqual('Das Formular gibt es in diesem Stand nicht: HEAD/BASE.', TAtlasFormCompareView.Failure(
    TAtlasVcsOutcome.Failed, TAtlasVcsBase.FromText('')));
  Assert.AreEqual('Die Versionsverwaltung hat nicht rechtzeitig geantwortet.', TAtlasFormCompareView.Failure(
    TAtlasVcsOutcome.TimedOut, TAtlasVcsBase.FromText('')));
  Assert.IsTrue(TAtlasFormCompareView.Failure(TAtlasVcsOutcome.LoginNeeded, TAtlasVcsBase.FromText('')).Contains(
    'Zugangsdaten'));
  Assert.IsTrue(TAtlasFormCompareView.Failure(TAtlasVcsOutcome.NoWorkingCopy, TAtlasVcsBase.FromText('')).Contains(
    'keine Arbeitskopie'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormCompareViewTests);

end.
