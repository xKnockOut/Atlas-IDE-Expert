unit Atlas.Common.Compiler.RuleGapReport.Tests;

// Tests der Ausgabe der Regellücken (#3933): Speicher als JSON, Text je Code und Issue-Entwurf als Markdown.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleGapReportTests = class
  public
    /// <summary>Json und Parse geben dieselben Lücken zurück; Format 1.</summary>
    [Test]
    procedure JsonRoundTripKeepsGaps;
    /// <summary>Leerer Text, kein Objekt oder anderes Format: keine Lücken.</summary>
    [Test]
    procedure ParseRejectsOtherInput;
    /// <summary>Text nennt je Code Anzahl und Stellen.</summary>
    [Test]
    procedure TextNamesCodesAndSites;
    /// <summary>Ohne Lücken ein eigener Satz statt einer leeren Ausgabe.</summary>
    [Test]
    procedure TextWithoutGapsSaysSo;
    /// <summary>Issue-Entwurf: Überschrift mit Code, Meldung, Stelle, Ausschnitt als Pascal-Block, Delphi-Version.
    /// </summary>
    [Test]
    procedure IssueDraftIsMarkdown;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport;

const
  cDate = 46000.25;

function Gap(const ACode, AFile: string; ALine: Integer): TRuleGap;
begin
  Result.Code := ACode;
  Result.Text := 'Inkompatible Typen: ''TProc'' und ''TThreadProcedure''';
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Snippet := 'TThread.Queue(nil, mProc);';
  Result.DelphiVersion := '12';
  Result.Date := cDate;
end;

function SampleGaps: TArray<TRuleGap>;
begin
  Result := [Gap('E2010', 'C:\Src\Main.pas', 12), Gap('E2010', 'C:\Src\Other.pas', 30),
    Gap('H2443', 'C:\Src\Main.pas', 3)];
end;

{ TRuleGapReportTests }

procedure TRuleGapReportTests.JsonRoundTripKeepsGaps;
var
  mJson: string;
  mGaps: TArray<TRuleGap>;
begin
  mJson := TRuleGapReport.Json(SampleGaps);
  Assert.AreEqual(1, TJsonRead.FormatOf(mJson));
  mGaps := TRuleGapReport.Parse(mJson);
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mGaps)));
  Assert.AreEqual('E2010', mGaps[1].Code);
  Assert.AreEqual(SampleGaps[1].Text, mGaps[1].Text);
  Assert.AreEqual('C:\Src\Other.pas', mGaps[1].FileName);
  Assert.AreEqual(30, mGaps[1].Line);
  Assert.AreEqual('TThread.Queue(nil, mProc);', mGaps[1].Snippet);
  Assert.AreEqual('12', mGaps[1].DelphiVersion);
  Assert.AreEqual(Double(cDate), Double(mGaps[1].Date), 1 / SecsPerDay);
end;

procedure TRuleGapReportTests.ParseRejectsOtherInput;
begin
  Assert.AreEqual(NativeInt(0), NativeInt(Length(TRuleGapReport.Parse(''))));
  Assert.AreEqual(NativeInt(0), NativeInt(Length(TRuleGapReport.Parse('[1, 2]'))));
  Assert.AreEqual(NativeInt(0), NativeInt(Length(TRuleGapReport.Parse('{"format": 2, "gaps": [{"code": "E2010"}]}'))));
end;

procedure TRuleGapReportTests.TextNamesCodesAndSites;
var
  mText: string;
begin
  mText := TRuleGapReport.Text(TRuleGaps.Groups(SampleGaps));
  Assert.IsTrue(mText.Contains('E2010'), 'Code');
  Assert.IsTrue(mText.Contains('H2443'), 'zweiter Code');
  Assert.IsTrue(mText.Contains('Main.pas:12'), 'Stelle');
  Assert.IsTrue(mText.Contains('Other.pas:30'), 'zweite Stelle');
  Assert.IsTrue(mText.IndexOf('E2010') < mText.IndexOf('H2443'), 'häufigster Code zuerst');
end;

procedure TRuleGapReportTests.TextWithoutGapsSaysSo;
begin
  Assert.IsNotEmpty(TRuleGapReport.Text(nil));
end;

procedure TRuleGapReportTests.IssueDraftIsMarkdown;
var
  mDraft: string;
begin
  mDraft := TRuleGapReport.IssueDraft(TRuleGaps.Groups(SampleGaps)[0]);
  Assert.IsTrue(mDraft.StartsWith('## E2010'), 'Überschrift');
  Assert.IsTrue(mDraft.Contains(SampleGaps[0].Text), 'Meldung');
  Assert.IsTrue(mDraft.Contains('Main.pas:12'), 'Stelle');
  Assert.IsTrue(mDraft.Contains('```pascal'), 'Ausschnitt als Block');
  Assert.IsTrue(mDraft.Contains('TThread.Queue(nil, mProc);'), 'Ausschnitt');
  Assert.IsTrue(mDraft.Contains('Delphi 12'), 'Delphi-Version');
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleGapReportTests);

end.
