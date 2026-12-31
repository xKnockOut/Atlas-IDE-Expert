/// <summary>Tests der Regeln für Versionen und ihres Vertrags: Feldwahl, Reihenfolge, Balken, Ziele und Blöcke.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Internals.VersionsPlan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
  /// <summary>Tests von TAtlasTrackerVersionPlan und der Records aus dem Vertrag.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionPlanTests = class
  private
    /// <summary>Versionsfeld mit AName und ALocal.</summary>
    class function Field(const AName, ALocal: string): TAtlasTrackerVersionField; static;
    /// <summary>Name des gewählten Felds; '-' ohne.</summary>
    class function Chosen(const AFields: TArray<TAtlasTrackerVersionField>; const ASetting: string): string; static;
    /// <summary>Unveröffentlichte Version AName mit der Id AId am Tag ADay (0 = ohne Datum) und Platz AOrdinal.
    /// </summary>
    class function Version(const AId, AName: string; ADay: TDateTime; AOrdinal: Integer): TAtlasTrackerVersion;
      static;
    /// <summary>Ids von AVersions mit Komma.</summary>
    class function Ids(const AVersions: TArray<TAtlasTrackerVersion>): string; static;
    /// <summary>Breiten des Balkens als „erledigt/offen/blockiert“.</summary>
    class function Bar(AOpen, ADone, ABlocked, AWidth: Integer): string; static;
    /// <summary>Größen der Blöcke zu ACount Kennungen mit Komma.</summary>
    class function Sizes(ACount, AMax: Integer): string; static;
  public
    /// <summary>Die Einstellung gewinnt, über Name oder übersetzten Namen, ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure SettingChoosesTheField;
    /// <summary>Gibt es das eingestellte Feld nicht, wird kein anderes genommen.</summary>
    [Test]
    procedure UnknownSettingChoosesNothing;
    /// <summary>Vorgabe ist das Feld „behoben in“, englisch wie deutsch.</summary>
    [Test]
    [TestCase('Englisch', 'Fix versions')]
    [TestCase('Deutsch', 'Beheben in')]
    [TestCase('Deutsch, Vergangenheit', 'Behoben in')]
    procedure DefaultIsTheFixField(const AName: string);
    /// <summary>Der übersetzte Name zählt für die Vorgabe mit.</summary>
    [Test]
    procedure DefaultReadsTheLocalName;
    /// <summary>„Betroffene Versionen“ ist nie Vorgabe neben einem anderen Feld, allein aber schon.</summary>
    [Test]
    procedure AffectedOnlyWhenAlone;
    /// <summary>Ohne Felder gibt es keines.</summary>
    [Test]
    procedure NoFields;
    /// <summary>Nach Datum, ohne Datum zuletzt; bei Gleichstand Platz im Tracker, Name, Id.</summary>
    [Test]
    procedure OrderedByDateThenTracker;
    /// <summary>Veröffentlichte und archivierte fehlen.</summary>
    [Test]
    procedure ReleasedAndArchivedAreGone;
    /// <summary>Die neunte Version steht in More.</summary>
    [Test]
    procedure RestIsCounted;
    /// <summary>Die Teile ergeben zusammen die Breite; blockiert ist von offen abgezogen.</summary>
    [Test]
    procedure SharesFillTheWidth;
    /// <summary>Ein kleiner Anteil bleibt sichtbar.</summary>
    [Test]
    procedure SmallShareStaysVisible;
    /// <summary>Ist die Fläche zu schmal, geht nichts darüber hinaus.</summary>
    [Test]
    procedure NarrowBarStaysInside;
    /// <summary>Ohne Zahlen und ohne Issues kein Balken; blockiert unbekannt: nur zwei Teile.</summary>
    [Test]
    procedure UnknownCountsHaveNoShares;
    /// <summary>Mehr blockierte als offene (zwei Zählungen nacheinander) machen keinen Teil negativ.</summary>
    [Test]
    procedure BlockedNeverExceedsOpen;
    /// <summary>Ziele: die nächste spätere zuerst, dann die übrigen; die Quelle fehlt.</summary>
    [Test]
    procedure TargetsStartAfterTheSource;
    /// <summary>Ein Meilenstein mit Anführungszeichen im Titel lässt sich im Befehl nicht nennen; bei YouTrack
    /// geht es.</summary>
    [Test]
    procedure QuotedMilestoneIsNoTarget;
    /// <summary>Ohne andere Version keine Ziele.</summary>
    [Test]
    procedure NoOtherVersionNoTarget;
    /// <summary>Blöcke in der Reihenfolge der Kennungen; 0 heißt Vorgabe.</summary>
    [Test]
    procedure ChunksKeepTheOrder;
    /// <summary>Anzeigename: übersetzt, sonst der Name; ein leerer Name passt auf kein Feld.</summary>
    [Test]
    procedure FieldCaptionAndMatch;
    /// <summary>Bekannt sind Zahlen nur mit offen und erledigt; unbekannt zählt nicht mit.</summary>
    [Test]
    procedure CountsKnownOnlyTogether;
    /// <summary>Platz einer Version im Stand über ihre Id.</summary>
    [Test]
    procedure SnapshotFindsVersions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.VersionsPlan;

const
  /// <summary>Ein Tag für Versionen mit Datum.</summary>
  cDay = 46000;

{ TAtlasTrackerVersionPlanTests }

class function TAtlasTrackerVersionPlanTests.Field(const AName, ALocal: string): TAtlasTrackerVersionField;
begin
  Result := Default(TAtlasTrackerVersionField);
  Result.Name := AName;
  Result.LocalName := ALocal;
end;

class function TAtlasTrackerVersionPlanTests.Chosen(const AFields: TArray<TAtlasTrackerVersionField>;
  const ASetting: string): string;
var
  mField: TAtlasTrackerVersionField;
begin
  Result := '-';
  if TAtlasTrackerVersionPlan.ChooseField(AFields, ASetting, mField) then
  begin
    Result := mField.Name;
  end;
end;

class function TAtlasTrackerVersionPlanTests.Version(const AId, AName: string; ADay: TDateTime;
  AOrdinal: Integer): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := AId;
  Result.Name := AName;
  Result.ReleaseDate := ADay;
  Result.Ordinal := AOrdinal;
end;

class function TAtlasTrackerVersionPlanTests.Ids(const AVersions: TArray<TAtlasTrackerVersion>): string;
var
  mVersion: TAtlasTrackerVersion;
begin
  Result := '';
  for mVersion in AVersions do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mVersion.Id;
  end;
end;

class function TAtlasTrackerVersionPlanTests.Bar(AOpen, ADone, ABlocked, AWidth: Integer): string;
var
  mCounts: TAtlasTrackerVersionCounts;
  mShares: TArray<Integer>;
begin
  mCounts := TAtlasTrackerVersionCounts.Unknown;
  mCounts.Open := AOpen;
  mCounts.Done := ADone;
  mCounts.Blocked := ABlocked;
  mShares := mCounts.Shares(AWidth);
  Result := Format('%d/%d/%d', [mShares[0], mShares[1], mShares[2]]);
end;

class function TAtlasTrackerVersionPlanTests.Sizes(ACount, AMax: Integer): string;
var
  mKeys: TArray<string>;
  mChunk: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mKeys, ACount);
  for mIndex := 0 to High(mKeys) do
  begin
    mKeys[mIndex] := 'ATL-' + IntToStr(mIndex + 1);
  end;
  Result := '';
  mIndex := 0;
  for mChunk in TAtlasTrackerVersionPlan.Chunks(mKeys, AMax) do
  begin
    Assert.AreEqual(mKeys[mIndex], mChunk[0]);
    Inc(mIndex, Length(mChunk));
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(Length(mChunk));
  end;
  Assert.AreEqual(ACount, mIndex);
end;

procedure TAtlasTrackerVersionPlanTests.SettingChoosesTheField;
var
  mFields: TArray<TAtlasTrackerVersionField>;
begin
  mFields := TArray<TAtlasTrackerVersionField>.Create(Field('Fix versions', 'Beheben in'),
    Field('Affected versions', 'Betroffene Versionen'));
  Assert.AreEqual('Affected versions', Chosen(mFields, 'affected VERSIONS'));
  Assert.AreEqual('Affected versions', Chosen(mFields, ' Betroffene Versionen '));
end;

procedure TAtlasTrackerVersionPlanTests.UnknownSettingChoosesNothing;
begin
  Assert.AreEqual('-', Chosen(TArray<TAtlasTrackerVersionField>.Create(Field('Fix versions', '')), 'Release'));
end;

procedure TAtlasTrackerVersionPlanTests.DefaultIsTheFixField(const AName: string);
begin
  Assert.AreEqual(AName, Chosen(TArray<TAtlasTrackerVersionField>.Create(Field('Planned', ''), Field(AName, '')),
    ''));
end;

procedure TAtlasTrackerVersionPlanTests.DefaultReadsTheLocalName;
begin
  Assert.AreEqual('Zielversion', Chosen(TArray<TAtlasTrackerVersionField>.Create(Field('Planned', 'Geplant'),
    Field('Zielversion', 'Behoben in')), ''));
end;

procedure TAtlasTrackerVersionPlanTests.AffectedOnlyWhenAlone;
begin
  Assert.AreEqual('Release', Chosen(TArray<TAtlasTrackerVersionField>.Create(Field('Affected versions', ''),
    Field('Release', '')), ''));
  Assert.AreEqual('Release', Chosen(TArray<TAtlasTrackerVersionField>.Create(
    Field('Found', 'Betroffene Versionen'), Field('Release', '')), ''));
  Assert.AreEqual('-', Chosen(TArray<TAtlasTrackerVersionField>.Create(Field('Affected versions', ''),
    Field('Betroffen', '')), ''));
  Assert.AreEqual('Affected versions', Chosen(TArray<TAtlasTrackerVersionField>.Create(
    Field('Affected versions', '')), ''));
end;

procedure TAtlasTrackerVersionPlanTests.NoFields;
begin
  Assert.AreEqual('-', Chosen(nil, ''));
  Assert.AreEqual('-', Chosen(nil, 'Fix versions'));
end;

procedure TAtlasTrackerVersionPlanTests.OrderedByDateThenTracker;
var
  mMore: Integer;
begin
  Assert.AreEqual('c,b,f,e,g,h,a,d', Ids(TAtlasTrackerVersionPlan.Pending(TArray<TAtlasTrackerVersion>.Create(
    Version('a', 'ohne', 0, 1), Version('b', 'x', cDay, 1), Version('c', 'früh', cDay - 1, 9),
    Version('d', 'ohne', 0, 2), Version('h', 'gleich', cDay, 3), Version('e', 'b', cDay, 2),
    Version('g', 'gleich', cDay, 3), Version('f', 'a', cDay, 2)), mMore)));
  Assert.AreEqual(0, mMore);
end;

procedure TAtlasTrackerVersionPlanTests.ReleasedAndArchivedAreGone;
var
  mReleased, mArchived: TAtlasTrackerVersion;
  mMore: Integer;
begin
  mReleased := Version('r', '1.0', cDay, 1);
  mReleased.Released := True;
  mArchived := Version('a', '0.9', cDay, 2);
  mArchived.Archived := True;
  Assert.AreEqual('n', Ids(TAtlasTrackerVersionPlan.Pending(TArray<TAtlasTrackerVersion>.Create(mReleased,
    Version('n', '1.1', cDay, 3), mArchived), mMore)));
  Assert.AreEqual(0, mMore);
end;

procedure TAtlasTrackerVersionPlanTests.RestIsCounted;
var
  mVersions: TArray<TAtlasTrackerVersion>;
  mIndex, mMore: Integer;
begin
  SetLength(mVersions, 9);
  for mIndex := 0 to High(mVersions) do
  begin
    mVersions[mIndex] := Version(IntToStr(mIndex + 1), 'v' + IntToStr(mIndex + 1), 0, mIndex);
  end;
  Assert.AreEqual('1,2,3,4,5,6,7,8', Ids(TAtlasTrackerVersionPlan.Pending(mVersions, mMore)));
  Assert.AreEqual(1, mMore);
end;

procedure TAtlasTrackerVersionPlanTests.SharesFillTheWidth;
begin
  Assert.AreEqual('50/25/25', Bar(2, 2, 1, 100));
  Assert.AreEqual('34/33/33', Bar(2, 1, 1, 100));
  Assert.AreEqual('100/0/0', Bar(0, 5, 0, 100));
end;

procedure TAtlasTrackerVersionPlanTests.SmallShareStaysVisible;
begin
  Assert.AreEqual('96/2/2', Bar(2, 5000, 1, 100));
  Assert.AreEqual('2/2/96', Bar(5001, 1, 5000, 100));
end;

procedure TAtlasTrackerVersionPlanTests.NarrowBarStaysInside;
begin
  Assert.AreEqual('0/0/0', Bar(2, 2, 1, 0));
  Assert.AreEqual('0/0/0', Bar(2, 2, 1, -5));
  Assert.AreEqual('1/0/0', Bar(2, 2, 1, 1));
  Assert.AreEqual('3/2/2', Bar(2, 2, 1, 7));
  Assert.AreEqual('3/2/0', Bar(2, 1000, 1, 5));
end;

procedure TAtlasTrackerVersionPlanTests.UnknownCountsHaveNoShares;
const
  cUnknown = TAtlasTrackerVersionCounts.cUnknown;
begin
  Assert.AreEqual('0/0/0', Bar(cUnknown, cUnknown, cUnknown, 100));
  Assert.AreEqual('0/0/0', Bar(3, cUnknown, 1, 100));
  Assert.AreEqual('0/0/0', Bar(0, 0, 0, 100));
  Assert.AreEqual('25/75/0', Bar(3, 1, cUnknown, 100));
end;

procedure TAtlasTrackerVersionPlanTests.BlockedNeverExceedsOpen;
begin
  Assert.AreEqual('50/0/50', Bar(2, 2, 3, 100));
end;

procedure TAtlasTrackerVersionPlanTests.TargetsStartAfterTheSource;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Default(TAtlasTrackerVersionSnapshot);
  mSnapshot.Versions := TArray<TAtlasTrackerVersion>.Create(Version('1', '2.1', cDay, 1),
    Version('2', '2.2', cDay + 1, 2), Version('3', '2.3', cDay + 2, 3), Version('4', '3.0', 0, 4));
  Assert.AreEqual('3,4,1', Ids(TAtlasTrackerVersionPlan.Targets(mSnapshot, '2')));
  Assert.AreEqual('1,2,3', Ids(TAtlasTrackerVersionPlan.Targets(mSnapshot, '4')));
  Assert.AreEqual('1,2,3,4', Ids(TAtlasTrackerVersionPlan.Targets(mSnapshot, 'fremd')));
end;

procedure TAtlasTrackerVersionPlanTests.QuotedMilestoneIsNoTarget;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Default(TAtlasTrackerVersionSnapshot);
  mSnapshot.Versions := TArray<TAtlasTrackerVersion>.Create(Version('1', '2.0 "alt"', cDay, 1),
    Version('2', '2.1', cDay + 1, 2), Version('3', '2.2 "final"', cDay + 2, 3), Version('4', '2.3', cDay + 3, 4));
  Assert.AreEqual('3,4,1', Ids(TAtlasTrackerVersionPlan.Targets(mSnapshot, '2')), 'YouTrack');
  mSnapshot.Kind := TAtlasTrackerVersionKind.Milestone;
  Assert.AreEqual('4', Ids(TAtlasTrackerVersionPlan.Targets(mSnapshot, '2')), 'GitHub');
end;

procedure TAtlasTrackerVersionPlanTests.NoOtherVersionNoTarget;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Default(TAtlasTrackerVersionSnapshot);
  mSnapshot.Versions := TArray<TAtlasTrackerVersion>.Create(Version('1', '2.1', cDay, 1));
  Assert.AreEqual('', Ids(TAtlasTrackerVersionPlan.Targets(mSnapshot, '1')));
end;

procedure TAtlasTrackerVersionPlanTests.ChunksKeepTheOrder;
begin
  Assert.AreEqual('', Sizes(0, 50));
  Assert.AreEqual('50', Sizes(50, 50));
  Assert.AreEqual('50,1', Sizes(51, 50));
  Assert.AreEqual('50,50,20', Sizes(120, 50));
  Assert.AreEqual('7,7,6', Sizes(20, 7));
end;

procedure TAtlasTrackerVersionPlanTests.FieldCaptionAndMatch;
begin
  Assert.AreEqual('Beheben in', Field('Fix versions', 'Beheben in').Caption);
  Assert.AreEqual('Fix versions', Field('Fix versions', '').Caption);
  Assert.IsTrue(Field('Fix versions', '').Matches('fix versions'));
  Assert.IsFalse(Field('Fix versions', '').Matches(''));
  Assert.IsFalse(Field('Fix versions', '').Matches('Release'));
end;

procedure TAtlasTrackerVersionPlanTests.CountsKnownOnlyTogether;
var
  mCounts: TAtlasTrackerVersionCounts;
begin
  mCounts := TAtlasTrackerVersionCounts.Unknown;
  Assert.IsFalse(mCounts.Known);
  Assert.AreEqual(0, mCounts.Total);
  mCounts.Open := 3;
  Assert.IsFalse(mCounts.Known);
  Assert.AreEqual(0, mCounts.Total);
  mCounts.Done := 4;
  Assert.IsTrue(mCounts.Known);
  Assert.AreEqual(7, mCounts.Total);
end;

procedure TAtlasTrackerVersionPlanTests.SnapshotFindsVersions;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
begin
  mSnapshot := Default(TAtlasTrackerVersionSnapshot);
  Assert.AreEqual(-1, mSnapshot.IndexOf('1'));
  mSnapshot.Versions := TArray<TAtlasTrackerVersion>.Create(Version('1', '2.1', cDay, 1), Version('2', '2.2', 0, 2));
  Assert.AreEqual(1, mSnapshot.IndexOf('2'));
  Assert.AreEqual(-1, mSnapshot.IndexOf('3'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionPlanTests);

end.
