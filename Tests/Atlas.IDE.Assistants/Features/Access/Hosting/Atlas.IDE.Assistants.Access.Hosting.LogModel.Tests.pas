unit Atlas.IDE.Assistants.Access.Hosting.LogModel.Tests;

// Ansichtsmodell des KI-Protokolls (#2049, #2616): Filter je Assistent in der Reihenfolge des ersten Eintrags,
// Farben je Nummer aus den Platzhaltern der Palette, unbekannte Herkunft gedämpft; Zellen, Kopfzeile und Sperrgründe;
// die Auswahl „Alle Assistenten“ ohne Steuerelement und wann die Knöpfe frei sind (#3990).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsLogModelTests = class
  public
    [Test]
    procedure FiltersByAssistant;
    [Test]
    procedure RowFollowsTheEntry;
    [Test]
    procedure ColorsRepeatAfterThePalette;
    [Test]
    procedure ColorsComeFromThePalette;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsLogTextsTests = class
  public
    [Test]
    procedure CellsOfAnEdit;
    [Test]
    procedure CellsOfASingleLineWithoutMethod;
    [Test]
    procedure CellsOfARevertedEdit;
    [Test]
    procedure CellsOfABuildAndAQuestion;
    [Test]
    procedure EveryKindHasItsOwnCaption;
    [Test]
    procedure HeaderCountsTheSession;
    [Test]
    procedure BlockTextsSayWhy;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasLogAssistantChoiceTests = class
  public
    [Test]
    procedure StartsWithAllAssistants;
    [Test]
    procedure PickShowsOneAssistant;
    [Test]
    procedure PickOutsideTheListShowsAll;
    [Test]
    procedure KeepsTheAssistantWhileItHasEntries;
    [Test]
    procedure ShowsAllWhenTheAssistantIsGone;
    [Test]
    procedure OneAssistantLeavesNothingToChoose;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasLogButtonStatesTests = class
  public
    [Test]
    procedure DiffNeedsAKeptChange;
    [Test]
    procedure OnlyEditsAskForRevert;
    [Test]
    procedure RevertOnlyWithoutBlock;
    [Test]
    procedure SessionDiffNeedsAnEdit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Access.Hosting.LogModel;

function Entry(const AFileName, AClient, ASession: string): TAtlasAssistantsLogEntry;
begin
  Result := Default(TAtlasAssistantsLogEntry);
  Result.FileName := AFileName;
  Result.Client := AClient;
  Result.Session := ASession;
end;

/// <summary>Assistent ohne Sitzung bzw. unbekannt mit ''.</summary>
function Who(const AClient: string): TAtlasAssistantOrigin;
begin
  Result := TAtlasAssistantOrigin.Make(AClient, '');
end;

/// <summary>Änderung der Zeilen 3 bis 5 (+3 / −1) in der Methode TStrings.Load.</summary>
function EditEntry: TAtlasAssistantsLogEntry;
begin
  Result := TAtlasAssistantsLog.EditEntry(TAtlasAssistantsLogKind.Edited, 'C:\P\Atlas.UI.Tracker.Strings.pas', Who(''),
    'a'#10'b'#10'c'#10'd'#10'e'#10, 'a'#10'b'#10'C'#10'D'#10'X'#10'd'#10'e'#10);
  Result.Time := EncodeTime(10, 41, 12, 0);
  Result.Method := 'TStrings.Load';
end;

/// <summary>Eine Zeile (3) ersetzt, ohne Methode.</summary>
function LineEntry: TAtlasAssistantsLogEntry;
begin
  Result := TAtlasAssistantsLog.EditEntry(TAtlasAssistantsLogKind.Edited, 'C:\P\Unit1.pas', Who('Assistent A'),
    'a'#10'b'#10'c'#10, 'a'#10'b'#10'X'#10);
end;

{ TAtlasAssistantsLogModelTests }

procedure TAtlasAssistantsLogModelTests.RowFollowsTheEntry;
var
  mEntries: TArray<TAtlasAssistantsLogEntry>;
begin
  mEntries := TArray<TAtlasAssistantsLogEntry>.Create(LineEntry, LineEntry);
  mEntries[0].Id := 7;
  mEntries[1].Id := 9;
  Assert.AreEqual(1, TAtlasLogFilter.RowOf(mEntries, 9));
  Assert.AreEqual(-1, TAtlasLogFilter.RowOf(mEntries, 6), 'weggefallen');
  Assert.AreEqual(-1, TAtlasLogFilter.RowOf(nil, 7), 'leer');
end;

procedure TAtlasAssistantsLogModelTests.FiltersByAssistant;
var
  mEntries: TArray<TAtlasAssistantsLogEntry>;
  mAssistants: TArray<TAtlasAssistantOrigin>;
begin
  // Älterer Server ohne Herkunft im letzten Eintrag.
  mEntries := TArray<TAtlasAssistantsLogEntry>.Create(Entry('A.pas', 'Assistent A', '3f2a'),
    Entry('P.dproj', 'Assistent B', 'a91b'), Entry('B.pas', 'Assistent A', '3f2a'), Entry('C.pas', '', ''));
  mAssistants := TAtlasLogFilter.AssistantsIn(mEntries);
  Assert.AreEqual(3, Integer(Length(mAssistants)));
  Assert.AreEqual('Assistent A', mAssistants[0].Client);
  Assert.AreEqual('a91b', mAssistants[1].Session);
  Assert.IsFalse(mAssistants[2].IsKnown);
  Assert.AreEqual(2, Integer(Length(TAtlasLogFilter.OfAssistant(mEntries, mAssistants[0]))));
  Assert.AreEqual('P.dproj', TAtlasLogFilter.OfAssistant(mEntries, mAssistants[1])[0].FileName);
  Assert.AreEqual('C.pas', TAtlasLogFilter.OfAssistant(mEntries, mAssistants[2])[0].FileName);
end;

procedure TAtlasAssistantsLogModelTests.ColorsRepeatAfterThePalette;
begin
  Assert.AreEqual(0, TAtlasAssistantColors.ColorIndex(0, 6));
  Assert.AreEqual(5, TAtlasAssistantColors.ColorIndex(5, 6));
  Assert.AreEqual(0, TAtlasAssistantColors.ColorIndex(6, 6));
  Assert.AreEqual(-1, TAtlasAssistantColors.ColorIndex(3, 0));
  Assert.AreEqual(-1, TAtlasAssistantColors.ColorIndex(-1, 6));
end;

procedure TAtlasAssistantsLogModelTests.ColorsComeFromThePalette;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.Light;
  Assert.AreEqual(Cardinal(mColors.Muted), Cardinal(TAtlasAssistantColors.ColorOf(-1, mColors)));
  Assert.AreEqual(Cardinal(mColors.Placeholders[0]), Cardinal(TAtlasAssistantColors.ColorOf(0, mColors)));
  Assert.AreEqual(Cardinal(mColors.Placeholders[1]), Cardinal(TAtlasAssistantColors.ColorOf(1, mColors)));
  Assert.AreNotEqual(Cardinal(TAtlasAssistantColors.ColorOf(0, mColors)),
    Cardinal(TAtlasAssistantColors.ColorOf(1, mColors)));
  Assert.AreEqual(Cardinal(mColors.Placeholders[0]),
    Cardinal(TAtlasAssistantColors.ColorOf(Length(mColors.Placeholders), mColors)));
end;

{ TAtlasAssistantsLogTextsTests }

procedure TAtlasAssistantsLogTextsTests.CellsOfAnEdit;
var
  mCells: TArray<string>;
begin
  mCells := TAtlasAssistantsLogTexts.Cells(EditEntry);
  Assert.AreEqual(5, Integer(Length(mCells)));
  Assert.AreEqual('10:41:12', mCells[0]);
  Assert.AreEqual(TAtlasAssistantsLogTexts.KindCaption(TAtlasAssistantsLogKind.Edited), mCells[1]);
  Assert.AreEqual('', mCells[2], 'älterer Server: kein Assistent');
  Assert.AreEqual('Atlas.UI.Tracker.Strings.pas · ' +
    TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogLines, [3, 5]) + ' · TStrings.Load', mCells[3]);
  Assert.AreEqual(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogPlusMinus, [3, 1]), mCells[4]);
end;

procedure TAtlasAssistantsLogTextsTests.CellsOfASingleLineWithoutMethod;
var
  mCells: TArray<string>;
begin
  // Eine Zeile heißt „Z. 3“, nicht „Z. 3–3“; ohne Methode endet die Stelle ohne Trenner.
  mCells := TAtlasAssistantsLogTexts.Cells(LineEntry);
  Assert.AreEqual('Assistent A', mCells[2]);
  Assert.AreEqual('Unit1.pas · ' + TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogLine, [3]),
    mCells[3]);
  Assert.AreEqual(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogPlusMinus, [1, 1]), mCells[4]);
end;

procedure TAtlasAssistantsLogTextsTests.CellsOfARevertedEdit;
var
  mEntry: TAtlasAssistantsLogEntry;
  mCells: TArray<string>;
begin
  mEntry := LineEntry;
  mEntry.Reverted := True;
  mCells := TAtlasAssistantsLogTexts.Cells(mEntry);
  Assert.AreEqual(TAtlasAssistantsLogTexts.KindCaption(TAtlasAssistantsLogKind.Edited), mCells[1],
    'die Art bleibt „Geändert“');
  Assert.AreEqual(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogPlusMinus, [1, 1]) + ' · ' +
    TAtlasAssistantsLogTexts.KindCaption(TAtlasAssistantsLogKind.Reverted), mCells[4]);
end;

procedure TAtlasAssistantsLogTextsTests.CellsOfABuildAndAQuestion;
var
  mEntry: TAtlasAssistantsLogEntry;
  mCells: TArray<string>;
begin
  mEntry := TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, 'C:\P\Atlas.IDE.Tracker.dproj',
    TAtlasAssistantOrigin.Make('Assistent A', '3f2a'), 'check: 0 Fehler, 2 Warnungen');
  mCells := TAtlasAssistantsLogTexts.Cells(mEntry);
  Assert.AreEqual('Assistent A · 3f2a', mCells[2]);
  Assert.AreEqual('Atlas.IDE.Tracker.dproj', mCells[3]);
  Assert.AreEqual('check: 0 Fehler, 2 Warnungen', mCells[4]);
  mEntry := TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Question, '', Who('Assistent A'), 'Welche? → B');
  mCells := TAtlasAssistantsLogTexts.Cells(mEntry);
  Assert.AreEqual('Assistent A', mCells[2]);
  Assert.AreEqual('', mCells[3]);
  Assert.AreEqual('Welche? → B', mCells[4]);
end;

procedure TAtlasAssistantsLogTextsTests.EveryKindHasItsOwnCaption;
var
  mKind, mOther: Integer;
begin
  for mKind := Ord(Low(TAtlasAssistantsLogKind)) to Ord(High(TAtlasAssistantsLogKind)) do
  begin
    Assert.IsNotEmpty(TAtlasAssistantsLogTexts.KindCaption(TAtlasAssistantsLogKind(mKind)));
    for mOther := mKind + 1 to Ord(High(TAtlasAssistantsLogKind)) do
    begin
      Assert.AreNotEqual(TAtlasAssistantsLogTexts.KindCaption(TAtlasAssistantsLogKind(mKind)),
        TAtlasAssistantsLogTexts.KindCaption(TAtlasAssistantsLogKind(mOther)), Format('Art %d und %d', [mKind, mOther]));
    end;
  end;
end;

procedure TAtlasAssistantsLogTextsTests.HeaderCountsTheSession;
var
  mCounts: TAtlasAssistantsLogCounts;
  mText: string;
begin
  Assert.AreEqual('', TAtlasAssistantsLogTexts.HeaderText(Default(TAtlasAssistantsLogCounts), 0));
  mCounts := Default(TAtlasAssistantsLogCounts);
  mCounts.Edits := 3;
  mCounts.Builds := 1;
  mCounts.Refused := 2;
  mText := TAtlasAssistantsLogTexts.HeaderText(mCounts, EncodeTime(10, 38, 0, 0));
  Assert.Contains(mText, '10:38');
  Assert.AreEqual(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogHeader, ['10:38', 3, 1, 2]), mText);
end;

procedure TAtlasAssistantsLogTextsTests.BlockTextsSayWhy;
begin
  Assert.AreEqual('', TAtlasAssistantsLogTexts.BlockText(TAtlasLogRevertBlock.None));
  // Ohne Änderung gibt es keinen Knopf, also auch keinen Grund.
  Assert.AreEqual('', TAtlasAssistantsLogTexts.BlockText(TAtlasLogRevertBlock.NoChange));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogRevertChanged),
    TAtlasAssistantsLogTexts.BlockText(TAtlasLogRevertBlock.ChangedSince));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogRevertTooLarge),
    TAtlasAssistantsLogTexts.BlockText(TAtlasLogRevertBlock.TooLarge));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogRevertAlready),
    TAtlasAssistantsLogTexts.BlockText(TAtlasLogRevertBlock.AlreadyReverted));
end;

{ TAtlasLogAssistantChoiceTests }

/// <summary>Zwei Sitzungen desselben Clients: A baut und wird abgelehnt, B baut.</summary>
function TwoSessions: TArray<TAtlasAssistantsLogEntry>;
begin
  Result := TArray<TAtlasAssistantsLogEntry>.Create(
    TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, 'A.dproj', TAtlasAssistantOrigin.Make('Assistent A',
    '3f2a'), 'ok'),
    TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, 'B.dproj', TAtlasAssistantOrigin.Make('Assistent A',
    '77c0'), 'ok'),
    TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Refused, 'C.pas', TAtlasAssistantOrigin.Make('Assistent A',
    '3f2a'), 'nein'));
end;

procedure TAtlasLogAssistantChoiceTests.StartsWithAllAssistants;
var
  mChoice: TAtlasLogAssistantChoice;
  mCaptions: TArray<string>;
begin
  mChoice := Default(TAtlasLogAssistantChoice);
  mChoice.SetEntries(TwoSessions);
  Assert.AreEqual(3, Integer(Length(mChoice.Shown)));
  Assert.AreEqual(0, mChoice.ItemIndex);
  Assert.IsTrue(mChoice.CanChoose);
  mCaptions := mChoice.Captions;
  Assert.AreEqual(3, Integer(Length(mCaptions)));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogFilterAll), mCaptions[0]);
  Assert.AreEqual('Assistent A · 3f2a', mCaptions[1]);
  Assert.AreEqual('Assistent A · 77c0', mCaptions[2]);
end;

procedure TAtlasLogAssistantChoiceTests.PickShowsOneAssistant;
var
  mChoice: TAtlasLogAssistantChoice;
begin
  mChoice := Default(TAtlasLogAssistantChoice);
  mChoice.SetEntries(TwoSessions);
  mChoice.Pick(2);
  Assert.AreEqual(1, Integer(Length(mChoice.Shown)));
  Assert.AreEqual('B.dproj', mChoice.Shown[0].FileName);
  Assert.AreEqual(2, mChoice.ItemIndex);
  mChoice.Pick(1);
  Assert.AreEqual(2, Integer(Length(mChoice.Shown)));
  Assert.AreEqual('C.pas', mChoice.Shown[1].FileName);
  Assert.AreEqual(1, mChoice.ItemIndex);
  Assert.AreEqual(3, Integer(Length(mChoice.All)), 'alle Einträge bleiben');
  mChoice.Pick(0);
  Assert.AreEqual(3, Integer(Length(mChoice.Shown)));
  Assert.AreEqual(0, mChoice.ItemIndex);
end;

procedure TAtlasLogAssistantChoiceTests.PickOutsideTheListShowsAll;
var
  mChoice: TAtlasLogAssistantChoice;
begin
  mChoice := Default(TAtlasLogAssistantChoice);
  mChoice.SetEntries(TwoSessions);
  mChoice.Pick(2);
  // Keine Auswahl (-1) oder eine Nummer hinter dem letzten Assistenten: wieder alle.
  mChoice.Pick(3);
  Assert.AreEqual(3, Integer(Length(mChoice.Shown)));
  Assert.AreEqual(0, mChoice.ItemIndex);
  mChoice.Pick(2);
  mChoice.Pick(-1);
  Assert.AreEqual(3, Integer(Length(mChoice.Shown)));
end;

procedure TAtlasLogAssistantChoiceTests.KeepsTheAssistantWhileItHasEntries;
var
  mChoice: TAtlasLogAssistantChoice;
  mEntries: TArray<TAtlasAssistantsLogEntry>;
begin
  mChoice := Default(TAtlasLogAssistantChoice);
  mEntries := TwoSessions;
  mChoice.SetEntries(mEntries);
  mChoice.ShowAssistant(TAtlasAssistantOrigin.Make('Assistent A', '3f2a'), True);
  // Ein neuer Eintrag eines dritten Assistenten verschiebt die Auswahl nicht.
  mChoice.SetEntries(mEntries + [TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, 'D.dproj',
    Who('Assistent C'), 'ok')]);
  Assert.AreEqual(2, Integer(Length(mChoice.Shown)));
  Assert.AreEqual(1, mChoice.ItemIndex);
  Assert.AreEqual(4, Integer(Length(mChoice.Captions)));
  mChoice.ShowAssistant(TAtlasAssistantOrigin.Make('Assistent A', '3f2a'), False);
  Assert.AreEqual(4, Integer(Length(mChoice.Shown)));
  Assert.AreEqual(0, mChoice.ItemIndex);
end;

procedure TAtlasLogAssistantChoiceTests.ShowsAllWhenTheAssistantIsGone;
var
  mChoice: TAtlasLogAssistantChoice;
begin
  mChoice := Default(TAtlasLogAssistantChoice);
  mChoice.SetEntries(TwoSessions);
  mChoice.Pick(1);
  // Nach dem Leeren hat A keine Einträge mehr: wieder alle, auch wenn A später zurückkommt.
  mChoice.SetEntries(Copy(TwoSessions, 1, 1));
  Assert.AreEqual(1, Integer(Length(mChoice.Shown)));
  Assert.AreEqual('B.dproj', mChoice.Shown[0].FileName);
  Assert.AreEqual(0, mChoice.ItemIndex);
  mChoice.SetEntries(TwoSessions);
  Assert.AreEqual(3, Integer(Length(mChoice.Shown)));
end;

procedure TAtlasLogAssistantChoiceTests.OneAssistantLeavesNothingToChoose;
var
  mChoice: TAtlasLogAssistantChoice;
begin
  mChoice := Default(TAtlasLogAssistantChoice);
  Assert.IsFalse(mChoice.CanChoose, 'leer');
  Assert.AreEqual(1, Integer(Length(mChoice.Captions)), 'nur „Alle Assistenten“');
  Assert.AreEqual(0, Integer(Length(mChoice.Shown)));
  mChoice.SetEntries(Copy(TwoSessions, 1, 1));
  Assert.IsFalse(mChoice.CanChoose, 'ein Assistent');
end;

{ TAtlasLogButtonStatesTests }

procedure TAtlasLogButtonStatesTests.DiffNeedsAKeptChange;
var
  mEntry: TAtlasAssistantsLogEntry;
begin
  mEntry := LineEntry;
  Assert.IsTrue(TAtlasLogButtonStates.DiffEnabled(mEntry));
  // Zu große Änderungen behalten ihre Texte nicht: kein Unterschied zu zeigen.
  mEntry.Change.Kept := False;
  Assert.IsFalse(TAtlasLogButtonStates.DiffEnabled(mEntry));
  Assert.IsFalse(TAtlasLogButtonStates.DiffEnabled(TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build,
    'P.dproj', Who('Assistent A'), 'ok')));
end;

procedure TAtlasLogButtonStatesTests.OnlyEditsAskForRevert;
var
  mKind: TAtlasAssistantsLogKind;
  mEntry: TAtlasAssistantsLogEntry;
begin
  mEntry := LineEntry;
  for mKind := Low(TAtlasAssistantsLogKind) to High(TAtlasAssistantsLogKind) do
  begin
    mEntry.Kind := mKind;
    Assert.AreEqual(mKind = TAtlasAssistantsLogKind.Edited, TAtlasLogButtonStates.AsksRevert(mEntry),
      Format('Art %d', [Ord(mKind)]));
  end;
end;

procedure TAtlasLogButtonStatesTests.RevertOnlyWithoutBlock;
var
  mBlock: TAtlasLogRevertBlock;
begin
  for mBlock := Low(TAtlasLogRevertBlock) to High(TAtlasLogRevertBlock) do
  begin
    Assert.AreEqual(mBlock = TAtlasLogRevertBlock.None, TAtlasLogButtonStates.RevertEnabled(mBlock),
      Format('Sperre %d', [Ord(mBlock)]));
  end;
end;

procedure TAtlasLogButtonStatesTests.SessionDiffNeedsAnEdit;
var
  mCounts: TAtlasAssistantsLogCounts;
begin
  mCounts := Default(TAtlasAssistantsLogCounts);
  mCounts.Builds := 2;
  mCounts.Refused := 1;
  Assert.IsFalse(TAtlasLogButtonStates.SessionEnabled(mCounts));
  mCounts.Edits := 1;
  Assert.IsTrue(TAtlasLogButtonStates.SessionEnabled(mCounts));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantsLogModelTests);
  TDUnitX.RegisterTestFixture(TAtlasAssistantsLogTextsTests);
  TDUnitX.RegisterTestFixture(TAtlasLogAssistantChoiceTests);
  TDUnitX.RegisterTestFixture(TAtlasLogButtonStatesTests);

end.
