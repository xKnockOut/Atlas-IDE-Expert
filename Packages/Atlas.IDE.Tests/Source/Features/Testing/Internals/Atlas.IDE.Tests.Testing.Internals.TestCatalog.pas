/// <summary>Tests nach ihrem vollen Namen: Namen einer Testunit und letzter Stand je Testmethode.</summary>
/// <remarks>
/// Teil der Testliste ohne VCL und Open Tools API (#2644, IAtlasTestCatalog aus Atlas.IDE.Base.Foundation.Tests):
/// - Ein Test heißt Unit.Fixture.Methode. Fälle aus [TestCase] haben keinen eigenen Eintrag: Eine Verknüpfung gilt der
///   Methode, und die ist rot, sobald ein Fall rot ist.
/// - Die Stände kommen aus mehreren Läufen (abgelegte Läufe früherer Sitzungen, danach die Sitzung selbst). Ein
///   späterer Lauf ersetzt nur die Tests, die er enthält. Zu jedem Stand gehört der Beginn seines Laufs (#2053): Ein
///   Ergebnis von gestern sagt nichts über Code von heute.
/// - Ein hängender Test (#2397) gilt als rot, bis er ein Ergebnis hat: Der letzte Lauf scheiterte an ihm.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.TestCatalog;

interface

uses
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  /// <summary>Volle Namen der Testmethoden einer Testunit.</summary>
  TAtlasTestCatalogNames = class
  public
    /// <summary>Unit.Fixture.Methode aller Testmethoden in AUnit in ihrer Reihenfolge; leer ohne Unit-Namen.</summary>
    class function NamesOf(const AUnit: TDUnitXUnit): TArray<string>; static;
    /// <summary>Kommt der Test in den Ergebnissen ACases vor? Je Name aus ANames ein Eintrag; übersprungene Tests
    /// zählen nicht.</summary>
    class function RanIn(const ACases: TArray<TTestCaseResult>; const ANames: TArray<string>): TArray<Boolean>; static;
    /// <summary>Volle Namen der Testmethoden in AUnit mit [Ignore] (#2053): Sie laufen nie.</summary>
    class function IgnoredOf(const AUnit: TDUnitXUnit): TArray<string>; static;
    /// <summary>ANames mit den Methoden statt der Fixtures (#2053): Unit.Fixture wird zu allen Namen aus AAll in dieser
    /// Fixture, jeder andere Name bleibt. Namen aus AIgnored fallen weg.</summary>
    class function MethodsOf(const AAll, AIgnored, ANames: TArray<string>): TArray<string>; static;
    /// <summary>Die Units aus AFiles, in denen Tests aus ANames stehen können (#2053): Der Unit-Name ist der Anfang des
    /// vollen Namens. Jede Datei einmal.</summary>
    class function UnitFiles(const AFiles, ANames: TArray<string>): TArray<string>; static;
  end;

  /// <summary>Stand des Codes (UTC) im Testprogramm, aus dem das Ergebnis ACase stammt.</summary>
  TAtlasTestBuiltFunc = reference to function(const ACase: TTestCaseResult): TDateTime;

  /// <summary>Letzter Stand einer Testmethode.</summary>
  TAtlasNamedTestEntry = record
    /// <summary>Ergebnis aller Fälle zusammen.</summary>
    State: TAtlasNamedTestState;
    /// <summary>Stand des Codes (UTC); bei Fällen aus mehreren Läufen der früheste.</summary>
    BuiltUtc: TDateTime;
    /// <summary>Den Stand AState eines weiteren Falls mit dem Stand des Codes ABuiltUtc aufnehmen: Rot geht vor
    /// grün vor nicht gelaufen.</summary>
    procedure Add(AState: TAtlasNamedTestState; ABuiltUtc: TDateTime);
  end;

  /// <summary>Letzter Stand je Testmethode aus den übernommenen Läufen.</summary>
  TAtlasNamedTestStates = class
  private
    /// <summary>Stand je vollem Namen (Schlüssel klein).</summary>
    FStates: TDictionary<string, TAtlasNamedTestEntry>;
    /// <summary>Stand des Codes je hängender Methode bzw. Fixture (voller Name klein).</summary>
    FHangs: TDictionary<string, TDateTime>;
    /// <summary>Stand des Tests AName in AEntry; False ohne. Ein Hänger der Methode oder ihrer Fixture geht vor.
    /// </summary>
    function Find(const AName: string; out AEntry: TAtlasNamedTestEntry): Boolean;
  public
    /// <summary>Ohne Läufe: Jeder Test ist nicht gelaufen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ergebnisse ACases übernehmen; sie ersetzen den Stand der Methoden, die darin vorkommen. ABuilt nennt
    /// den Stand ihres Codes.</summary>
    procedure Take(const ACases: TArray<TTestCaseResult>; const ABuilt: TAtlasTestBuiltFunc);
    /// <summary>AHangs sind jetzt die hängenden Tests ohne späteres Ergebnis (ersetzt die vorige Liste): Sie und alle
    /// Tests einer hängenden Fixture sind rot.</summary>
    procedure NoteHangs(const AHangs: TArray<TAtlasTestHung>);
    /// <summary>Stand der Tests ANames in ihrer Reihenfolge.</summary>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <summary>Stammt der Stand aus einem Testprogramm mit dem Code von ASinceUtc oder später? Je Name aus ANames ein
    /// Eintrag; ohne Stand nein.</summary>
    function BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
  end;

  /// <summary>Text der Datei AFileName; False, wenn sie sich gerade nicht lesen lässt.</summary>
  TAtlasTestReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Übernimmt abgelegte letzte Läufe (tests.lastRun) in die Stände, jede Datei nur bei Änderung.</summary>
  TAtlasStoredTestRuns = class
  private
    FStates: TAtlasNamedTestStates;
    /// <summary>Änderungszeit der schon übernommenen Dateien.</summary>
    FRead: TDictionary<string, TDateTime>;
    FReadText: TAtlasTestReadText;
    FAgeOf: TAtlasTestAgeOf;
  public
    /// <summary>AStates gehört dem Aufrufer und lebt länger; AAgeOf nennt die Änderungszeit (0 ohne Datei).</summary>
    constructor Create(AStates: TAtlasNamedTestStates; const AReadText: TAtlasTestReadText;
      const AAgeOf: TAtlasTestAgeOf);
    destructor Destroy; override;
    /// <summary>Den Lauf aus AFileName übernehmen, wenn die Datei neu oder geändert ist. War sie gesperrt, versucht es
    /// der nächste Aufruf wieder.</summary>
    procedure Take(const AFileName: string);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults.RunFile,
  Atlas.Text.Uris,
  Atlas.IDE.Tests.Testing.Internals.CaseMatch;

/// <summary>Schlüssel eines vollen Namens: Die Schreibweise zählt nicht.</summary>
function KeyOf(const AFullName: string): string;
begin
  Result := AnsiLowerCase(AFullName);
end;

/// <summary>Schlüssel der Testmethode von ACase, ohne den Fall; ohne bekannte Unit nur Fixture.Methode.</summary>
function MethodKeyOf(const ACase: TTestCaseResult): string;
begin
  Result := KeyOf(TAtlasTestCaseMatch.MethodName(ACase));
end;

{ TAtlasTestCatalogNames }

class function TAtlasTestCatalogNames.NamesOf(const AUnit: TDUnitXUnit): TArray<string>;
var
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mCount: Integer;
begin
  Result := nil;
  if AUnit.UnitName = '' then
  begin
    Exit;
  end;
  SetLength(Result, AUnit.TestCount);
  mCount := 0;
  for mFixture in AUnit.Fixtures do
  begin
    for mTest in mFixture.Tests do
    begin
      Result[mCount] := string.Join('.', TArray<string>.Create(AUnit.UnitName, mFixture.Name, mTest.Method));
      Inc(mCount);
    end;
  end;
end;

class function TAtlasTestCatalogNames.RanIn(const ACases: TArray<TTestCaseResult>;
  const ANames: TArray<string>): TArray<Boolean>;
var
  mRan: TDictionary<string, Boolean>;
  mCase: TTestCaseResult;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  mRan := TDictionary<string, Boolean>.Create(Length(ACases));
  try
    for mCase in ACases do
    begin
      if mCase.Outcome <> TTestOutcome.Skipped then
      begin
        mRan.AddOrSetValue(MethodKeyOf(mCase), True);
      end;
    end;
    for mIndex := 0 to High(ANames) do
    begin
      Result[mIndex] := mRan.ContainsKey(KeyOf(ANames[mIndex]));
    end;
  finally
    mRan.Free;
  end;
end;

class function TAtlasTestCatalogNames.IgnoredOf(const AUnit: TDUnitXUnit): TArray<string>;
var
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mIgnored: TList<string>;
begin
  mIgnored := TList<string>.Create;
  try
    for mFixture in AUnit.Fixtures do
    begin
      for mTest in mFixture.Tests do
      begin
        if mTest.Ignored then
        begin
          mIgnored.Add(string.Join('.', TArray<string>.Create(AUnit.UnitName, mFixture.Name, mTest.Method)));
        end;
      end;
    end;
    Result := mIgnored.ToArray;
  finally
    mIgnored.Free;
  end;
end;

/// <summary>Die Namen ANames in AFixtures nach ihrer Fixture (Schlüssel klein) einordnen.</summary>
procedure GroupByFixture(const ANames: TArray<string>; AFixtures: TObjectDictionary<string, TList<string>>);
var
  mMethods: TList<string>;
  mName, mKey: string;
begin
  for mName in ANames do
  begin
    mKey := KeyOf(Copy(mName, 1, LastDelimiter('.', mName) - 1));
    if not AFixtures.TryGetValue(mKey, mMethods) then
    begin
      mMethods := TList<string>.Create;
      AFixtures.Add(mKey, mMethods);
    end;
    mMethods.Add(mName);
  end;
end;

/// <summary>Die Namen ANames ohne die aus AIgnored (Schlüssel klein) an ATarget anhängen.</summary>
procedure AddRunnable(const ANames: TArray<string>; AIgnored: TDictionary<string, Boolean>; ATarget: TList<string>);
var
  mName: string;
begin
  for mName in ANames do
  begin
    if not AIgnored.ContainsKey(KeyOf(mName)) then
    begin
      ATarget.Add(mName);
    end;
  end;
end;

class function TAtlasTestCatalogNames.MethodsOf(const AAll, AIgnored, ANames: TArray<string>): TArray<string>;
var
  mFixtures: TObjectDictionary<string, TList<string>>;
  mIgnored: TDictionary<string, Boolean>;
  mMethods, mResult: TList<string>;
  mName: string;
begin
  mResult := TList<string>.Create;
  mIgnored := TDictionary<string, Boolean>.Create;
  mFixtures := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  try
    GroupByFixture(AAll, mFixtures);
    for mName in AIgnored do
    begin
      mIgnored.AddOrSetValue(KeyOf(mName), True);
    end;
    for mName in ANames do
    begin
      if mFixtures.TryGetValue(KeyOf(mName), mMethods) then
      begin
        AddRunnable(mMethods.ToArray, mIgnored, mResult);
      end
      else
      begin
        AddRunnable(TArray<string>.Create(mName), mIgnored, mResult);
      end;
    end;
    Result := mResult.ToArray;
  finally
    mFixtures.Free;
    mIgnored.Free;
    mResult.Free;
  end;
end;

/// <summary>Alle Anfänge von AName, die vor einem Punkt enden, in ATarget (Schlüssel klein) merken.</summary>
procedure AddPrefixes(const AName: string; ATarget: TDictionary<string, Boolean>);
var
  mKey: string;
  mIndex: Integer;
begin
  mKey := KeyOf(AName);
  for mIndex := 2 to Length(mKey) do
  begin
    if mKey[mIndex] = '.' then
    begin
      ATarget.AddOrSetValue(Copy(mKey, 1, mIndex - 1), True);
    end;
  end;
end;

class function TAtlasTestCatalogNames.UnitFiles(const AFiles, ANames: TArray<string>): TArray<string>;
var
  mUnits, mSeen: TDictionary<string, Boolean>;
  mFound: TList<string>;
  mName, mFileName: string;
begin
  mFound := TList<string>.Create;
  mUnits := TDictionary<string, Boolean>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mName in ANames do
    begin
      AddPrefixes(mName, mUnits);
    end;
    for mFileName in AFiles do
    begin
      if mUnits.ContainsKey(KeyOf(ChangeFileExt(TTextUris.FileNameOf(mFileName), ''))) and
        mSeen.TryAdd(KeyOf(mFileName), True) then
      begin
        mFound.Add(mFileName);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mSeen.Free;
    mUnits.Free;
    mFound.Free;
  end;
end;

{ TAtlasNamedTestEntry }

procedure TAtlasNamedTestEntry.Add(AState: TAtlasNamedTestState; ABuiltUtc: TDateTime);
begin
  // Reihenfolge der Aufzählung: nicht gelaufen, grün, rot.
  if AState > State then
  begin
    State := AState;
  end;
  if ABuiltUtc < BuiltUtc then
  begin
    BuiltUtc := ABuiltUtc;
  end;
end;

{ TAtlasNamedTestStates }

constructor TAtlasNamedTestStates.Create;
begin
  inherited Create;
  FStates := TDictionary<string, TAtlasNamedTestEntry>.Create;
  FHangs := TDictionary<string, TDateTime>.Create;
end;

destructor TAtlasNamedTestStates.Destroy;
begin
  FHangs.Free;
  FStates.Free;
  inherited Destroy;
end;

procedure TAtlasNamedTestStates.Take(const ACases: TArray<TTestCaseResult>; const ABuilt: TAtlasTestBuiltFunc);
const
  cStates: array[TTestOutcome] of TAtlasNamedTestState = (TAtlasNamedTestState.Passed, TAtlasNamedTestState.Failed,
    TAtlasNamedTestState.Failed, TAtlasNamedTestState.NotRun);
var
  mRun: TDictionary<string, TAtlasNamedTestEntry>;
  mCase: TTestCaseResult;
  mKey: string;
  mKnown: TAtlasNamedTestEntry;
  mEntry: TPair<string, TAtlasNamedTestEntry>;
begin
  mRun := TDictionary<string, TAtlasNamedTestEntry>.Create(Length(ACases));
  try
    for mCase in ACases do
    begin
      mKey := MethodKeyOf(mCase);
      if not mRun.TryGetValue(mKey, mKnown) then
      begin
        mKnown.State := cStates[mCase.Outcome];
        mKnown.BuiltUtc := ABuilt(mCase);
      end;
      mKnown.Add(cStates[mCase.Outcome], ABuilt(mCase));
      mRun.AddOrSetValue(mKey, mKnown);
    end;
    for mEntry in mRun do
    begin
      FStates.AddOrSetValue(mEntry.Key, mEntry.Value);
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasNamedTestStates.NoteHangs(const AHangs: TArray<TAtlasTestHung>);
var
  mHung: TAtlasTestHung;
begin
  FHangs.Clear;
  for mHung in AHangs do
  begin
    // Bei einer Fixture ist die Methode leer, der Schlüssel also ihr voller Name.
    FHangs.AddOrSetValue(MethodKeyOf(TAtlasTestHangs.TestOf(mHung)), mHung.BuiltUtc);
  end;
end;

function TAtlasNamedTestStates.Find(const AName: string; out AEntry: TAtlasNamedTestEntry): Boolean;
var
  mKey: string;
  mBuiltUtc: TDateTime;
begin
  mKey := KeyOf(AName);
  if FHangs.TryGetValue(mKey, mBuiltUtc) or
    FHangs.TryGetValue(Copy(mKey, 1, LastDelimiter('.', mKey) - 1), mBuiltUtc) then
  begin
    AEntry.State := TAtlasNamedTestState.Failed;
    AEntry.BuiltUtc := mBuiltUtc;
    Exit(True);
  end;
  Result := FStates.TryGetValue(mKey, AEntry);
end;

function TAtlasNamedTestStates.StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
var
  mIndex: Integer;
  mEntry: TAtlasNamedTestEntry;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    if Find(ANames[mIndex], mEntry) then
    begin
      Result[mIndex] := mEntry.State;
    end;
  end;
end;

function TAtlasNamedTestStates.BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
var
  mIndex: Integer;
  mEntry: TAtlasNamedTestEntry;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := Find(ANames[mIndex], mEntry) and (mEntry.BuiltUtc >= ASinceUtc);
  end;
end;

{ TAtlasStoredTestRuns }

constructor TAtlasStoredTestRuns.Create(AStates: TAtlasNamedTestStates; const AReadText: TAtlasTestReadText;
  const AAgeOf: TAtlasTestAgeOf);
begin
  inherited Create;
  FStates := AStates;
  FReadText := AReadText;
  FAgeOf := AAgeOf;
  FRead := TDictionary<string, TDateTime>.Create;
end;

destructor TAtlasStoredTestRuns.Destroy;
begin
  FRead.Free;
  FReadText := nil;
  FAgeOf := nil;
  inherited Destroy;
end;

procedure TAtlasStoredTestRuns.Take(const AFileName: string);
var
  mAge, mKnown, mBuiltUtc: TDateTime;
  mText: string;
  mRun: TTestRunFile;
  mCases: TArray<TTestCaseResult>;
  mIndex: Integer;
begin
  mAge := FAgeOf(AFileName);
  if (mAge = 0) or (FRead.TryGetValue(AFileName, mKnown) and (mKnown = mAge)) then
  begin
    Exit;
  end;
  if not FReadText(AFileName, mText) then
  begin
    // Gesperrt: Die Änderungszeit bleibt gleich, darum nicht als gelesen merken.
    Exit;
  end;
  FRead.AddOrSetValue(AFileName, mAge);
  if not TTestRunFiles.Parse(mText, mRun) then
  begin
    Exit;
  end;
  mCases := nil;
  SetLength(mCases, Length(mRun.Cases));
  for mIndex := 0 to High(mRun.Cases) do
  begin
    mCases[mIndex] := mRun.Cases[mIndex].Test;
  end;
  // Eine Ablage aus älteren Fassungen nennt den Stand nicht (0): Ihre Ergebnisse gelten als veraltet.
  mBuiltUtc := mRun.BuiltAtUtc;
  FStates.Take(mCases,
    function(const ACase: TTestCaseResult): TDateTime
    begin
      Result := mBuiltUtc;
    end);
end;

end.
