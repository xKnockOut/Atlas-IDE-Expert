unit Atlas.IDE.Tracker.Issues.Internals.FieldChoices.Tests;

// Gemerkte Wertelisten der Feldleiste (#2434): je Tracker, Projekt und Feld, zehn Minuten lang. Die Uhr stellt der
// Test.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.FieldChoices;

type
  /// <summary>Wertelisten merken, ablaufen lassen und auseinanderhalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldChoicesTests = class
  private
    /// <summary>Prüfling.</summary>
    FChoices: TAtlasIssueFieldChoices;
    /// <summary>Uhr des Tests.</summary>
    FNow: TDateTime;
    /// <summary>Zahl der gemerkten Werte des Felds AFieldId im Projekt AProjectId; -1 ohne Eintrag.</summary>
    function CountOf(const AProjectId, AFieldId: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gemerkte Werte kommen in derselben Reihenfolge zurück, auch eine leere Liste.</summary>
    [Test]
    procedure KeepsValuesPerField;
    /// <summary>Anderes Projekt, anderes Feld, anderer Server: kein Treffer.</summary>
    [Test]
    procedure SeparatesProjectFieldAndServer;
    /// <summary>Nach Ablauf der Zeit gilt der Eintrag als fehlend, ein neuer Stand gilt wieder.</summary>
    [Test]
    procedure ExpiresAfterMaxAge;
    /// <summary>Wer die Liste ändert, ändert nicht die gemerkte.</summary>
    [Test]
    procedure CallerCannotChangeKeptValues;
    /// <summary>Clear vergisst alles.</summary>
    [Test]
    procedure ClearForgetsEverything;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields;

const
  cStart = 46378.5;
  cOneMinute = 1 / (24 * 60);

/// <summary>YouTrack auf dem Rechner AHost.</summary>
function Target(const AHost: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://' + AHost, 'ATL', '');
end;

/// <summary>Zwei Werte einer Liste.</summary>
function Values: TArray<TAtlasIssueFieldValue>;
begin
  Result := [TAtlasIssueFieldValue.Create('1', 'Hoch'), TAtlasIssueFieldValue.Create('2', 'Niedrig')];
end;

{ TAtlasIssueFieldChoicesTests }

procedure TAtlasIssueFieldChoicesTests.Setup;
begin
  FNow := cStart;
  FChoices := TAtlasIssueFieldChoices.Create(
    function: TDateTime
    begin
      Result := FNow;
    end);
end;

procedure TAtlasIssueFieldChoicesTests.TearDown;
begin
  FreeAndNil(FChoices);
end;

function TAtlasIssueFieldChoicesTests.CountOf(const AProjectId, AFieldId: string): Integer;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Result := -1;
  if FChoices.TryGet(Target('a.example'), AProjectId, AFieldId, mValues) then
  begin
    Result := Integer(Length(mValues));
  end;
end;

procedure TAtlasIssueFieldChoicesTests.KeepsValuesPerField;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  Assert.IsFalse(FChoices.TryGet(Target('a.example'), '0-1', '92-1', mValues));
  FChoices.Put(Target('a.example'), '0-1', '92-1', Values);
  FChoices.Put(Target('a.example'), '0-1', '92-2', nil);
  Assert.IsTrue(FChoices.TryGet(Target('A.example'), '0-1', '92-1', mValues), 'Rechnername ohne Groß-/Kleinschreibung');
  Assert.AreEqual(2, Integer(Length(mValues)));
  Assert.AreEqual('Hoch', mValues[0].Name);
  Assert.AreEqual('Niedrig', mValues[1].Name);
  Assert.AreEqual(0, CountOf('0-1', '92-2'), 'Feld ohne Werte ist auch eine Antwort');
end;

procedure TAtlasIssueFieldChoicesTests.SeparatesProjectFieldAndServer;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  FChoices.Put(Target('a.example'), '0-1', '92-1', Values);
  Assert.AreEqual(-1, CountOf('0-2', '92-1'));
  Assert.AreEqual(-1, CountOf('0-1', '92-3'));
  Assert.IsFalse(FChoices.TryGet(Target('b.example'), '0-1', '92-1', mValues));
end;

procedure TAtlasIssueFieldChoicesTests.ExpiresAfterMaxAge;
begin
  FChoices.Put(Target('a.example'), '0-1', '92-1', Values);
  FNow := cStart + (TAtlasIssueFieldChoices.cMaxAgeMinutes - 1) * cOneMinute;
  Assert.AreEqual(2, CountOf('0-1', '92-1'), 'kurz vor Ablauf');
  FNow := cStart + (TAtlasIssueFieldChoices.cMaxAgeMinutes + 1) * cOneMinute;
  Assert.AreEqual(-1, CountOf('0-1', '92-1'), 'abgelaufen');
  FChoices.Put(Target('a.example'), '0-1', '92-1', nil);
  Assert.AreEqual(0, CountOf('0-1', '92-1'), 'neuer Stand');
end;

procedure TAtlasIssueFieldChoicesTests.CallerCannotChangeKeptValues;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mValues := Values;
  FChoices.Put(Target('a.example'), '0-1', '92-1', mValues);
  mValues[0].Name := 'geändert';
  Assert.IsTrue(FChoices.TryGet(Target('a.example'), '0-1', '92-1', mValues));
  Assert.AreEqual('Hoch', mValues[0].Name);
  mValues[0].Name := 'geändert';
  Assert.IsTrue(FChoices.TryGet(Target('a.example'), '0-1', '92-1', mValues));
  Assert.AreEqual('Hoch', mValues[0].Name);
end;

procedure TAtlasIssueFieldChoicesTests.ClearForgetsEverything;
begin
  FChoices.Put(Target('a.example'), '0-1', '92-1', Values);
  FChoices.Clear;
  Assert.AreEqual(-1, CountOf('0-1', '92-1'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldChoicesTests);

end.
