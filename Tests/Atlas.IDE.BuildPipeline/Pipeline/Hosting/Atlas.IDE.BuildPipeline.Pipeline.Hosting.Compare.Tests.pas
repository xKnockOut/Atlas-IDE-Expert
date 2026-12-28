unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare.Tests;

// Tests für die Zeilen des Vergleichs in der Zusammenfassung (#2637): Texte deutsch und englisch, Größen und Dauer,
// Hervorhebung ab der Schwelle; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildCompareLinesTests = class
  public
    [TearDown]
    procedure BackToGerman;
    /// <summary>Ohne Vergleich oder ohne etwas Auffälliges keine Zeile.</summary>
    [Test]
    procedure NothingToSayMeansNoRows;
    /// <summary>Neue Meldung: Zeile mit Code und Text und der Fundstelle für den Sprung.</summary>
    [Test]
    procedure NewMessageJumpsToItsLocation;
    /// <summary>Mehr neue Meldungen als Zeilen: eine Zeile mit der Restzahl, Einzahl bei einer.</summary>
    [Test]
    procedure MoreRowCountsTheRest;
    /// <summary>Weggefallene Warnungen und Hinweise in der Zählweise der Zusammenfassung.</summary>
    [Test]
    procedure GoneRowUsesBuildCounts;
    /// <summary>Dauer: unter 10 s mit Zehntel, sonst ganze Sekunden; ab der Schwelle mit „!“ und Prozent.</summary>
    [Test]
    procedure DurationRow;
    /// <summary>Größe: Name, Größe und Unterschied mit Vorzeichen; ab der Schwelle mit „!“ und Prozent.</summary>
    [Test]
    procedure SizeRow;
    /// <summary>Englisch: Wörter und Dezimalpunkt.</summary>
    [Test]
    procedure EnglishUsesWordsAndPoint;
    /// <summary>Reihenfolge: neue Meldungen, Rest, weggefallen, Dauer, Größe.</summary>
    [Test]
    procedure RowsComeInOrder;
    /// <summary>Größen in B, KB, MB und GB mit einer Nachkommastelle.</summary>
    [Test]
    procedure BytesPickTheUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare;

const
  cMegabyte = 1048576;

procedure TAtlasBuildCompareLinesTests.BackToGerman;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

function Shown: TAtlasCompareView;
begin
  Result := Default(TAtlasCompareView);
  Result.Shown := True;
end;

function NewMessage(const ACode, AText: string; ALine: Integer): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := TAtlasCompilerSeverity.Warning;
  Result.Code := ACode;
  Result.Text := AText;
  Result.FileName := 'C:\P\Neu.pas';
  Result.Line := ALine;
  Result.Column := 3;
end;

procedure TAtlasBuildCompareLinesTests.NothingToSayMeansNoRows;
var
  mView: TAtlasCompareView;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual(0, Integer(Length(TAtlasBuildCompareLines.Rows(Default(TAtlasCompareView)))), 'nicht gezeigt');
  mView := Shown;
  mView.MessagesCompared := True;
  Assert.AreEqual(0, Integer(Length(TAtlasBuildCompareLines.Rows(mView))), 'nichts neu, nichts weggefallen');
end;

procedure TAtlasBuildCompareLinesTests.NewMessageJumpsToItsLocation;
var
  mView: TAtlasCompareView;
  mRows: TArray<TAtlasCompareRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mView := Shown;
  mView.MessagesCompared := True;
  mView.NewMessages := TArray<TAtlasCompilerMessage>.Create(NewMessage('W1001', 'Variable nie benutzt', 5));
  mView.NewTotal := 1;
  mRows := TAtlasBuildCompareLines.Rows(mView);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('neu: W1001 Variable nie benutzt', mRows[0].Text);
  Assert.AreEqual('C:\P\Neu.pas', mRows[0].FileName);
  Assert.AreEqual(5, mRows[0].Line);
  Assert.AreEqual(3, mRows[0].Column);
  Assert.IsTrue(mRows[0].Severity = TAtlasCompilerSeverity.Warning);
  mView.NewMessages[0].Code := '';
  Assert.AreEqual('neu: Variable nie benutzt', TAtlasBuildCompareLines.Rows(mView)[0].Text, 'ohne Code');
end;

procedure TAtlasBuildCompareLinesTests.MoreRowCountsTheRest;
var
  mView: TAtlasCompareView;
  mRows: TArray<TAtlasCompareRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mView := Shown;
  mView.MessagesCompared := True;
  mView.NewMessages := TArray<TAtlasCompilerMessage>.Create(NewMessage('W1001', 'A', 1));
  mView.NewTotal := 4;
  mRows := TAtlasBuildCompareLines.Rows(mView);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('… und 3 weitere neue Meldungen', mRows[1].Text);
  Assert.AreEqual('', mRows[1].FileName);
  mView.NewTotal := 2;
  Assert.AreEqual('… und 1 weitere neue Meldung', TAtlasBuildCompareLines.Rows(mView)[1].Text);
end;

procedure TAtlasBuildCompareLinesTests.GoneRowUsesBuildCounts;
var
  mView: TAtlasCompareView;
  mRows: TArray<TAtlasCompareRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mView := Shown;
  mView.MessagesCompared := True;
  mView.GoneHints := 2;
  mRows := TAtlasBuildCompareLines.Rows(mView);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('weggefallen: 2 Hinweise', mRows[0].Text);
  mView.GoneWarnings := 1;
  Assert.AreEqual('weggefallen: ' + TAtlasStrings.BuildCounts(1, 2), TAtlasBuildCompareLines.Rows(mView)[0].Text);
end;

procedure TAtlasBuildCompareLinesTests.DurationRow;
var
  mView: TAtlasCompareView;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mView := Shown;
  mView.DurationKnown := True;
  mView.DurationMs := 41000;
  mView.BeforeMs := 38000;
  Assert.AreEqual('Dauer 41 s (vorher 38 s)', TAtlasBuildCompareLines.Rows(mView)[0].Text);
  mView.DurationMs := 57000;
  mView.DurationHot := True;
  Assert.AreEqual('! Dauer 57 s (vorher 38 s, +50 %)', TAtlasBuildCompareLines.Rows(mView)[0].Text);
  mView.DurationHot := False;
  mView.DurationMs := 5240;
  mView.BeforeMs := 3000;
  Assert.AreEqual('Dauer 5,2 s (vorher 3,0 s)', TAtlasBuildCompareLines.Rows(mView)[0].Text, 'unter 10 s mit Zehntel');
  mView.DurationMs := 12400;
  mView.BeforeMs := 14700;
  Assert.AreEqual('Dauer 12 s (vorher 15 s)', TAtlasBuildCompareLines.Rows(mView)[0].Text, 'gerundet, kürzer');
end;

procedure TAtlasBuildCompareLinesTests.SizeRow;
var
  mView: TAtlasCompareView;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mView := Shown;
  mView.SizeKnown := True;
  mView.OutputName := 'Kasse.exe';
  mView.SizeBytes := 32 * cMegabyte + 8 * cMegabyte div 10;
  mView.BeforeBytes := 29 * cMegabyte + 9 * cMegabyte div 10;
  Assert.AreEqual('Kasse.exe 32,8 MB (+2,9 MB)', TAtlasBuildCompareLines.Rows(mView)[0].Text);
  mView.SizeBytes := 35 * cMegabyte + 2 * cMegabyte div 10;
  mView.BeforeBytes := 32 * cMegabyte;
  mView.SizeHot := True;
  Assert.AreEqual('! Kasse.exe 35,2 MB (+3,2 MB, +10 %)', TAtlasBuildCompareLines.Rows(mView)[0].Text);
  mView.SizeHot := False;
  mView.SizeBytes := 31 * cMegabyte;
  Assert.AreEqual('Kasse.exe 31,0 MB (-1,0 MB)', TAtlasBuildCompareLines.Rows(mView)[0].Text, 'kleiner');
  mView.SizeBytes := 32 * cMegabyte;
  Assert.AreEqual('Kasse.exe 32,0 MB (±0 B)', TAtlasBuildCompareLines.Rows(mView)[0].Text, 'unverändert');
  mView.SizeBytes := 32 * cMegabyte + 2048;
  Assert.AreEqual('Kasse.exe 32,0 MB (+2,0 KB)', TAtlasBuildCompareLines.Rows(mView)[0].Text, 'kleiner Unterschied');
end;

procedure TAtlasBuildCompareLinesTests.EnglishUsesWordsAndPoint;
var
  mView: TAtlasCompareView;
  mRows: TArray<TAtlasCompareRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  mView := Shown;
  mView.MessagesCompared := True;
  mView.NewMessages := TArray<TAtlasCompilerMessage>.Create(NewMessage('W1001', 'Unused', 5));
  mView.NewTotal := 3;
  mView.GoneHints := 1;
  mView.DurationKnown := True;
  mView.DurationMs := 5240;
  mView.BeforeMs := 3000;
  mView.SizeKnown := True;
  mView.OutputName := 'Kasse.exe';
  mView.SizeBytes := 32 * cMegabyte + 8 * cMegabyte div 10;
  mView.BeforeBytes := 29 * cMegabyte + 9 * cMegabyte div 10;
  mRows := TAtlasBuildCompareLines.Rows(mView);
  Assert.AreEqual(5, Integer(Length(mRows)));
  Assert.AreEqual('new: W1001 Unused', mRows[0].Text);
  Assert.AreEqual('… and 2 more new messages', mRows[1].Text);
  Assert.AreEqual('gone: 1 hint', mRows[2].Text);
  Assert.AreEqual('Duration 5.2 s (before 3.0 s)', mRows[3].Text);
  Assert.AreEqual('Kasse.exe 32.8 MB (+2.9 MB)', mRows[4].Text);
end;

procedure TAtlasBuildCompareLinesTests.RowsComeInOrder;
var
  mView: TAtlasCompareView;
  mRows: TArray<TAtlasCompareRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mView := Shown;
  mView.MessagesCompared := True;
  mView.NewMessages := TArray<TAtlasCompilerMessage>.Create(NewMessage('W1001', 'A', 1), NewMessage('W1002', 'B', 2));
  mView.NewTotal := 3;
  mView.GoneWarnings := 1;
  mView.DurationKnown := True;
  mView.DurationMs := 41000;
  mView.BeforeMs := 38000;
  mView.SizeKnown := True;
  mView.OutputName := 'Kasse.exe';
  mView.SizeBytes := cMegabyte;
  mView.BeforeBytes := cMegabyte;
  mRows := TAtlasBuildCompareLines.Rows(mView);
  Assert.AreEqual(6, Integer(Length(mRows)));
  Assert.AreEqual('neu: W1001 A', mRows[0].Text);
  Assert.AreEqual('neu: W1002 B', mRows[1].Text);
  Assert.AreEqual('… und 1 weitere neue Meldung', mRows[2].Text);
  Assert.AreEqual('weggefallen: 1 Warnung', mRows[3].Text);
  Assert.IsTrue(mRows[4].Text.StartsWith('Dauer'));
  Assert.IsTrue(mRows[5].Text.StartsWith('Kasse.exe'));
end;

procedure TAtlasBuildCompareLinesTests.BytesPickTheUnit;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('0 B', TAtlasBuildCompareLines.Bytes(0));
  Assert.AreEqual('1023 B', TAtlasBuildCompareLines.Bytes(1023));
  Assert.AreEqual('1,0 KB', TAtlasBuildCompareLines.Bytes(1024));
  Assert.AreEqual('1,5 KB', TAtlasBuildCompareLines.Bytes(1536));
  Assert.AreEqual('1,0 MB', TAtlasBuildCompareLines.Bytes(cMegabyte));
  Assert.AreEqual('2,5 GB', TAtlasBuildCompareLines.Bytes(Int64(5) * 512 * cMegabyte));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildCompareLinesTests);

end.
