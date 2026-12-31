unit Atlas.IDE.VersionControl.LocalHistory.Hosting.View.Tests;

// Was das Fenster „Atlas-Lokaler Verlauf“ (#4005) schreibt und färbt: Zeiten, Ereignisse, Unterschiede, Status- und
// Leertexte, wann die Befehle gelten und wie sich Stände und Dateien die Höhe teilen. Ohne VCL.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryViewTests = class
  private
    FLanguage: TAtlasLanguage;
    FView: TAtlasLocalHistoryView;
    /// <summary>Weltzeit zur Ortszeit AHour:AMinute am Tag ADay des Dezember 2026.</summary>
    class function Utc(ADay, AHour, AMinute: Integer): TDateTime; static;
    /// <summary>Text eines Stands der Art AKind mit dem Zusatz AText.</summary>
    class function Caption(AKind: TAtlasLocalHistoryKind; const AText: string = ''): string; static;
    /// <summary>Datei mit dem Unterschied ADifference.</summary>
    class function Row(ADifference: TAtlasLocalHistoryDifference): TAtlasLocalHistoryFileRow; static;
    /// <summary>Spalte „Änderung“ für eine Datei mit AAdded neuen und ARemoved entfernten Zeilen.</summary>
    class function Lines(AAdded, ARemoved: Integer): string; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TimeNamesTodayAndYesterday;
    /// <summary>Englisch steht der Monat als Wort: Tag und Monat sind nicht zu verwechseln.</summary>
    [Test]
    procedure EnglishTimesNameTheMonth;
    [Test]
    procedure StandLeavesOutToday;
    [Test]
    procedure CaptionsOfAllKinds;
    [Test]
    procedure CaptionsWithoutAddition;
    [Test]
    procedure MarksHaveADiamond;
    [Test]
    procedure FileCountOfNoneIsADash;
    [Test]
    procedure TonesOfEntries;
    [Test]
    procedure ChangeNamesOnlyWhatHappened;
    [Test]
    procedure ChangeInWords;
    [Test]
    procedure ChangeOfADamagedFileIsBad;
    [Test]
    procedure LaterFilesAreMuted;
    [Test]
    procedure HintNamesPathAndReason;
    [Test]
    procedure StatusLine;
    [Test]
    procedure StatusWithoutEntriesIsTheFolder;
    [Test]
    procedure NoticeExplainsErrors;
    [Test]
    procedure MessageComesFirst;
    [Test]
    procedure EmptyListSaysWhy;
    [Test]
    procedure EmptyFilesSayWhy;
    [Test]
    procedure HeadNamesTheEntry;
    [Test]
    procedure CompareNeedsTwoTexts;
    [Test]
    procedure RestoreNeedsAKnownContent;
    [Test]
    procedure CommandsNeedAnEntry;
    [Test]
    procedure FilesGiveWayFirst;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils;

{ TAtlasLocalHistoryViewTests }

procedure TAtlasLocalHistoryViewTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FView := Default(TAtlasLocalHistoryView);
  FView.Phase := TAtlasLocalHistoryPhase.Ready;
  FView.NowUtc := Utc(22, 15, 0);
end;

procedure TAtlasLocalHistoryViewTests.TearDown;
begin
  FView := Default(TAtlasLocalHistoryView);
  TAtlasStrings.Language := FLanguage;
end;

class function TAtlasLocalHistoryViewTests.Utc(ADay, AHour, AMinute: Integer): TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(EncodeDateTime(2026, 12, ADay, AHour, AMinute, 0, 0));
end;

class function TAtlasLocalHistoryViewTests.Caption(AKind: TAtlasLocalHistoryKind; const AText: string): string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  mEntry := Default(TAtlasLocalHistoryEntry);
  mEntry.Kind := AKind;
  mEntry.Text := AText;
  Result := TAtlasLocalHistoryCells.Caption(mEntry);
end;

class function TAtlasLocalHistoryViewTests.Row(ADifference: TAtlasLocalHistoryDifference): TAtlasLocalHistoryFileRow;
begin
  Result := Default(TAtlasLocalHistoryFileRow);
  Result.FileName := 'C:\Projekt\Src\A.pas';
  Result.Relative := 'Src\A.pas';
  Result.Known := True;
  Result.OfEntry := True;
  Result.Measure.Difference := ADifference;
end;

class function TAtlasLocalHistoryViewTests.Lines(AAdded, ARemoved: Integer): string;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  mRow := Row(TAtlasLocalHistoryDifference.Changed);
  mRow.Measure.Added := AAdded;
  mRow.Measure.Removed := ARemoved;
  Result := TAtlasLocalHistoryCells.Change(mRow);
end;

procedure TAtlasLocalHistoryViewTests.TimeNamesTodayAndYesterday;
begin
  Assert.AreEqual('heute 14:52', TAtlasLocalHistoryCells.Time(Utc(22, 14, 52), FView.NowUtc));
  Assert.AreEqual('heute 00:00', TAtlasLocalHistoryCells.Time(Utc(22, 0, 0), FView.NowUtc));
  Assert.AreEqual('gestern 23:59', TAtlasLocalHistoryCells.Time(Utc(21, 23, 59), FView.NowUtc));
  Assert.AreEqual('12.12. 17:05', TAtlasLocalHistoryCells.Time(Utc(12, 17, 5), FView.NowUtc));
  Assert.AreEqual('12.12.2026 17:05', TAtlasLocalHistoryCells.Time(Utc(12, 17, 5), IncYear(FView.NowUtc)));
  Assert.AreEqual('23.12. 08:00', TAtlasLocalHistoryCells.Time(Utc(23, 8, 0), FView.NowUtc), 'Uhr zurückgestellt');
end;

procedure TAtlasLocalHistoryViewTests.EnglishTimesNameTheMonth;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Dec 12, 17:05', TAtlasLocalHistoryCells.Time(Utc(12, 17, 5), FView.NowUtc));
  Assert.AreEqual('Dec 12, 2026 17:05', TAtlasLocalHistoryCells.Time(Utc(12, 17, 5), IncYear(FView.NowUtc)));
end;

procedure TAtlasLocalHistoryViewTests.StandLeavesOutToday;
begin
  Assert.AreEqual('14:47', TAtlasLocalHistoryCells.Stand(Utc(22, 14, 47), FView.NowUtc));
  Assert.AreEqual('gestern 17:20', TAtlasLocalHistoryCells.Stand(Utc(21, 17, 20), FView.NowUtc));
  Assert.AreEqual('22.12. 14:47', TAtlasLocalHistoryCells.LastingStand(Utc(22, 14, 47)),
    'ein gespeicherter Text gilt auch morgen');
end;

procedure TAtlasLocalHistoryViewTests.CaptionsOfAllKinds;
begin
  Assert.AreEqual('◆ Build ok · Win64 Debug', Caption(TAtlasLocalHistoryKind.BuildOk, 'Win64 Debug'));
  Assert.AreEqual('◆ Build mit Fehlern · Win64 Debug', Caption(TAtlasLocalHistoryKind.BuildFailed, 'Win64 Debug'));
  Assert.AreEqual('◆ Tests grün (312 von 312)', Caption(TAtlasLocalHistoryKind.TestsGreen, '312 von 312'));
  Assert.AreEqual('◆ Tests rot (2 von 312)', Caption(TAtlasLocalHistoryKind.TestsRed, '2 von 312'));
  Assert.AreEqual('◆ vor Atlas-Umbau: Methode extrahieren',
    Caption(TAtlasLocalHistoryKind.BeforeEdit, 'Methode extrahieren'));
  Assert.AreEqual('◆ vor git pull', Caption(TAtlasLocalHistoryKind.BeforeVcs, 'git pull'));
  Assert.AreEqual('◆ vor Rücknahme auf 21.12. 17:20',
    Caption(TAtlasLocalHistoryKind.BeforeRestore, '21.12. 17:20'));
  Assert.AreEqual('◆ Marke: vor EventJump', Caption(TAtlasLocalHistoryKind.Own, 'vor EventJump'));
end;

procedure TAtlasLocalHistoryViewTests.CaptionsWithoutAddition;
begin
  Assert.AreEqual('Ausgangsstand', Caption(TAtlasLocalHistoryKind.Baseline));
  Assert.AreEqual('gespeichert', Caption(TAtlasLocalHistoryKind.Saved));
  Assert.AreEqual('◆ Build ok', Caption(TAtlasLocalHistoryKind.BuildOk));
  Assert.AreEqual('◆ Tests rot', Caption(TAtlasLocalHistoryKind.TestsRed));
  Assert.AreEqual('◆ vor Atlas-Umbau', Caption(TAtlasLocalHistoryKind.BeforeEdit));
  Assert.AreEqual('◆ vor einem Befehl der Versionsverwaltung', Caption(TAtlasLocalHistoryKind.BeforeVcs));
  Assert.AreEqual('◆ vor Rücknahme', Caption(TAtlasLocalHistoryKind.BeforeRestore));
  Assert.AreEqual('◆ Marke', Caption(TAtlasLocalHistoryKind.Own));
end;

procedure TAtlasLocalHistoryViewTests.MarksHaveADiamond;
var
  mKind: TAtlasLocalHistoryKind;
begin
  for mKind := Low(TAtlasLocalHistoryKind) to High(TAtlasLocalHistoryKind) do
  begin
    Assert.AreEqual(mKind in cAtlasLocalHistoryMarks, Caption(mKind).StartsWith('◆ '), Ord(mKind).ToString);
  end;
end;

procedure TAtlasLocalHistoryViewTests.FileCountOfNoneIsADash;
begin
  Assert.AreEqual('–', TAtlasLocalHistoryCells.FileCount(0));
  Assert.AreEqual('12', TAtlasLocalHistoryCells.FileCount(12));
end;

procedure TAtlasLocalHistoryViewTests.TonesOfEntries;
const
  cTones: array[TAtlasLocalHistoryKind] of TAtlasLocalHistoryTone = (TAtlasLocalHistoryTone.Normal,
    TAtlasLocalHistoryTone.Normal, TAtlasLocalHistoryTone.Good, TAtlasLocalHistoryTone.Bad,
    TAtlasLocalHistoryTone.Good, TAtlasLocalHistoryTone.Bad, TAtlasLocalHistoryTone.Normal,
    TAtlasLocalHistoryTone.Warning, TAtlasLocalHistoryTone.Normal, TAtlasLocalHistoryTone.Normal);
var
  mKind: TAtlasLocalHistoryKind;
begin
  for mKind := Low(TAtlasLocalHistoryKind) to High(TAtlasLocalHistoryKind) do
  begin
    Assert.AreEqual<TAtlasLocalHistoryTone>(cTones[mKind], TAtlasLocalHistoryCells.EntryTone(mKind),
      Ord(mKind).ToString);
  end;
end;

procedure TAtlasLocalHistoryViewTests.ChangeNamesOnlyWhatHappened;
begin
  Assert.AreEqual('+3 −1', Lines(3, 1));
  Assert.AreEqual('+28', Lines(28, 0));
  Assert.AreEqual('−2', Lines(0, 2));
end;

procedure TAtlasLocalHistoryViewTests.ChangeInWords;
begin
  Assert.AreEqual('…', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Waiting)));
  Assert.AreEqual('unverändert', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Same)));
  Assert.AreEqual('gelöscht', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Missing)));
  Assert.AreEqual('gelöscht', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Gone)));
  Assert.AreEqual('neu', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Created)));
  Assert.AreEqual('unbekannt', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Unknown)));
  Assert.AreEqual('nicht lesbar', TAtlasLocalHistoryCells.Change(Row(TAtlasLocalHistoryDifference.Unreadable)));
end;

procedure TAtlasLocalHistoryViewTests.ChangeOfADamagedFileIsBad;
begin
  Assert.AreEqual<TAtlasLocalHistoryTone>(TAtlasLocalHistoryTone.Bad,
    TAtlasLocalHistoryCells.ChangeTone(Row(TAtlasLocalHistoryDifference.Unreadable)));
  Assert.AreEqual<TAtlasLocalHistoryTone>(TAtlasLocalHistoryTone.Normal,
    TAtlasLocalHistoryCells.ChangeTone(Row(TAtlasLocalHistoryDifference.Changed)));
  Assert.AreEqual<TAtlasLocalHistoryTone>(TAtlasLocalHistoryTone.Muted,
    TAtlasLocalHistoryCells.ChangeTone(Row(TAtlasLocalHistoryDifference.Same)));
end;

procedure TAtlasLocalHistoryViewTests.LaterFilesAreMuted;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  mRow := Row(TAtlasLocalHistoryDifference.Changed);
  Assert.AreEqual<TAtlasLocalHistoryTone>(TAtlasLocalHistoryTone.Normal, TAtlasLocalHistoryCells.FileTone(mRow));
  mRow.OfEntry := False;
  Assert.AreEqual<TAtlasLocalHistoryTone>(TAtlasLocalHistoryTone.Muted, TAtlasLocalHistoryCells.FileTone(mRow));
end;

procedure TAtlasLocalHistoryViewTests.HintNamesPathAndReason;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  mRow := Row(TAtlasLocalHistoryDifference.Changed);
  Assert.AreEqual('Src\A.pas', TAtlasLocalHistoryCells.Hint(mRow));
  mRow.OfEntry := False;
  Assert.AreEqual('Src\A.pas' + sLineBreak + 'erst nach diesem Stand geändert', TAtlasLocalHistoryCells.Hint(mRow));
  mRow := Row(TAtlasLocalHistoryDifference.Unreadable);
  mRow.Measure.Error := 'beschädigt';
  Assert.AreEqual('Src\A.pas' + sLineBreak + 'beschädigt', TAtlasLocalHistoryCells.Hint(mRow));
  Assert.AreEqual('Src\A.pas' + sLineBreak + 'Zu diesem Stand gab es die Datei nicht.',
    TAtlasLocalHistoryCells.Hint(Row(TAtlasLocalHistoryDifference.Created)));
end;

procedure TAtlasLocalHistoryViewTests.StatusLine;
begin
  FView.Root := 'D:\Projekt';
  FView.Totals.Stands := 7;
  FView.Totals.Marks := 6;
  FView.Totals.Days := 3;
  FView.Totals.Bytes := 41 * 1024 * 1024;
  Assert.AreEqual('7 Stände · 6 Marken · 3 Tage · ' + Format('%.1f', [41.0]) + ' MB · Ordner D:\Projekt',
    TAtlasLocalHistoryCells.Status(FView));
  FView.Totals.Stands := 1;
  FView.Totals.Marks := 1;
  FView.Totals.Days := 1;
  Assert.IsTrue(TAtlasLocalHistoryCells.Status(FView).StartsWith('1 Stand · 1 Marke · 1 Tag · '));
end;

procedure TAtlasLocalHistoryViewTests.StatusWithoutEntriesIsTheFolder;
begin
  FView.Root := 'D:\Projekt';
  Assert.AreEqual('Ordner D:\Projekt', TAtlasLocalHistoryCells.Status(FView));
  FView.Root := '';
  Assert.AreEqual('', TAtlasLocalHistoryCells.Status(FView));
end;

procedure TAtlasLocalHistoryViewTests.NoticeExplainsErrors;
begin
  Assert.AreEqual('', TAtlasLocalHistoryCells.Notice(FView));
  FView.LastError := 'Laufwerk schreibgeschützt';
  Assert.AreEqual('Atlas konnte den letzten Stand nicht festhalten (Laufwerk schreibgeschützt). Das Speichern in ' +
    'der IDE ist nicht betroffen.', TAtlasLocalHistoryCells.Notice(FView));
  Assert.IsTrue(TAtlasLocalHistoryCells.NoticeIsBad(FView));
  FView.ReadError := 'gesperrt';
  Assert.AreEqual('Der Verlauf ließ sich nicht lesen (gesperrt).', TAtlasLocalHistoryCells.Notice(FView));
end;

procedure TAtlasLocalHistoryViewTests.MessageComesFirst;
begin
  FView.LastError := 'Laufwerk schreibgeschützt';
  FView.Message := '3 Dateien sind auf dem Stand 14:47.';
  Assert.AreEqual(FView.Message, TAtlasLocalHistoryCells.Notice(FView));
  Assert.IsFalse(TAtlasLocalHistoryCells.NoticeIsBad(FView));
  FView.MessageIsBad := True;
  Assert.IsTrue(TAtlasLocalHistoryCells.NoticeIsBad(FView));
end;

procedure TAtlasLocalHistoryViewTests.EmptyListSaysWhy;
begin
  Assert.IsTrue(TAtlasLocalHistoryCells.EmptyList(FView).StartsWith('Noch keine Stände'));
  FView.Totals.Stands := 3;
  Assert.AreEqual('Kein Stand passt zu Auswahl und Suche.', TAtlasLocalHistoryCells.EmptyList(FView));
  FView.Phase := TAtlasLocalHistoryPhase.Loading;
  Assert.AreEqual('Stände werden gelesen …', TAtlasLocalHistoryCells.EmptyList(FView));
  FView.Phase := TAtlasLocalHistoryPhase.Off;
  Assert.IsTrue(TAtlasLocalHistoryCells.EmptyList(FView).StartsWith('Der lokale Verlauf ist abgeschaltet'));
  FView.Phase := TAtlasLocalHistoryPhase.NoFolder;
  Assert.IsTrue(TAtlasLocalHistoryCells.EmptyList(FView).StartsWith('Kein gespeichertes Projekt'));
end;

procedure TAtlasLocalHistoryViewTests.EmptyFilesSayWhy;
begin
  Assert.AreEqual('', TAtlasLocalHistoryCells.EmptyFiles(FView), 'ohne Stand nichts');
  SetLength(FView.Entries, 1);
  FView.Entries[0].Id := 5;
  FView.Selected := 5;
  Assert.AreEqual('Dateien werden gelesen …', TAtlasLocalHistoryCells.EmptyFiles(FView));
  FView.FilesOf := 5;
  Assert.IsTrue(TAtlasLocalHistoryCells.EmptyFiles(FView).StartsWith('Zu diesem Stand gehört keine Datei'));
end;

procedure TAtlasLocalHistoryViewTests.HeadNamesTheEntry;
begin
  Assert.AreEqual('Dateien des Stands', TAtlasLocalHistoryCells.FilesHead(FView));
  SetLength(FView.Entries, 1);
  FView.Entries[0].Id := 5;
  FView.Entries[0].TimeUtc := Utc(22, 14, 47);
  FView.Selected := 5;
  Assert.AreEqual('Dateien des Stands 14:47', TAtlasLocalHistoryCells.FilesHead(FView));
end;

procedure TAtlasLocalHistoryViewTests.CompareNeedsTwoTexts;
const
  cPossible = [TAtlasLocalHistoryDifference.Waiting, TAtlasLocalHistoryDifference.Same,
    TAtlasLocalHistoryDifference.Changed, TAtlasLocalHistoryDifference.Missing,
    TAtlasLocalHistoryDifference.Created];
var
  mDifference: TAtlasLocalHistoryDifference;
begin
  for mDifference := Low(TAtlasLocalHistoryDifference) to High(TAtlasLocalHistoryDifference) do
  begin
    Assert.AreEqual(mDifference in cPossible, TAtlasLocalHistoryCells.CanCompare(Row(mDifference)),
      Ord(mDifference).ToString);
  end;
end;

procedure TAtlasLocalHistoryViewTests.RestoreNeedsAKnownContent;
const
  cPossible = [TAtlasLocalHistoryDifference.Waiting, TAtlasLocalHistoryDifference.Changed,
    TAtlasLocalHistoryDifference.Missing];
var
  mDifference: TAtlasLocalHistoryDifference;
  mRow: TAtlasLocalHistoryFileRow;
begin
  for mDifference := Low(TAtlasLocalHistoryDifference) to High(TAtlasLocalHistoryDifference) do
  begin
    Assert.AreEqual(mDifference in cPossible, TAtlasLocalHistoryCells.CanRestore(Row(mDifference)),
      Ord(mDifference).ToString);
  end;
  mRow := Row(TAtlasLocalHistoryDifference.Waiting);
  mRow.Known := False;
  Assert.IsFalse(TAtlasLocalHistoryCells.CanRestore(mRow), 'gab es zum Stand nicht');
  mRow.Known := True;
  mRow.Version.Deleted := True;
  Assert.IsFalse(TAtlasLocalHistoryCells.CanRestore(mRow), 'war zum Stand gelöscht');
end;

procedure TAtlasLocalHistoryViewTests.CommandsNeedAnEntry;
begin
  Assert.IsTrue(TAtlasLocalHistoryCells.CanMark(FView));
  Assert.IsFalse(TAtlasLocalHistoryCells.CanRestoreAll(FView));
  FView.Selected := 5;
  SetLength(FView.Entries, 1);
  FView.Entries[0].Id := 5;
  Assert.IsTrue(TAtlasLocalHistoryCells.CanRestoreAll(FView));
  FView.Busy := True;
  Assert.IsFalse(TAtlasLocalHistoryCells.CanRestoreAll(FView));
  Assert.IsFalse(TAtlasLocalHistoryCells.CanMark(FView));
  FView.Busy := False;
  FView.Phase := TAtlasLocalHistoryPhase.Loading;
  Assert.IsFalse(TAtlasLocalHistoryCells.CanRestoreAll(FView));
  Assert.IsFalse(TAtlasLocalHistoryCells.CanMark(FView));
end;

procedure TAtlasLocalHistoryViewTests.FilesGiveWayFirst;
begin
  Assert.AreEqual(110, TAtlasLocalHistoryLayout.FilesHeight(110, 400));
  Assert.AreEqual(90, TAtlasLocalHistoryLayout.FilesHeight(110, 190), 'Stände behalten 100');
  Assert.AreEqual(60, TAtlasLocalHistoryLayout.FilesHeight(110, 120), 'darunter rollt der Inhalt');
  Assert.AreEqual(60, TAtlasLocalHistoryLayout.FilesHeight(10, 400));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryViewTests);

end.
