/// <summary>Texte der Hänger-Sicherung (#4009): Benachrichtigung je Stufe und Protokollzeile.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict;

type
  [TestFixture]
  TAtlasHangGuardTextsTests = class
  private
    FLanguage: TAtlasLanguage;
    /// <summary>Urteil über die Designer-Leiste nach ACount Hängern mit 640 ms, 1,4 s und 2,1 s.</summary>
    function Verdict(AStage: TAtlasHangStage; ACount: Integer): TAtlasHangVerdict;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstBrakeNamesPaceAndLimit;
    [Test]
    procedure SecondBrakeWarnsOfTheNextHang;
    [Test]
    procedure SwitchOffListsTheHangs;
    [Test]
    procedure EnglishTextsFollowTheLanguage;
    [Test]
    procedure LogLineNamesEachStage;
    [Test]
    procedure ReasonForTheStabilityBook;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts;

const
  cThresholdMs = 1000;

{ TAtlasHangGuardTextsTests }

procedure TAtlasHangGuardTextsTests.Setup;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
end;

procedure TAtlasHangGuardTextsTests.TearDown;
begin
  TAtlasTextLanguage.Current := FLanguage;
end;

function TAtlasHangGuardTextsTests.Verdict(AStage: TAtlasHangStage; ACount: Integer): TAtlasHangVerdict;
begin
  Result := Default(TAtlasHangVerdict);
  Result.Feature := TAtlasFeature.DesignerBar;
  Result.Stage := AStage;
  Result.Durations := Copy(TArray<Int64>.Create(640, 1400, 2100), 0, ACount);
  Result.At := EncodeDate(2026, 12, 22) + EncodeTime(14, 31, 7, 0);
  Result.NormalMs := 200;
  Result.SlowMs := 200 shl ACount;
end;

procedure TAtlasHangGuardTextsTests.FirstBrakeNamesPaceAndLimit;
var
  mVerdict: TAtlasHangVerdict;
begin
  mVerdict := Verdict(TAtlasHangStage.Braked, 1);
  Assert.AreEqual('Designer-Leiste gebremst', TAtlasHangGuardTexts.Title(mVerdict));
  Assert.AreEqual('Hänger (640 ms) in „Designer-Leiste“: Takt von 200 ms auf 400 ms verlängert. Die Anzeige wird ' +
    'seltener aktualisiert und kann veraltet sein. Beim dritten Hänger innerhalb von 10 Minuten wird die Funktion ' +
    'für diese Sitzung abgeschaltet. Es zählen Hänger ab 1000 ms.',
    TAtlasHangGuardTexts.Text(mVerdict, cThresholdMs));
end;

procedure TAtlasHangGuardTextsTests.SecondBrakeWarnsOfTheNextHang;
begin
  Assert.AreEqual('Zweiter Hänger (1,4 s) in „Designer-Leiste“: Takt von 200 ms auf 800 ms verlängert. Die Anzeige ' +
    'wird seltener aktualisiert und kann veraltet sein. Beim nächsten Hänger wird die Funktion für diese Sitzung ' +
    'abgeschaltet. Es zählen Hänger ab 1000 ms.',
    TAtlasHangGuardTexts.Text(Verdict(TAtlasHangStage.Braked, 2), cThresholdMs));
end;

procedure TAtlasHangGuardTextsTests.SwitchOffListsTheHangs;
var
  mVerdict: TAtlasHangVerdict;
begin
  mVerdict := Verdict(TAtlasHangStage.SwitchedOff, 3);
  Assert.AreEqual('Designer-Leiste nach 3 Hängern abgeschaltet', TAtlasHangGuardTexts.Title(mVerdict));
  Assert.AreEqual('Die IDE stand 640 ms, 1,4 s, 2,1 s in „Designer-Leiste“ (zuletzt 14:31). Die übrigen ' +
    'Atlas-Funktionen laufen weiter. Es zählen Hänger ab 1000 ms.',
    TAtlasHangGuardTexts.Text(mVerdict, cThresholdMs));
end;

procedure TAtlasHangGuardTextsTests.EnglishTextsFollowTheLanguage;
var
  mVerdict: TAtlasHangVerdict;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  mVerdict := Verdict(TAtlasHangStage.SwitchedOff, 3);
  Assert.AreEqual('Designer bar switched off after 3 hangs', TAtlasHangGuardTexts.Title(mVerdict));
  Assert.Contains(TAtlasHangGuardTexts.Text(mVerdict, cThresholdMs), '640 ms, 1.4 s, 2.1 s');
  Assert.AreEqual('Copy stack', TAtlasHangGuardTexts.Caption(TAtlasHangGuardTextId.CopyStack));
end;

procedure TAtlasHangGuardTextsTests.LogLineNamesEachStage;
begin
  Assert.AreEqual('Hänger-Sicherung: Designer-Leiste 1/3 (640 ms in 10 min) → gebremst, Takt 200 → 400 ms',
    TAtlasHangGuardTexts.LogLine(Verdict(TAtlasHangStage.Braked, 1)));
  Assert.AreEqual('Hänger-Sicherung: Designer-Leiste 2/3 (640 ms, 1,4 s in 10 min) → gezählt',
    TAtlasHangGuardTexts.LogLine(Verdict(TAtlasHangStage.Counted, 2)));
  Assert.AreEqual('Hänger-Sicherung: Designer-Leiste 3/3 (640 ms, 1,4 s, 2,1 s in 10 min) → abgeschaltet',
    TAtlasHangGuardTexts.LogLine(Verdict(TAtlasHangStage.SwitchedOff, 3)));
end;

procedure TAtlasHangGuardTextsTests.ReasonForTheStabilityBook;
begin
  Assert.AreEqual('gebremst nach Hänger (1,4 s), Takt 200 → 800 ms',
    TAtlasHangGuardTexts.Reason(Verdict(TAtlasHangStage.Braked, 2)));
  Assert.AreEqual('abgeschaltet nach 3 Hängern (640 ms, 1,4 s, 2,1 s)',
    TAtlasHangGuardTexts.Reason(Verdict(TAtlasHangStage.SwitchedOff, 3)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangGuardTextsTests);

end.
