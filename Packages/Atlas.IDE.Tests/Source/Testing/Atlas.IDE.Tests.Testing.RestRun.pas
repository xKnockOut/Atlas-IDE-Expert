unit Atlas.IDE.Tests.Testing.RestRun;

// Lauf ohne den hängenden Test (#2397), ohne VCL und Open Tools API, auch unter FPC prüfbar.
// DUnitX kennt kein „alle außer“: --run (TNameFilter) trifft einen Test, wenn ein Name ein Anfang des vollen Namens
// seiner Fixture oder genau sein voller Name ist. Names bildet darum Namen, die jeden Test treffen außer dem
// hängenden bzw. der Fixture, deren Setup hängt:
// - Kurze Liste: ganze Fixtures (Atlas.Text.DUnitX.CommandLine.RunNames), die Fixture des Hängers mit den Namen ihrer
//   übrigen Tests. Die Liste ist im Protokoll lesbar.
// - Passt sie nicht in die Befehlszeile (Arguments ließe sonst --run weg, und die Hänger liefen mit), nennt die Liste
//   Anfänge statt jeder Fixture: Der Baum der Fixture-Namen wird so weit aufgeteilt, bis ein Zweig keine Fixture mit
//   Hänger mehr enthält; sein Anfang („Atlas.Modul1“) trifft dann alle darunter. Fixtures, die ein Anfang nicht allein
//   erfasst (ihr Name ist selbst der Anfang), stehen einzeln da.
// Hängt nichts in einer Unit der Liste, laufen alle Tests.

interface

uses
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Hang;

type
  TAtlasTestRest = class
  public
    /// <summary>Namen für --run, die alle Tests treffen außer den hängenden Tests AHung bzw. den Tests der Fixtures,
    /// in deren Setup oder TearDown etwas hängt. Ein Hänger, der in keiner Unit steht, bleibt unbeachtet.</summary>
    class function Names(const AUnits: TArray<TDUnitXUnit>; const AHung: TArray<TAtlasTestRunning>): TArray<string>;
      static;
    /// <summary>Schließt Names alle Hänger AHung aus? False ohne Hänger und wenn einer in keiner Fixture von AUnits
    /// steht (der Lauf träfe ihn dann mit).</summary>
    class function Excludes(const AUnits: TArray<TDUnitXUnit>; const AHung: TArray<TAtlasTestRunning>): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX.CommandLine;

type
  /// <summary>Eine Fixture des Testprojekts mit ihrem vollen Namen (Unit.Fixture).</summary>
  TFixtureRef = record
    UnitIndex: Integer;
    FixtureIndex: Integer;
    FullName: string;
  end;

/// <summary>Ist APrefix ein Anfang von AText (ohne Groß-/Kleinschreibung)?</summary>
function IsPrefix(const APrefix, AText: string): Boolean;
begin
  Result := (Length(APrefix) <= Length(AText)) and SameText(Copy(AText, 1, Length(APrefix)), APrefix);
end;

function RefsOf(const AUnits: TArray<TDUnitXUnit>): TArray<TFixtureRef>;
var
  mUnit, mFixture: Integer;
  mRef: TFixtureRef;
begin
  Result := nil;
  for mUnit := 0 to High(AUnits) do
  begin
    for mFixture := 0 to High(AUnits[mUnit].Fixtures) do
    begin
      mRef.UnitIndex := mUnit;
      mRef.FixtureIndex := mFixture;
      mRef.FullName := TDUnitXCommandLine.TestName(AUnits[mUnit].UnitName, AUnits[mUnit].Fixtures[mFixture].Name, '');
      Result := Result + [mRef];
    end;
  end;
end;

/// <summary>Index der Fixture in ARefs, in der AHung hängt; -1, wenn es keine ist. Ein Test gehört zur Fixture, deren
/// Name mit Punkt davor sein Anfang ist (die längste).</summary>
function HungFixture(const ARefs: TArray<TFixtureRef>; const AHung: TAtlasTestRunning): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARefs) do
  begin
    if AHung.Kind = TAtlasTestRunningKind.Test then
    begin
      if IsPrefix(ARefs[mIndex].FullName + '.', AHung.Name) and
        ((Result < 0) or (Length(ARefs[mIndex].FullName) > Length(ARefs[Result].FullName))) then
      begin
        Result := mIndex;
      end;
    end
    else if SameText(ARefs[mIndex].FullName, AHung.Name) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Was auszuschließen ist: je Fixture von ARefs, ob einer der Hänger in ihr steht (Hung), ob die ganze
/// Fixture ausfällt (Whole) und welche Tests (Tests, volle Namen).</summary>
type
  TExclusion = record
    Hung: TArray<Boolean>;
    Whole: TArray<Boolean>;
    Tests: TArray<string>;
    /// <summary>Volle Namen der Fixtures mit einem Hänger.</summary>
    Fixtures: TArray<string>;
  end;

function ExclusionOf(const ARefs: TArray<TFixtureRef>; const AHung: TArray<TAtlasTestRunning>): TExclusion;
var
  mRunning: TAtlasTestRunning;
  mFixture: Integer;
begin
  Result := Default(TExclusion);
  SetLength(Result.Hung, Length(ARefs));
  SetLength(Result.Whole, Length(ARefs));
  for mRunning in AHung do
  begin
    mFixture := HungFixture(ARefs, mRunning);
    if mFixture < 0 then
    begin
      Continue;
    end;
    if not Result.Hung[mFixture] then
    begin
      Result.Fixtures := Result.Fixtures + [ARefs[mFixture].FullName];
    end;
    Result.Hung[mFixture] := True;
    if mRunning.Kind = TAtlasTestRunningKind.Test then
    begin
      Result.Tests := Result.Tests + [mRunning.Name];
    end
    else
    begin
      Result.Whole[mFixture] := True;
    end;
  end;
end;

/// <summary>ANames ohne die Namen in AExcluded (ohne Groß-/Kleinschreibung).</summary>
function Without(const ANames, AExcluded: TArray<string>): TArray<string>;
var
  mName, mOut: string;
  mSkip: Boolean;
begin
  Result := nil;
  for mName in ANames do
  begin
    mSkip := False;
    for mOut in AExcluded do
    begin
      mSkip := mSkip or SameText(mName, mOut);
    end;
    if not mSkip then
    begin
      Result := Result + [mName];
    end;
  end;
end;

/// <summary>Namen aller Tests der Fixture ARef, einzeln (bei [TestCase] je Fall).</summary>
function TestNames(const AUnits: TArray<TDUnitXUnit>; const ARef: TFixtureRef): TArray<string>;
var
  mTest: Integer;
begin
  Result := nil;
  for mTest := 0 to High(AUnits[ARef.UnitIndex].Fixtures[ARef.FixtureIndex].Tests) do
  begin
    Result := Result + TDUnitXCommandLine.RunNames(AUnits[ARef.UnitIndex], ARef.FixtureIndex, mTest, -1);
  end;
end;

/// <summary>Namen, die die Fixture ARef treffen, ohne eine der Fixtures AHungNames zu treffen: die ganze Fixture,
/// außer ihr Name wäre ein Anfang eines hängenden Namens (dann träfe er ihn mit).</summary>
function FixtureNames(const AUnits: TArray<TDUnitXUnit>; const ARef: TFixtureRef;
  const AHungNames: TArray<string>): TArray<string>;
var
  mName, mHung: string;
begin
  Result := TDUnitXCommandLine.RunNames(AUnits[ARef.UnitIndex], ARef.FixtureIndex, -1, -1);
  for mName in Result do
  begin
    for mHung in AHungNames do
    begin
      if IsPrefix(mName, mHung) then
      begin
        Exit(TestNames(AUnits, ARef));
      end;
    end;
  end;
end;

/// <summary>Namen für die Fixture ARef, in der etwas hängt: nichts, wenn die ganze Fixture ausfällt, sonst ihre
/// übrigen Tests.</summary>
function HungFixtureNames(const AUnits: TArray<TDUnitXUnit>; const ARefs: TArray<TFixtureRef>;
  const AExcluded: TExclusion; AIndex: Integer): TArray<string>;
begin
  Result := nil;
  if not AExcluded.Whole[AIndex] then
  begin
    Result := Without(TestNames(AUnits, ARefs[AIndex]), AExcluded.Tests);
  end;
end;

/// <summary>Namen für die Fixture AIndex: nichts bzw. ihre übrigen Tests, wenn in ihr etwas hängt, sonst die ganze
/// Fixture.</summary>
function MemberNames(const AUnits: TArray<TDUnitXUnit>; const ARefs: TArray<TFixtureRef>;
  const AExcluded: TExclusion; AIndex: Integer): TArray<string>;
begin
  if AExcluded.Hung[AIndex] then
  begin
    Result := HungFixtureNames(AUnits, ARefs, AExcluded, AIndex);
  end
  else
  begin
    Result := FixtureNames(AUnits, ARefs[AIndex], AExcluded.Fixtures);
  end;
end;

/// <summary>Kurze Liste: ganze Fixtures, Fixtures mit Hänger mit ihren übrigen Tests.</summary>
function ExactNames(const AUnits: TArray<TDUnitXUnit>; const ARefs: TArray<TFixtureRef>;
  const AExcluded: TExclusion): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ARefs) do
  begin
    Result := Result + MemberNames(AUnits, ARefs, AExcluded, mIndex);
  end;
end;

type
  /// <summary>Fixtures nach dem nächsten Zeichen ihres Namens: Firsts[i] gehört zur Gruppe Members[i].</summary>
  TMemberGroups = record
    Firsts: TArray<string>;
    Members: TArray<TArray<Integer>>;
  end;

/// <summary>Hängt in einer der Fixtures AMembers (Indizes in der Fixtureliste) etwas?</summary>
function AnyHung(const AExcluded: TExclusion; const AMembers: TArray<Integer>): Boolean;
var
  mMember: Integer;
begin
  Result := False;
  for mMember in AMembers do
  begin
    Result := Result or AExcluded.Hung[mMember];
  end;
end;

/// <summary>Fixture AMember in die Gruppe zum Zeichen AFirst (ohne Beachtung der Schreibweise) einordnen, die Gruppe
/// bei Bedarf anlegen.</summary>
procedure AddToGroup(var AGroups: TMemberGroups; const AFirst: string; AMember: Integer);
var
  mIndex, mGroup: Integer;
begin
  mGroup := -1;
  for mIndex := 0 to High(AGroups.Firsts) do
  begin
    if SameText(AGroups.Firsts[mIndex], AFirst) then
    begin
      mGroup := mIndex;
    end;
  end;
  if mGroup < 0 then
  begin
    AGroups.Firsts := AGroups.Firsts + [AFirst];
    AGroups.Members := AGroups.Members + [nil];
    mGroup := High(AGroups.Firsts);
  end;
  AGroups.Members[mGroup] := AGroups.Members[mGroup] + [AMember];
end;

/// <summary>Fixtures AMembers (Indizes in ARefs; alle beginnen mit APrefix) in Anfängen und Einzelnamen anhängen: Hat
/// keine einen Hänger, genügt APrefix; sonst nach dem nächsten Zeichen aufteilen. Eine Fixture, deren Name genau
/// APrefix ist, kann der Anfang nicht allein treffen: Sie steht einzeln da.</summary>
procedure CoverMembers(const AUnits: TArray<TDUnitXUnit>; const ARefs: TArray<TFixtureRef>;
  const AExcluded: TExclusion; const AMembers: TArray<Integer>; const APrefix: string; var ANames: TArray<string>);
var
  mMember, mGroup: Integer;
  mGroups: TMemberGroups;
begin
  if not AnyHung(AExcluded, AMembers) then
  begin
    ANames := ANames + [APrefix];
    Exit;
  end;
  mGroups := Default(TMemberGroups);
  for mMember in AMembers do
  begin
    if Length(ARefs[mMember].FullName) = Length(APrefix) then
    begin
      ANames := ANames + MemberNames(AUnits, ARefs, AExcluded, mMember);
    end
    else
    begin
      AddToGroup(mGroups, Copy(ARefs[mMember].FullName, Length(APrefix) + 1, 1), mMember);
    end;
  end;
  for mGroup := 0 to High(mGroups.Members) do
  begin
    CoverMembers(AUnits, ARefs, AExcluded, mGroups.Members[mGroup], APrefix + mGroups.Firsts[mGroup], ANames);
  end;
end;

/// <summary>Kompakte Liste (Baum der Fixture-Namen): Anfänge, die keine Fixture mit Hänger treffen, und was sie nicht
/// erfassen, einzeln.</summary>
function CompactNames(const AUnits: TArray<TDUnitXUnit>; const ARefs: TArray<TFixtureRef>;
  const AExcluded: TExclusion): TArray<string>;
var
  mAll: TArray<Integer>;
  mIndex: Integer;
begin
  Result := nil;
  mAll := nil;
  for mIndex := 0 to High(ARefs) do
  begin
    mAll := mAll + [mIndex];
  end;
  CoverMembers(AUnits, ARefs, AExcluded, mAll, '', Result);
end;

{ TAtlasTestRest }

class function TAtlasTestRest.Excludes(const AUnits: TArray<TDUnitXUnit>;
  const AHung: TArray<TAtlasTestRunning>): Boolean;
var
  mRefs: TArray<TFixtureRef>;
  mRunning: TAtlasTestRunning;
begin
  Result := Length(AHung) > 0;
  mRefs := RefsOf(AUnits);
  for mRunning in AHung do
  begin
    Result := Result and (HungFixture(mRefs, mRunning) >= 0);
  end;
end;

class function TAtlasTestRest.Names(const AUnits: TArray<TDUnitXUnit>; const AHung: TArray<TAtlasTestRunning>):
  TArray<string>;
var
  mRefs: TArray<TFixtureRef>;
  mExcluded: TExclusion;
  mAny: Boolean;
  mFlag: Boolean;
begin
  mRefs := RefsOf(AUnits);
  mExcluded := ExclusionOf(mRefs, AHung);
  Result := ExactNames(AUnits, mRefs, mExcluded);
  mAny := False;
  for mFlag in mExcluded.Hung do
  begin
    mAny := mAny or mFlag;
  end;
  if mAny and (Length(string.Join(',', Result)) > TDUnitXCommandLine.cMaxRunLength) then
  begin
    Result := CompactNames(AUnits, mRefs, mExcluded);
  end;
end;

end.
