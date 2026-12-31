/// <summary>Tests der Ablage „offene Issues je Unit“ (#2440) mit fester Uhr.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.UnitCounts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.UnitCounts;

type
  /// <summary>Ruhezeit, Fristen, Fehlerpause und Größe der Ablage.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasUnitCountsTests = class
  private
    /// <summary>Geprüfte Ablage.</summary>
    FCounts: TAtlasUnitCounts;
    /// <summary>Uhr der Tests in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>Lässt AMs Millisekunden vergehen.</summary>
    procedure Wait(AMs: Integer);
    /// <summary>Unit AUnit ist lange genug sichtbar: Ist sie abzufragen?</summary>
    function DueAfterRest(const ATarget, AUnit: string): Boolean;
    /// <summary>Gemerkte Zahl mit Kennungen, „3 ATL-1,ATL-2“; '' ohne.</summary>
    function Shown(const ATarget, AUnit: string): string;
  public
    /// <summary>Leere Ablage, feste Uhr.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Ablage frei und stellt die Uhr zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gefragt wird erst, wenn dieselbe Unit 500 ms sichtbar ist; Blättern beginnt neu.</summary>
    [Test]
    procedure AsksAfterRestOnSameUnit;
    /// <summary>Ist keine Unit sichtbar, beginnt die Ruhezeit danach neu.</summary>
    [Test]
    procedure RestStartsAgainAfterPause;
    /// <summary>Eine Zahl gilt 10 Minuten, auch null Treffer; Groß-/Kleinschreibung ist egal.</summary>
    [Test]
    procedure KeepsAnswersForTenMinutes;
    /// <summary>Null Treffer und unbekannte Zahlen zeigen nichts.</summary>
    [Test]
    procedure OnlyHitsAreShown;
    /// <summary>Unbekannte Zahl: schon nach einer Minute wieder fragen.</summary>
    [Test]
    procedure UnknownCountIsAskedAgainSoon;
    /// <summary>Abgelaufene Zahlen bleiben stehen, bis die neue da ist; ohne Verbindung verschwinden sie.</summary>
    [Test]
    procedure OldAnswerStaysUntilTheNextOne;
    /// <summary>Nach einem Fehler ruht das Ziel 10 Minuten; andere Ziele nicht.</summary>
    [Test]
    procedure FailurePausesOnlyItsTarget;
    /// <summary>Zwischen zwei Abfragen liegt ein Abstand.</summary>
    [Test]
    procedure LeavesTimeBetweenRequests;
    /// <summary>Je Ziel eigene Zahlen.</summary>
    [Test]
    procedure KeepsTargetsApart;
    /// <summary>Höchstens cMaxEntries Zahlen; die ältesten gehen zuerst.</summary>
    [Test]
    procedure DropsTheOldestEntries;
    /// <summary>„Jetzt abfragen“ hebt Fristen und Pausen auf, die Zahlen bleiben bis zur Antwort stehen.</summary>
    [Test]
    procedure ExpireAsksAgain;
    /// <summary>Clear vergisst alles.</summary>
    [Test]
    procedure ClearForgetsEverything;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract.Counts;

const
  /// <summary>Schlüssel eines Ziels.</summary>
  cTarget = 'github|https://github.com|beispiel/shop|';
  /// <summary>Schlüssel eines anderen Ziels.</summary>
  cOther = 'youtrack|https://beispiel.youtrack.cloud|atl|';

{ TAtlasUnitCountsTests }

procedure TAtlasUnitCountsTests.Setup;
begin
  FNow := 1000000;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  FCounts := TAtlasUnitCounts.Create;
end;

procedure TAtlasUnitCountsTests.TearDown;
begin
  FreeAndNil(FCounts);
  TAtlasTicks.SetClock(nil);
end;

procedure TAtlasUnitCountsTests.Wait(AMs: Integer);
begin
  FNow := FNow + UInt64(AMs);
end;

function TAtlasUnitCountsTests.DueAfterRest(const ATarget, AUnit: string): Boolean;
begin
  FCounts.Due(ATarget, AUnit);
  Wait(TAtlasUnitCounts.cQuietMs);
  Result := FCounts.Due(ATarget, AUnit);
end;

function TAtlasUnitCountsTests.Shown(const ATarget, AUnit: string): string;
var
  mCount: TAtlasMentionCount;
begin
  Result := '';
  if FCounts.Find(ATarget, AUnit, mCount) then
  begin
    Result := IntToStr(mCount.Count) + ' ' + string.Join(',', mCount.Keys);
  end;
end;

procedure TAtlasUnitCountsTests.AsksAfterRestOnSameUnit;
begin
  Assert.IsFalse(FCounts.Due(cTarget, 'Shop.Kasse'), 'eben erst sichtbar');
  Wait(400);
  Assert.IsFalse(FCounts.Due(cTarget, 'Shop.Kasse'));
  Assert.IsFalse(FCounts.Due(cTarget, 'Shop.Lager'), 'weitergeblättert');
  Wait(499);
  Assert.IsFalse(FCounts.Due(cTarget, 'Shop.Lager'));
  Wait(1);
  Assert.IsTrue(FCounts.Due(cTarget, 'Shop.Lager'));
end;

procedure TAtlasUnitCountsTests.RestStartsAgainAfterPause;
begin
  Assert.IsFalse(FCounts.Due(cTarget, 'Shop.Kasse'));
  Wait(5000);
  FCounts.Rest;
  Assert.IsFalse(FCounts.Due(cTarget, 'Shop.Kasse'), 'die Unit war dazwischen nicht zu sehen');
  Wait(500);
  Assert.IsTrue(FCounts.Due(cTarget, 'Shop.Kasse'));
end;

procedure TAtlasUnitCountsTests.KeepsAnswersForTenMinutes;
begin
  Assert.IsTrue(DueAfterRest(cTarget, 'Shop.Kasse'));
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(0, nil));
  Wait(9 * 60 * 1000);
  Assert.IsFalse(DueAfterRest(cTarget, 'SHOP.kasse'), 'null Treffer gelten auch');
  Wait(60 * 1000);
  Assert.IsTrue(DueAfterRest(cTarget, 'Shop.Kasse'));
end;

procedure TAtlasUnitCountsTests.OnlyHitsAreShown;
begin
  Assert.AreEqual('', Shown(cTarget, 'Shop.Kasse'));
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(2, ['#1', '#2']));
  Assert.AreEqual('2 #1,#2', Shown(cTarget, 'shop.kasse'));
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(cAtlasCountUnknown, nil));
  Assert.AreEqual('', Shown(cTarget, 'Shop.Kasse'), 'unbekannt');
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(0, nil));
  Assert.AreEqual('', Shown(cTarget, 'Shop.Kasse'), 'keine Treffer');
end;

procedure TAtlasUnitCountsTests.UnknownCountIsAskedAgainSoon;
begin
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(cAtlasCountUnknown, nil));
  Wait(59 * 1000 - TAtlasUnitCounts.cQuietMs);
  Assert.IsFalse(DueAfterRest(cTarget, 'Shop.Kasse'));
  Wait(1000);
  Assert.IsTrue(DueAfterRest(cTarget, 'Shop.Kasse'));
end;

procedure TAtlasUnitCountsTests.OldAnswerStaysUntilTheNextOne;
begin
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(1, ['#1']));
  Wait(11 * 60 * 1000);
  Assert.AreEqual('1 #1', Shown(cTarget, 'Shop.Kasse'), 'kein Flackern beim Nachfragen');
  FCounts.Failed(cTarget);
  Assert.AreEqual('', Shown(cTarget, 'Shop.Kasse'), 'ohne Verbindung kein alter Stand');
end;

procedure TAtlasUnitCountsTests.FailurePausesOnlyItsTarget;
begin
  FCounts.Take(cTarget, 'Shop.Lager', TAtlasMentionCount.Create(1, ['#1']));
  FCounts.Failed(cTarget);
  Assert.IsFalse(DueAfterRest(cTarget, 'Shop.Kasse'));
  Assert.IsTrue(DueAfterRest(cOther, 'Shop.Kasse'));
  Assert.AreEqual('1 #1', Shown(cTarget, 'Shop.Lager'), 'der Stand gilt noch');
  Wait(10 * 60 * 1000);
  Assert.IsTrue(DueAfterRest(cTarget, 'Shop.Kasse'));
end;

procedure TAtlasUnitCountsTests.LeavesTimeBetweenRequests;
begin
  Assert.IsTrue(DueAfterRest(cTarget, 'Shop.Kasse'));
  FCounts.Asked;
  Assert.IsFalse(DueAfterRest(cTarget, 'Shop.Lager'));
  Wait(TAtlasUnitCounts.cSpacingMs);
  Assert.IsTrue(FCounts.Due(cTarget, 'Shop.Lager'));
end;

procedure TAtlasUnitCountsTests.KeepsTargetsApart;
begin
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(1, ['#1']));
  FCounts.Take(cOther, 'Shop.Kasse', TAtlasMentionCount.Create(2, ['ATL-1', 'ATL-2']));
  Assert.AreEqual('1 #1', Shown(cTarget, 'Shop.Kasse'));
  Assert.AreEqual('2 ATL-1,ATL-2', Shown(cOther, 'Shop.Kasse'));
end;

procedure TAtlasUnitCountsTests.DropsTheOldestEntries;
var
  mIndex: Integer;
begin
  for mIndex := 1 to TAtlasUnitCounts.cMaxEntries do
  begin
    FCounts.Take(cTarget, 'Shop.U' + IntToStr(mIndex), TAtlasMentionCount.Create(mIndex, nil));
  end;
  // Neu beantwortet: U1 ist jetzt der jüngste Eintrag.
  FCounts.Take(cTarget, 'Shop.U1', TAtlasMentionCount.Create(1, nil));
  FCounts.Take(cTarget, 'Shop.Neu', TAtlasMentionCount.Create(7, nil));
  Assert.AreEqual(TAtlasUnitCounts.cMaxEntries, FCounts.Size);
  Assert.AreEqual('', Shown(cTarget, 'Shop.U2'), 'der älteste');
  Assert.AreEqual('1 ', Shown(cTarget, 'Shop.U1'));
  Assert.AreEqual('3 ', Shown(cTarget, 'Shop.U3'));
  Assert.AreEqual('7 ', Shown(cTarget, 'Shop.Neu'));
end;

procedure TAtlasUnitCountsTests.ExpireAsksAgain;
begin
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(1, ['#1']));
  FCounts.Failed(cOther);
  FCounts.Expire;
  Assert.AreEqual('1 #1', Shown(cTarget, 'Shop.Kasse'));
  Assert.IsTrue(DueAfterRest(cTarget, 'Shop.Kasse'));
  Assert.IsTrue(DueAfterRest(cOther, 'Shop.Kasse'));
end;

procedure TAtlasUnitCountsTests.ClearForgetsEverything;
begin
  FCounts.Take(cTarget, 'Shop.Kasse', TAtlasMentionCount.Create(1, ['#1']));
  FCounts.Failed(cOther);
  FCounts.Clear;
  Assert.AreEqual(0, FCounts.Size);
  Assert.AreEqual('', Shown(cTarget, 'Shop.Kasse'));
  Assert.IsTrue(DueAfterRest(cOther, 'Shop.Kasse'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitCountsTests);

end.
