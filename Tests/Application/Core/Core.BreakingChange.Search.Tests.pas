/// <summary>Tests von Core.BreakingChange.Search: kleinste rote Menge, Grenzen und Abbruch (#4003).</summary>
unit Core.BreakingChange.Search.Tests;

// Tests der Suche von find_breaking_change (#4003, ddmin über die Gruppen lokaler Änderungen) mit gefälschtem
// Testlauf: ein Verursacher unter zehn Gruppen (Machbarkeitsprobe mit Zahl der Läufe), zwei Gruppen, die nur zusammen
// rot machen, nicht übersetzbare Teilmengen (unbestimmt), jetziger Stand nicht rot oder nicht stabil rot, Ausgangsstand
// nicht grün, keine Änderungen, Höchstzahl der Läufe, Abbruch und keine Teilmenge doppelt.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Core.BreakingChange.Search;

type
  /// <summary>Tests der Suche nach der kleinsten roten Menge.</summary>
  [TestFixture]
  TBreakingChangeSearchTests = class
  private
    /// <summary>Gebaute Mengen der Reihe nach.</summary>
    FProbed: TArray<TArray<Integer>>;
    /// <summary>Testlauf, der sich die behaltenen Gruppen merkt und AOutcome fragt.</summary>
    function Recording(const AOutcome: TFunc<TArray<Integer>, TBreakingChangeOutcome>): TBreakingChangeProbe;
    /// <summary>Testlauf: rot, sobald alle Gruppen in ACulprits behalten sind, sonst grün.</summary>
    function RedWith(const ACulprits: TArray<Integer>): TBreakingChangeProbe;
  public
    /// <summary>Leert FProbed.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die gemerkten Mengen frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Machbarkeitsprobe: zehn Gruppen, eine macht den Test rot; gefunden in acht Läufen.</summary>
    [Test]
    procedure FindsSingleCulpritAmongTen;
    /// <summary>Zwei Gruppen machen den Test nur zusammen rot: beide sind die Ursache.</summary>
    [Test]
    procedure FindsPairThatFailsOnlyTogether;
    /// <summary>Teilmengen, die nicht übersetzen, zählen weder als rot noch als grün.</summary>
    [Test]
    procedure UnresolvedSubsetsDoNotBlame;
    /// <summary>Ist der Test mit allen Änderungen nicht rot, endet die Suche nach einem Lauf.</summary>
    [Test]
    procedure StopsWhenNotRedNow;
    /// <summary>Ist der Test beim zweiten Lauf auf dem jetzigen Stand grün, gilt er als flackernd.</summary>
    [Test]
    procedure StopsWhenFlaky;
    /// <summary>Ist der Test auch ohne alle Änderungen rot, liegt die Ursache nicht unter ihnen.</summary>
    [Test]
    procedure StopsWhenBaseIsNotGreen;
    /// <summary>Ohne Gruppen gibt es nichts zu suchen und keinen Lauf.</summary>
    [Test]
    procedure NoChangesNeedNoRun;
    /// <summary>Die Höchstzahl begrenzt die Läufe.</summary>
    [Test]
    procedure StopsAtRunLimit;
    /// <summary>Abbruch vor dem nächsten Lauf.</summary>
    [Test]
    procedure StopsWhenCancelled;
    /// <summary>Ein Lauf, in dem abgebrochen wurde, sagt nichts: Weder im ersten noch im zweiten noch im letzten
    /// endet die Suche mit einer Antwort.</summary>
    [Test]
    [TestCase('Erster', '1')]
    [TestCase('Zweiter', '2')]
    [TestCase('Ohne Aenderungen', '3')]
    [TestCase('Letzter', '8')]
    procedure CancelDuringRunGivesNoAnswer(ARun: Integer);
    /// <summary>Nach den zwei Läufen auf dem jetzigen Stand läuft keine Teilmenge zweimal.</summary>
    [Test]
    procedure ProbesNoSubsetTwice;
  end;

implementation

uses
  Atlas.Tests.RecordText;

/// <summary>Kommt AValue in AValues vor?</summary>
function Contains(const AValues: TArray<Integer>; AValue: Integer): Boolean;
var
  mValue: Integer;
begin
  Result := False;
  for mValue in AValues do
  begin
    if mValue = AValue then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Kommen alle Werte von AParts in AValues vor?</summary>
function ContainsAll(const AValues, AParts: TArray<Integer>): Boolean;
var
  mPart: Integer;
begin
  Result := True;
  for mPart in AParts do
  begin
    Result := Result and Contains(AValues, mPart);
  end;
end;

procedure TBreakingChangeSearchTests.Setup;
begin
  FProbed := nil;
end;

procedure TBreakingChangeSearchTests.TearDown;
begin
  FProbed := nil;
end;

function TBreakingChangeSearchTests.Recording(
  const AOutcome: TFunc<TArray<Integer>, TBreakingChangeOutcome>): TBreakingChangeProbe;
begin
  Result :=
    function(const AKept: TArray<Integer>): TBreakingChangeOutcome
    begin
      FProbed := FProbed + [AKept];
      Result := AOutcome(AKept);
    end;
end;

function TBreakingChangeSearchTests.RedWith(const ACulprits: TArray<Integer>): TBreakingChangeProbe;
begin
  Result := Recording(
    function(AKept: TArray<Integer>): TBreakingChangeOutcome
    begin
      if ContainsAll(AKept, ACulprits) then
      begin
        Result := TBreakingChangeOutcome.Red;
      end
      else
      begin
        Result := TBreakingChangeOutcome.Green;
      end;
    end);
end;

procedure TBreakingChangeSearchTests.FindsSingleCulpritAmongTen;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(10, 0, RedWith([7]), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.Found, mResult.Ending);
  Assert.AreEqual('7', TRecordText.Ints(mResult.Culprits));
  Assert.AreEqual(Length(FProbed), Length(mResult.Runs));
  // Zwei Läufe auf dem jetzigen Stand, einer ohne Änderungen, dann fünf Läufe der Halbierung (0-4 grün, 5-9 rot,
  // 5-7 rot, 5-6 grün, 7 rot).
  Assert.AreEqual(8, Integer(Length(mResult.Runs)));
end;

procedure TBreakingChangeSearchTests.FindsPairThatFailsOnlyTogether;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(10, 0, RedWith([2, 8]), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.Found, mResult.Ending);
  Assert.AreEqual('2,8', TRecordText.Ints(mResult.Culprits));
end;

procedure TBreakingChangeSearchTests.UnresolvedSubsetsDoNotBlame;
var
  mResult: TBreakingChangeResult;
begin
  // Gruppe 3 übersetzt nur mit Gruppe 4; rot macht Gruppe 5.
  mResult := TBreakingChangeSearch.Run(8, 0, Recording(
    function(AKept: TArray<Integer>): TBreakingChangeOutcome
    begin
      if Contains(AKept, 3) and not Contains(AKept, 4) then
      begin
        Result := TBreakingChangeOutcome.Unresolved;
      end
      else if Contains(AKept, 5) then
      begin
        Result := TBreakingChangeOutcome.Red;
      end
      else
      begin
        Result := TBreakingChangeOutcome.Green;
      end;
    end), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.Found, mResult.Ending);
  Assert.AreEqual('5', TRecordText.Ints(mResult.Culprits));
end;

procedure TBreakingChangeSearchTests.StopsWhenNotRedNow;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(4, 0, RedWith([9]), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.NotRed, mResult.Ending);
  Assert.AreEqual(1, Integer(Length(FProbed)));
  Assert.AreEqual('0,1,2,3', TRecordText.Ints(FProbed[0]));
end;

procedure TBreakingChangeSearchTests.StopsWhenFlaky;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(4, 0, Recording(
    function(AKept: TArray<Integer>): TBreakingChangeOutcome
    begin
      if Length(FProbed) = 1 then
      begin
        Result := TBreakingChangeOutcome.Red;
      end
      else
      begin
        Result := TBreakingChangeOutcome.Green;
      end;
    end), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.Flaky, mResult.Ending);
  Assert.AreEqual(2, Integer(Length(FProbed)));
end;

procedure TBreakingChangeSearchTests.StopsWhenBaseIsNotGreen;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(4, 0, RedWith([]), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.BaseNotGreen, mResult.Ending);
  Assert.AreEqual(3, Integer(Length(FProbed)));
  Assert.AreEqual('', TRecordText.Ints(FProbed[2]));
  Assert.AreEqual(0, Integer(Length(mResult.Culprits)));
end;

procedure TBreakingChangeSearchTests.NoChangesNeedNoRun;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(0, 0, RedWith([]), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.NoChanges, mResult.Ending);
  Assert.AreEqual(0, Integer(Length(FProbed)));
end;

procedure TBreakingChangeSearchTests.StopsAtRunLimit;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(40, 5, RedWith([17]), nil);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.RunLimit, mResult.Ending);
  Assert.AreEqual(5, Integer(Length(FProbed)));
  Assert.IsTrue(Contains(mResult.Culprits, 17), 'kleinste bekannte rote Menge enthält den Verursacher');
end;

procedure TBreakingChangeSearchTests.StopsWhenCancelled;
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(10, 0, RedWith([7]),
    function: Boolean
    begin
      Result := Length(FProbed) >= 4;
    end);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.Cancelled, mResult.Ending);
  Assert.AreEqual(4, Integer(Length(FProbed)));
end;

procedure TBreakingChangeSearchTests.CancelDuringRunGivesNoAnswer(ARun: Integer);
var
  mResult: TBreakingChangeResult;
begin
  mResult := TBreakingChangeSearch.Run(10, 0, Recording(
    function(AKept: TArray<Integer>): TBreakingChangeOutcome
    begin
      // Der abgebrochene Bau kommt als „unbestimmt“ zurück.
      Result := TBreakingChangeOutcome.Green;
      if Length(FProbed) = ARun then
      begin
        Result := TBreakingChangeOutcome.Unresolved;
      end
      else if Contains(AKept, 7) then
      begin
        Result := TBreakingChangeOutcome.Red;
      end;
    end),
    function: Boolean
    begin
      Result := Length(FProbed) >= ARun;
    end);
  Assert.AreEqual<TBreakingChangeEnd>(TBreakingChangeEnd.Cancelled, mResult.Ending);
  Assert.AreEqual(ARun, Integer(Length(FProbed)), 'danach kein Lauf mehr');
  Assert.AreEqual(ARun - 1, Integer(Length(mResult.Runs)));
end;

procedure TBreakingChangeSearchTests.ProbesNoSubsetTwice;
var
  mFirst: Integer;
  mSecond: Integer;
begin
  TBreakingChangeSearch.Run(16, 0, RedWith([3, 11]), nil);
  for mFirst := 2 to High(FProbed) do
  begin
    for mSecond := mFirst + 1 to High(FProbed) do
    begin
      Assert.AreNotEqual(TRecordText.Ints(FProbed[mFirst]), TRecordText.Ints(FProbed[mSecond]));
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeSearchTests);

end.
