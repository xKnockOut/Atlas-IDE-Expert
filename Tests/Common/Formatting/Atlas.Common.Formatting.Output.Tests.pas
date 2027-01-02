unit Atlas.Common.Formatting.Output.Tests;

// Tests für die Ausgabe von --format-check und --format-write (#1358): Text,
// JSON, Diff, Zusammenfassung und Exit-Codes.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFormatOutputTests = class
  public
    [Test]
    procedure TextShowsFirstDeviations;
    [Test]
    procedure TextNamesSyntaxErrorAndWrittenFiles;
    [Test]
    procedure JsonListsAllDeviations;
    [Test]
    procedure DiffIsUnified;
    [Test]
    procedure ExitCodes;
    [Test]
    procedure SummaryCountsFiles;
    [Test]
    procedure DiffMarksMissingLineBreak;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Formatting.Contract,
  Editing.Internals.FormatCheck,
  Atlas.Common.Findings.Output,
  Atlas.Common.Formatting.Output;

function FileOf(const APath, AText: string): TFormattedFile;
begin
  Result := TFormattedFile.Create(APath, TFormatCheck.Run(AText, TFormatStyle.Default, TFormatScope.All,
    Default(TPreprocessorOptions)));
end;

const
  cClean = 'procedure P;'#10'begin'#10'  A := 1;'#10'end;';
  cIndented = 'procedure P;'#10'begin'#10'   A := 1;'#10'end;';
  cBroken = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  if then;'#10'end;'#10'end.';

{ TFormatOutputTests }

procedure TFormatOutputTests.TextShowsFirstDeviations;
var
  mText, mBody: string;
  mIndex: Integer;
begin
  mBody := 'procedure P;'#10'begin';
  for mIndex := 1 to 7 do
  begin
    mBody := mBody + #10'   A := 1;';
  end;
  mBody := mBody + #10'end;';
  mText := TFormatOutput.Render([FileOf('a.pas', cClean), FileOf('Sub\b.pas', mBody)], TFormatOutputKind.Text, False);
  Assert.IsFalse(mText.Contains('a.pas'), mText);
  Assert.IsTrue(mText.Contains('Sub\b.pas: 7 Abweichungen'), mText);
  Assert.IsTrue(mText.Contains('  Zeile 3: Einrückung 3 statt 2'), mText);
  Assert.IsTrue(mText.Contains('  Zeile 7: Einrückung 3 statt 2'), mText);
  Assert.IsFalse(mText.Contains('Zeile 8:'), mText);
  Assert.IsTrue(mText.Contains('… und 2 weitere'), mText);
end;

procedure TFormatOutputTests.TextNamesSyntaxErrorAndWrittenFiles;
var
  mWritten: TFormattedFile;
  mText: string;
begin
  mWritten := FileOf('b.pas', cIndented);
  mWritten.Written := True;
  mText := TFormatOutput.Render([FileOf('a.pas', cBroken), mWritten], TFormatOutputKind.Text, True);
  Assert.IsTrue(mText.Contains('a.pas(6,'), mText);
  Assert.IsTrue(mText.Contains('Syntaxfehler, nicht formatiert'), mText);
  Assert.IsTrue(mText.Contains('b.pas: formatiert (1 Abweichungen)'), mText);
end;

/// <summary>Prüft die Datei mit Abweichung in der JSON-Ausgabe von JsonListsAllDeviations.</summary>
procedure AssertDeviatingFile(AFile: TJSONObject);
var
  mDeviations: TJSONArray;
  mDeviation: TJSONObject;
  mPath, mKind: string;
  mLine: Integer;
begin
  mPath := AFile.GetValue<string>('path');
  Assert.AreEqual('Sub/b.pas', mPath);
  mDeviations := AFile.GetValue<TJSONArray>('deviations');
  mDeviation := mDeviations.Items[0] as TJSONObject;
  mLine := mDeviation.GetValue<Integer>('line');
  mKind := mDeviation.GetValue<string>('kind');
  Assert.AreEqual(3, mLine);
  Assert.AreEqual('indent', mKind);
end;

/// <summary>Prüft die Datei mit Syntaxfehler in der JSON-Ausgabe von JsonListsAllDeviations.</summary>
procedure AssertBrokenFile(AFile: TJSONObject);
var
  mSyntax: TJSONObject;
  mSyntaxLine: Integer;
begin
  mSyntax := AFile.GetValue<TJSONObject>('syntaxError');
  mSyntaxLine := mSyntax.GetValue<Integer>('line');
  Assert.AreEqual(6, mSyntaxLine);
end;

/// <summary>Prüft die Zusammenfassung in der JSON-Ausgabe von JsonListsAllDeviations.</summary>
procedure AssertSummary(AJson: TJSONObject);
var
  mCount, mChanged, mSyntaxErrors: Integer;
begin
  mCount := AJson.GetValue<Integer>('summary.files');
  mChanged := AJson.GetValue<Integer>('summary.changed');
  mSyntaxErrors := AJson.GetValue<Integer>('summary.syntaxErrors');
  Assert.AreEqual(3, mCount);
  Assert.AreEqual(1, mChanged);
  Assert.AreEqual(1, mSyntaxErrors);
end;

procedure TFormatOutputTests.JsonListsAllDeviations;
var
  mJson: TJSONValue;
  mFiles: TJSONArray;
  mText, mMode: string;
begin
  mText := TFormatOutput.Render([FileOf('a.pas', cClean), FileOf('Sub\b.pas', cIndented), FileOf('c.pas', cBroken)],
    TFormatOutputKind.Json, False);
  mJson := TJSONObject.ParseJSONValue(mText);
  try
    Assert.IsTrue(mJson is TJSONObject, mText);
    mMode := TJSONObject(mJson).GetValue<string>('mode');
    Assert.AreEqual('check', mMode);
    mFiles := TJSONObject(mJson).GetValue<TJSONArray>('files');
    Assert.AreEqual(2, Integer(mFiles.Count));
    AssertDeviatingFile(mFiles.Items[0] as TJSONObject);
    AssertBrokenFile(mFiles.Items[1] as TJSONObject);
    AssertSummary(TJSONObject(mJson));
  finally
    mJson.Free;
  end;
end;

procedure TFormatOutputTests.DiffIsUnified;
var
  mText: string;
begin
  mText := TFormatOutput.Render([FileOf('a.pas', cClean), FileOf('Sub\b.pas', cIndented)], TFormatOutputKind.Diff,
    False);
  Assert.AreEqual('--- a/Sub/b.pas'#10'+++ b/Sub/b.pas'#10'@@ -1,4 +1,4 @@'#10' procedure P;'#10' begin'#10 +
    '-   A := 1;'#10'+  A := 1;'#10' end;'#10'\ No newline at end of file'#10, mText);
  // Ein Umbruch am Ende beider Texte ist keine eigene Zeile.
  mText := TFormatOutput.Render([FileOf('c.pas', cIndented + #10)], TFormatOutputKind.Diff, False);
  Assert.IsTrue(mText.EndsWith(' end;'#10), mText);
end;

procedure TFormatOutputTests.ExitCodes;
var
  mFailed: TFormattedFile;
begin
  Assert.AreEqual(TFindingsOutput.cExitClean, TFormatOutput.ExitCode([FileOf('a.pas', cClean)], False));
  Assert.AreEqual(TFindingsOutput.cExitFindings, TFormatOutput.ExitCode([FileOf('a.pas', cClean),
    FileOf('b.pas', cIndented)], False));
  // Beim Schreiben ist eine Abweichung erledigt, ein Syntaxfehler nicht.
  Assert.AreEqual(TFindingsOutput.cExitClean, TFormatOutput.ExitCode([FileOf('b.pas', cIndented)], True));
  Assert.AreEqual(TFindingsOutput.cExitFindings, TFormatOutput.ExitCode([FileOf('c.pas', cBroken)], True));
  Assert.AreEqual(TFindingsOutput.cExitFindings, TFormatOutput.ExitCode([FileOf('c.pas', cBroken)], False));
  mFailed := FileOf('b.pas', cIndented);
  mFailed.Error := 'gesperrt';
  Assert.AreEqual(TFindingsOutput.cExitFailure, TFormatOutput.ExitCode([mFailed], True));
end;

procedure TFormatOutputTests.SummaryCountsFiles;
begin
  Assert.AreEqual('Formatierung: 1 von 3 Dateien weichen ab, 1 mit Syntaxfehlern nicht formatiert',
    TFormatOutput.Summary([FileOf('a.pas', cClean), FileOf('b.pas', cIndented), FileOf('c.pas', cBroken)], False));
  Assert.AreEqual('Formatierung: 0 von 1 Dateien geschrieben',
    TFormatOutput.Summary([FileOf('b.pas', cIndented)], True));
end;

procedure TFormatOutputTests.DiffMarksMissingLineBreak;
var
  mOutcome: TFormatOutcome;
begin
  // Nur der Umbruch am Dateiende fehlt: eine geänderte Zeile mit Kennzeichen wie bei diff -u, keine Leerzeile.
  mOutcome := Default(TFormatOutcome);
  mOutcome.Original := 'begin'#10'end;';
  mOutcome.Formatted := 'begin'#10'end;'#10;
  Assert.AreEqual('--- a/a.pas'#10'+++ b/a.pas'#10'@@ -1,2 +1,2 @@'#10' begin'#10'-end;'#10 +
    '\ No newline at end of file'#10'+end;'#10,
    TFormatOutput.Render([TFormattedFile.Create('a.pas', mOutcome)], TFormatOutputKind.Diff, False));
end;

initialization
  TDUnitX.RegisterTestFixture(TFormatOutputTests);

end.
