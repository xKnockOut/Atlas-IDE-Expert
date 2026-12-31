/// <summary>Ordnet die Ergebnisse eines Testlaufs den Tests im Quelltext zu: fehlende Unit, gleicher Test, ganz
/// gelaufene Methoden.</summary>
/// <remarks>
/// Zuordnung der Ergebnisse ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// - Der NUnit-Logger von DUnitX (Vorlage von RAD Studio) nennt je Test nur „Methode[.Fall]“ und darum die Fixture und
///   ihre Namensräume. Ohne Unit fände die Testliste keinen Stand, ein Fehlschlag keine Datei und --run keinen Test.
///   WithUnits ergänzt sie aus den Testunits des Testprojekts, einmal gleich nach dem Lesen des Berichts.
/// - Die Namensräume sind nur ein Hinweis (UnitScope): DUnitX lässt Ebenen mit nur einem Kind weg, aus Rechner.Tests
///   mit einer Fixture wird „Rechner“. Passen mehrere Units, bleibt die Unit leer.
/// - Ein neuer Lauf ersetzt die Ergebnisse seiner Tests (Merged). Lief eine Methode ganz (WholeMethods), gelten auch
///   ihre übrigen alten Fälle nicht mehr: Ein umbenannter [TestCase] hielte sie sonst für immer rot.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CaseMatch;

interface

uses
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults;

type
  /// <summary>Zuordnung zwischen Ergebnissen und Tests.</summary>
  TAtlasTestCaseMatch = class
  public
    /// <summary>Gibt es in ACases Tests ohne Unit?</summary>
    class function LackUnits(const ACases: TArray<TTestCaseResult>): Boolean; static;
    /// <summary>Die Units aus AFiles, in denen Tests aus ACases ohne Unit stehen können; jede Datei einmal.</summary>
    class function UnitFiles(const ACases: TArray<TTestCaseResult>; const AFiles: TArray<string>): TArray<string>;
      static;
    /// <summary>ACases, wo die Unit fehlt, mit der Unit aus AUnits und dem vollen Namen Unit.Fixture.Methode[.Fall];
    /// ohne genau eine passende Unit bleibt ein Ergebnis, wie es ist.</summary>
    class function WithUnits(const ACases: TArray<TTestCaseResult>;
      const AUnits: TArray<TDUnitXUnit>): TArray<TTestCaseResult>; static;
    /// <summary>Unit.Fixture.Methode von ACase, ohne den Fall; ohne bekannte Unit nur Fixture.Methode.</summary>
    class function MethodName(const ACase: TTestCaseResult): string; static;
    /// <summary>Schlüssel des Tests von ACase aus Unit, Fixture, Methode und Fall; die Schreibweise zählt nicht.
    /// </summary>
    class function TestKey(const ACase: TTestCaseResult): string; static;
    /// <summary>Derselbe Test: Fixture, Methode und Fall gleich, die Unit gleich oder auf einer Seite unbekannt?
    /// </summary>
    class function SameTest(const ALeft, ARight: TTestCaseResult): Boolean; static;
    /// <summary>Methoden (MethodName) aus ACases, die ein Lauf mit den Namen ATests (für --run; leer = alle) mit allen
    /// Fällen ausgeführt hat. Fälle nennt der Quelltext AUnits; fehlt er, gilt ein Lauf einzelner Fälle nicht als
    /// ganz.</summary>
    class function WholeMethods(const ACases: TArray<TTestCaseResult>; const ATests: TArray<string>;
      const AUnits: TArray<TDUnitXUnit>): TArray<string>; static;
    /// <summary>ACases und die Ergebnisse AFresh eines neuen Laufs: Ein neues ersetzt das alte desselben Tests, die
    /// Methoden AWhole verlieren alle alten Fälle.</summary>
    class function Merged(const ACases, AFresh: TArray<TTestCaseResult>;
      const AWhole: TArray<string>): TArray<TTestCaseResult>; static;
    /// <summary>Die Ergebnisse aus ACases, deren Test auch in AKnown steht.</summary>
    class function Among(const ACases, AKnown: TArray<TTestCaseResult>): TArray<TTestCaseResult>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.PathKeys,
  Atlas.Text.Uris;

const
  /// <summary>Trennt die Teile eines Schlüssels; kommt in Namen nicht vor.</summary>
  cSeparator = #9;
  /// <summary>Steht im Verzeichnis für „irgendeine Unit“; kein Unit-Name.</summary>
  cAnyUnit = '*';

type
  /// <summary>Menge von Schlüsseln (klein geschrieben).</summary>
  TKeySet = TDictionary<string, Boolean>;

  /// <summary>Beantwortet für einen Lauf, welche Methoden er ganz ausgeführt hat.</summary>
  TWholeCheck = class
  private
    /// <summary>Namen des Laufs für --run, ohne Optionen.</summary>
    FNames: TArray<string>;
    /// <summary>Dieselben Namen klein, zum Nachschlagen.</summary>
    FKeys: TKeySet;
    /// <summary>Je Fixture (voller Name klein): lief sie ganz?</summary>
    FFixtures: TKeySet;
    FUnits: TArray<TDUnitXUnit>;
    /// <summary>Lief die Fixture mit dem vollen Namen AFixture ganz?</summary>
    function IsWholeFixture(const AFixture: string): Boolean;
    /// <summary>Hat die Methode von ACase laut Quelltext Fälle, und stehen alle in den Namen?</summary>
    function HasAllCases(const ACase: TTestCaseResult): Boolean;
  public
    /// <summary>ATests sind die Namen des Laufs (leer = alle), AUnits die Testunits dazu.</summary>
    constructor Create(const ATests: TArray<string>; const AUnits: TArray<TDUnitXUnit>);
    destructor Destroy; override;
    /// <summary>Lief die Methode von ACase mit allen Fällen?</summary>
    function IsWhole(const ACase: TTestCaseResult): Boolean;
  end;

/// <summary>Gehört ACase zu einer Fixture, deren Unit der Bericht nicht nennt?</summary>
function LacksUnit(const ACase: TTestCaseResult): Boolean;
begin
  Result := (ACase.UnitName = '') and (ACase.Fixture <> '');
end;

/// <summary>Kann die Unit AUnitName im Bericht unter den Namensräumen AScope stehen? Die oberste Ebene stimmt überein,
/// von den übrigen können welche fehlen; ohne Namensräume kommt jede Unit infrage.</summary>
function InScope(const AUnitName, AScope: string): Boolean;
var
  mUnit, mScope: TArray<string>;
  mIndex, mNext: Integer;
begin
  if AScope = '' then
  begin
    Exit(True);
  end;
  // Klein wie die Schlüssel der Namensräume: SameText gleicht nur A bis Z an.
  mUnit := AnsiLowerCase(AUnitName).Split(['.']);
  mScope := AnsiLowerCase(AScope).Split(['.']);
  Result := (Length(mUnit) > 0) and (mUnit[0] = mScope[0]);
  mNext := 1;
  for mIndex := 1 to High(mUnit) do
  begin
    if (mNext <= High(mScope)) and (mUnit[mIndex] = mScope[mNext]) then
    begin
      Inc(mNext);
    end;
  end;
  Result := Result and (mNext > High(mScope));
end;

/// <summary>Fixture, Methode und Fall von ACase klein als Schlüssel; ohne Methode der volle Name.</summary>
function NameKey(const ACase: TTestCaseResult): string;
begin
  Result := ACase.FullName;
  if ACase.Method <> '' then
  begin
    Result := ACase.Fixture + cSeparator + ACase.Method + cSeparator + ACase.CaseName;
  end;
  Result := AnsiLowerCase(Result);
end;

/// <summary>Die Tests aus ACases in ATests merken, je einmal mit ihrer und mit irgendeiner Unit.</summary>
procedure Remember(const ACases: TArray<TTestCaseResult>; ATests: TKeySet);
var
  mCase: TTestCaseResult;
begin
  for mCase in ACases do
  begin
    ATests.AddOrSetValue(TAtlasTestCaseMatch.TestKey(mCase), True);
    ATests.AddOrSetValue(cAnyUnit + cSeparator + NameKey(mCase), True);
  end;
end;

/// <summary>Steht der Test von ACase (wie SameTest) in ATests?</summary>
function Knows(ATests: TKeySet; const ACase: TTestCaseResult): Boolean;
begin
  if ACase.UnitName = '' then
  begin
    Result := ATests.ContainsKey(cAnyUnit + cSeparator + NameKey(ACase));
  end
  else
  begin
    Result := ATests.ContainsKey(TAtlasTestCaseMatch.TestKey(ACase)) or
      ATests.ContainsKey(cSeparator + NameKey(ACase));
  end;
end;

/// <summary>Die eine Unit aus AUnits (Stellen AIndexes: Units mit der Fixture von ACase), zu der ACase gehört; -1
/// ohne oder bei mehreren. Eine Unit mit der Methode geht vor, geerbte Methoden stehen nur in der Basis.</summary>
function UnitOf(const ACase: TTestCaseResult; const AUnits: TArray<TDUnitXUnit>;
  const AIndexes: TArray<Integer>): Integer;
var
  mIndex, mFixture, mTest, mByMethod, mMethods, mFixtures: Integer;
begin
  Result := -1;
  mByMethod := -1;
  mMethods := 0;
  mFixtures := 0;
  for mIndex in AIndexes do
  begin
    if InScope(AUnits[mIndex].UnitName, ACase.UnitScope) and
      AUnits[mIndex].Find(ACase.Fixture, ACase.Method, mFixture, mTest) then
    begin
      Inc(mFixtures);
      Result := mIndex;
      if mTest >= 0 then
      begin
        Inc(mMethods);
        mByMethod := mIndex;
      end;
    end;
  end;
  if mMethods = 1 then
  begin
    Result := mByMethod;
  end
  else if (mMethods > 1) or (mFixtures > 1) then
  begin
    Result := -1;
  end;
end;

/// <summary>Für jede Fixture (Name klein) die Stellen ihrer Units in AUnits; Units ohne Namen zählen nicht.</summary>
procedure IndexFixtures(const AUnits: TArray<TDUnitXUnit>; ATarget: TDictionary<string, TArray<Integer>>);
var
  mUnit: Integer;
  mFixture: TDUnitXFixture;
  mKey: string;
  mKnown: TArray<Integer>;
begin
  for mUnit := 0 to High(AUnits) do
  begin
    if AUnits[mUnit].UnitName = '' then
    begin
      Continue;
    end;
    for mFixture in AUnits[mUnit].Fixtures do
    begin
      mKey := AnsiLowerCase(mFixture.Name);
      if not ATarget.TryGetValue(mKey, mKnown) then
      begin
        mKnown := nil;
      end;
      ATarget.AddOrSetValue(mKey, mKnown + [mUnit]);
    end;
  end;
end;

{ TWholeCheck }

constructor TWholeCheck.Create(const ATests: TArray<string>; const AUnits: TArray<TDUnitXUnit>);
var
  mName: string;
begin
  inherited Create;
  FKeys := TKeySet.Create;
  FFixtures := TKeySet.Create;
  FUnits := AUnits;
  for mName in ATests do
  begin
    // Optionen (--include:Kategorie) wählen Methoden, nie einzelne Fälle.
    if (mName <> '') and not StartsStr('--', mName) then
    begin
      FNames := FNames + [mName];
      FKeys.AddOrSetValue(AnsiLowerCase(mName), True);
    end;
  end;
end;

destructor TWholeCheck.Destroy;
begin
  FFixtures.Free;
  FKeys.Free;
  inherited Destroy;
end;

function TWholeCheck.IsWholeFixture(const AFixture: string): Boolean;
var
  mName, mKey, mNext: string;
begin
  mKey := AnsiLowerCase(AFixture);
  if FFixtures.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  // --run nennt Namensraum, Unit oder Fixture. Ein Name, der mitten im Wort endet (TFoo bei TFooBar), trifft nur in
  // älteren Fassungen von DUnitX: im Zweifel nicht ganz, dann bleiben die alten Fälle stehen.
  Result := False;
  for mName in FNames do
  begin
    mNext := Copy(AFixture, Length(mName) + 1, 1);
    Result := Result or (StartsText(mName, AFixture) and ((mNext = '') or (mNext = '.')));
  end;
  FFixtures.Add(mKey, Result);
end;

function TWholeCheck.HasAllCases(const ACase: TTestCaseResult): Boolean;
var
  mUnit: TDUnitXUnit;
  mFixture, mTest: Integer;
  mName: string;
begin
  Result := False;
  for mUnit in FUnits do
  begin
    if AnsiSameText(mUnit.UnitName, ACase.UnitName) and
      mUnit.Find(ACase.Fixture, ACase.Method, mFixture, mTest) and (mTest >= 0) then
    begin
      Result := True;
      for mName in TDUnitXCommandLine.RunNames(mUnit, mFixture, mTest, -1) do
      begin
        Result := Result and FKeys.ContainsKey(AnsiLowerCase(mName));
      end;
      Exit;
    end;
  end;
end;

function TWholeCheck.IsWhole(const ACase: TTestCaseResult): Boolean;
begin
  if Length(FNames) = 0 then
  begin
    Exit(True);
  end;
  Result := (ACase.UnitName <> '') and
    (IsWholeFixture(TDUnitXCommandLine.TestName(ACase.UnitName, ACase.Fixture, '')) or
    FKeys.ContainsKey(AnsiLowerCase(TAtlasTestCaseMatch.MethodName(ACase))) or HasAllCases(ACase));
end;

{ TAtlasTestCaseMatch }

class function TAtlasTestCaseMatch.LackUnits(const ACases: TArray<TTestCaseResult>): Boolean;
var
  mCase: TTestCaseResult;
begin
  Result := False;
  for mCase in ACases do
  begin
    if LacksUnit(mCase) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Passt die Unit AUnitName zu einem der Namensräume in AScopes?</summary>
function InAnyScope(const AUnitName: string; AScopes: TKeySet): Boolean;
var
  mScope: string;
begin
  for mScope in AScopes.Keys do
  begin
    if InScope(AUnitName, mScope) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasTestCaseMatch.UnitFiles(const ACases: TArray<TTestCaseResult>;
  const AFiles: TArray<string>): TArray<string>;
var
  mScopes, mSeen: TKeySet;
  mCase: TTestCaseResult;
  mFileName: string;
  mFound: TList<string>;
begin
  mFound := TList<string>.Create;
  mScopes := TKeySet.Create;
  mSeen := TKeySet.Create;
  try
    for mCase in ACases do
    begin
      if LacksUnit(mCase) then
      begin
        mScopes.AddOrSetValue(AnsiLowerCase(mCase.UnitScope), True);
      end;
    end;
    for mFileName in AFiles do
    begin
      if SameText(ExtractFileExt(mFileName), '.pas') and
        InAnyScope(ChangeFileExt(TTextUris.FileNameOf(mFileName), ''), mScopes) and
        mSeen.TryAdd(TPathKeys.KeyOf(mFileName), True) then
      begin
        mFound.Add(mFileName);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mSeen.Free;
    mScopes.Free;
    mFound.Free;
  end;
end;

class function TAtlasTestCaseMatch.WithUnits(const ACases: TArray<TTestCaseResult>;
  const AUnits: TArray<TDUnitXUnit>): TArray<TTestCaseResult>;
var
  mFixtures: TDictionary<string, TArray<Integer>>;
  mKnown: TArray<Integer>;
  mIndex, mUnit: Integer;
begin
  Result := Copy(ACases);
  mFixtures := TDictionary<string, TArray<Integer>>.Create;
  try
    IndexFixtures(AUnits, mFixtures);
    for mIndex := 0 to High(Result) do
    begin
      if LacksUnit(Result[mIndex]) and mFixtures.TryGetValue(AnsiLowerCase(Result[mIndex].Fixture), mKnown) then
      begin
        mUnit := UnitOf(Result[mIndex], AUnits, mKnown);
        if mUnit >= 0 then
        begin
          Result[mIndex].UnitName := AUnits[mUnit].UnitName;
          Result[mIndex].FullName := TDUnitXCommandLine.CaseName(AUnits[mUnit].UnitName, Result[mIndex].Fixture,
            Result[mIndex].Method, Result[mIndex].CaseName);
        end;
      end;
    end;
  finally
    mFixtures.Free;
  end;
end;

class function TAtlasTestCaseMatch.MethodName(const ACase: TTestCaseResult): string;
begin
  Result := TDUnitXCommandLine.TestName(ACase.UnitName, ACase.Fixture, ACase.Method);
end;

class function TAtlasTestCaseMatch.TestKey(const ACase: TTestCaseResult): string;
begin
  Result := AnsiLowerCase(ACase.UnitName) + cSeparator + NameKey(ACase);
end;

class function TAtlasTestCaseMatch.SameTest(const ALeft, ARight: TTestCaseResult): Boolean;
begin
  Result := ((ALeft.UnitName = '') or (ARight.UnitName = '') or AnsiSameText(ALeft.UnitName, ARight.UnitName)) and
    (NameKey(ALeft) = NameKey(ARight));
end;

class function TAtlasTestCaseMatch.WholeMethods(const ACases: TArray<TTestCaseResult>; const ATests: TArray<string>;
  const AUnits: TArray<TDUnitXUnit>): TArray<string>;
var
  mCheck: TWholeCheck;
  mSeen: TKeySet;
  mFound: TList<string>;
  mCase: TTestCaseResult;
begin
  mCheck := TWholeCheck.Create(ATests, AUnits);
  try
    mFound := TList<string>.Create;
    mSeen := TKeySet.Create;
    try
      for mCase in ACases do
      begin
        if mSeen.TryAdd(AnsiLowerCase(MethodName(mCase)), True) and mCheck.IsWhole(mCase) then
        begin
          mFound.Add(MethodName(mCase));
        end;
      end;
      Result := mFound.ToArray;
    finally
      mSeen.Free;
      mFound.Free;
    end;
  finally
    mCheck.Free;
  end;
end;

class function TAtlasTestCaseMatch.Merged(const ACases, AFresh: TArray<TTestCaseResult>;
  const AWhole: TArray<string>): TArray<TTestCaseResult>;
var
  mFresh, mWhole: TKeySet;
  mKept: TList<TTestCaseResult>;
  mCase: TTestCaseResult;
  mName: string;
begin
  mKept := TList<TTestCaseResult>.Create;
  mFresh := TKeySet.Create;
  mWhole := TKeySet.Create;
  try
    Remember(AFresh, mFresh);
    for mName in AWhole do
    begin
      mWhole.AddOrSetValue(AnsiLowerCase(mName), True);
    end;
    for mCase in ACases do
    begin
      if not Knows(mFresh, mCase) and not mWhole.ContainsKey(AnsiLowerCase(MethodName(mCase))) then
      begin
        mKept.Add(mCase);
      end;
    end;
    mKept.AddRange(AFresh);
    Result := mKept.ToArray;
  finally
    mWhole.Free;
    mFresh.Free;
    mKept.Free;
  end;
end;

class function TAtlasTestCaseMatch.Among(const ACases, AKnown: TArray<TTestCaseResult>): TArray<TTestCaseResult>;
var
  mKnown: TKeySet;
  mKept: TList<TTestCaseResult>;
  mCase: TTestCaseResult;
begin
  mKept := TList<TTestCaseResult>.Create;
  mKnown := TKeySet.Create;
  try
    Remember(AKnown, mKnown);
    for mCase in ACases do
    begin
      if Knows(mKnown, mCase) then
      begin
        mKept.Add(mCase);
      end;
    end;
    Result := mKept.ToArray;
  finally
    mKnown.Free;
    mKept.Free;
  end;
end;

end.
