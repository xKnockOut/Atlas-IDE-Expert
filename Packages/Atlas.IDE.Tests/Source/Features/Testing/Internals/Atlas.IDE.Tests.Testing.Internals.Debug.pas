/// <summary>Einzelnen DUnitX-Test im Debugger starten, Teil ohne VCL: Auswahl, Startparameter und Haltepunkt.</summary>
/// <remarks>
/// Einzelnen DUnitX-Test im Debugger starten (#585), Teil ohne VCL und Open
/// Tools API:
/// - Auswahl: welcher Test an einer Zeile steht (Code Lens, Befehl am Cursor,
///   Kontextmenü) bzw. zu einem vollen Namen gehört (Willkommensseite #763),
///   mit den Namen für --run (Atlas.Text.DUnitX: [TestCase]-Fälle einzeln)
///   und der Zeile der ersten Anweisung für den einmaligen Haltepunkt.
/// - Startparameter: Die vorhandenen Parameter des Testprojekts bleiben,
///   Optionen, die den Filter oder das Ende stören (--run, --runlist,
///   --include, --exclude, --xmlfile, --exitbehavior, Hilfe), fallen weg;
///   dazu kommen --run:&lt;Namen&gt;, --exitbehavior:Continue (sonst wartet das
///   Programm am Ende auf Enter und die Sitzung endet nicht) und der
///   XML-Bericht für das Ergebnis wie in #69. Atlas setzt sie über die
///   Startprofile (#575) vorübergehend und stellt danach die alten wieder her.
/// - Schalter: Lens, Befehle und Haltepunkt nach den Einstellungen.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Debug;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Internals.Settings;

type
  /// <summary>Ein Test, ein Fall oder eine Fixture zum Ausführen oder Debuggen.</summary>
  TAtlasTestSelection = record
    UnitName: string;
    Fixture: string;
    /// <summary>'' = die ganze Fixture.</summary>
    Method: string;
    /// <summary>'' = alle Fälle bzw. kein [TestCase].</summary>
    CaseName: string;
    /// <summary>Namen für --run.</summary>
    Names: TArray<string>;
    /// <summary>Zeile der ersten Anweisung der Methode (0-basiert); -1 ohne (Fixture, Rumpf unbekannt).</summary>
    BreakLine: Integer;
    /// <summary>Datei des Haltepunkts, wenn nicht die Testunit (#2403: Ausnahme in einer anderen Unit); '' = die
    /// Testunit.</summary>
    BreakFile: string;
    /// <summary>Haltepunkt unabhängig von debug.testBreakAtStart („Debuggen bis zum Fehlschlag“, #2403).</summary>
    BreakForced: Boolean;
    /// <summary>Für Meldungen: Fixture.Methode[.Fall] bzw. Fixture.</summary>
    function Caption: string;
  end;

  /// <summary>Gilt etwas für die Auswahl ASelection?</summary>
  TAtlasTestSelectionCheck = reference to function(const ASelection: TAtlasTestSelection): Boolean;
  TAtlasTestSelectionAction = reference to procedure(const ASelection: TAtlasTestSelection);
  /// <summary>Handlung für die Auswahl ASelection der Testunit AFileName.</summary>
  TAtlasTestFileAction = reference to procedure(const AFileName: string; const ASelection: TAtlasTestSelection);
  TAtlasTestSelectionText = reference to function(const ASelection: TAtlasTestSelection): string;
  /// <summary>Ergebnis einer Serie an einer Marke (#1782).</summary>
  TAtlasTestSeriesMark = record
    Caption: string;
    /// <summary>Die Serie läuft noch (kein Stand).</summary>
    Running: Boolean;
    /// <summary>Mindestens ein Start bestanden bzw. rot; beides = gemischt (gelb).</summary>
    AnyPassed: Boolean;
    AnyFailed: Boolean;
  end;
  /// <summary>Serie an der Marke ASelection (#1782); False ohne Serie für diese Marke.</summary>
  TAtlasTestSeriesMarkFunc = reference to function(const ASelection: TAtlasTestSelection;
    out AMark: TAtlasTestSeriesMark): Boolean;

  /// <summary>Knopf „Vergleichen“ der Testmarke (#1779): Gibt es erwartet und erhalten zur Auswahl, Fenster
  /// zeigen. Ohne Zuweisung kein Knopf. Caption: Text des Knopfs (Vergleichsdateien #1881); nil = „Vergleichen“.
  /// Series: Ergebnis einer Serie statt des letzten Laufs an der Marke (#1782); nil = keins. Steht hier, weil die
  /// Lens alle Haken der Marke über diesen Record bekommt. Benchmark (#2622): Measure startet die Messung (Knopf
  /// „Benchmark messen“ an Marken mit Benchmarks), BenchmarkMark ist der Stand während und nach der Messung (Median
  /// und Streuung); je nil = kein Knopf bzw. keine Marke.</summary>
  TAtlasTestCompareHooks = record
    CanCompare: TAtlasTestSelectionCheck;
    Show: TAtlasTestSelectionAction;
    Caption: TAtlasTestSelectionText;
    Series: TAtlasTestSeriesMarkFunc;
    Measure: TAtlasTestFileAction;
    BenchmarkMark: TAtlasTestSeriesMarkFunc;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Nach dem Build vor dem Lauf bzw. Debuggen (#69, #585): weiter, vom Build-Dienst abgelehnt oder
  /// fehlgeschlagen.</summary>
  TAtlasTestBuildStep = (Go, Refused, Failed);
  /// <summary>Takt nach „Start“ (#585): weiter warten, der Prozess läuft, schon fertig (Bericht da) bzw. bis zur
  /// Zeitgrenze kein Prozess.</summary>
  TAtlasTestDebugWait = (Wait, Running, Finished, TimedOut);
{$SCOPEDENUMS OFF}

  TAtlasTestDebug = class
  public const
    /// <summary>So lange wartet Atlas nach „Start“ auf den Prozess, bevor es die Startparameter zurückstellt.
    /// </summary>
    cStartTimeoutMs = 60000;
  public
    /// <summary>Auswahl für Fixture AFixtureIndex, Test ATestIndex (-1 = Fixture) und Fall ACaseIndex (-1 = alle).
    /// </summary>
    class function Selection(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
      ACaseIndex: Integer): TAtlasTestSelection; static;
    /// <summary>Test an ALine (0-basiert, TDUnitXUnit.TestAt); False ohne.</summary>
    class function SelectAt(const AUnit: TDUnitXUnit; ALine: Integer; out ASelection: TAtlasTestSelection): Boolean;
      static;
    /// <summary>Test zum vollen Namen Unit.Fixture.Methode[.Fall] bzw. Fixture.Methode (Willkommensseite #763,
    /// erneut ausführen); False, wenn es ihn in AUnit nicht gibt.</summary>
    class function SelectByName(const AUnit: TDUnitXUnit; const AFullName: string;
      out ASelection: TAtlasTestSelection): Boolean; static;
    /// <summary>Befehlszeile in Argumente zerlegen wie Windows (Leerraum trennt, Anführungszeichen schützen);
    /// die Argumente bleiben roh, mit ihren Anführungszeichen.</summary>
    class function SplitArguments(const AText: string): TArray<string>; static;
    /// <summary>Name einer DUnitX-Option klein, ohne -, -- bzw. / und ohne Wert („--RUN:x“ → „run“); '' für
    /// Argumente ohne Optionszeichen.</summary>
    class function OptionName(const AArgument: string): string; static;
    /// <summary>Startparameter für den Lauf: AExisting ohne störende Optionen, dann --run:ANames,
    /// --exitbehavior:Continue und, wenn AXmlFile nicht leer ist, --xmlfile:AXmlFile.</summary>
    class function Parameters(const AExisting: string; const ANames: TArray<string>;
      const AXmlFile: string): string; static;
    /// <summary>„Test debuggen“ (Befehl, Kontextmenü, Marke der Code Lens) verfügbar: Atlas an, Tests ausführen
    /// (TestRun), Test debuggen (TestDebug) und codeLens.tests (#585: aus = wie ohne die Funktion).</summary>
    class function DebugWanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>„Test ausführen“ am Cursor verfügbar: Atlas an, Tests ausführen (TestRun) und codeLens.tests.</summary>
    class function RunWanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Code Lens an Tests: Atlas an, codeLens.tests und TestRun; ohne sie verhält sich Atlas wie ohne
    /// Lens (#585, gemeinsamer Schlüssel mit #69).</summary>
    class function LensWanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Marke „Debuggen“ neben „Test ausführen“: LensWanted und DebugWanted.</summary>
    class function LensDebugWanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Einmaligen Haltepunkt setzen: debug.testBreakAtStart an (oder BreakForced, #2403) und die Zeile
    /// bekannt.</summary>
    class function BreakWanted(const ASettings: TAtlasTestingValues; const ASelection: TAtlasTestSelection): Boolean;
      static;
    /// <summary>Schritt nach dem Build: mit AError abgelehnt, sonst nach ASucceeded weiter oder fehlgeschlagen.
    /// </summary>
    class function BuildStep(ASucceeded: Boolean; const AError: string): TAtlasTestBuildStep; static;
    /// <summary>Takt nach „Start“: AProcesses Prozesse im Debugger, AReportExists der Bericht liegt schon vor,
    /// AElapsedMs seit „Start“.</summary>
    class function WaitStep(AProcesses: Integer; AReportExists: Boolean; AElapsedMs: UInt64): TAtlasTestDebugWait;
      static;
    /// <summary>Soll Atlas den Test im Debugger jetzt anhalten (#2397, „Mit Debugger erneut“)? Nach ALimitMs
    /// (0 = nie) Laufzeit, wenn der Prozess nicht schon hält (AStopped) und noch nicht angehalten wurde (APaused).
    /// </summary>
    class function PauseDue(ALimitMs, ARunningMs: UInt64; AStopped, APaused: Boolean): Boolean; static;
    /// <summary>Mögliche Unitnamen zum vollen Namen Unit.Fixture.Methode[.Fall]: der Text vor jedem Punkt, von
    /// hinten nach vorn (der Unitname kann Punkte enthalten).</summary>
    class function UnitNamesOf(const AFullName: string): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.CommandLine,
  Atlas.Text.DUnitX.CommandLine;

const
  /// <summary>Optionen von DUnitX (lang und kurz), die Atlas beim Debuggen weglässt.</summary>
  cDroppedOptions: array[0..13] of string = ('run', 'r', 'runlist', 'rl', 'include', 'i', 'exclude', 'e',
    'xmlfile', 'xml', 'exitbehavior', 'exit', 'h', '?');

{ TAtlasTestSelection }

function TAtlasTestSelection.Caption: string;
begin
  Result := TDUnitXCommandLine.Caption(Fixture, Method, CaseName);
end;

{ TAtlasTestDebug }

class function TAtlasTestDebug.Selection(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
  ACaseIndex: Integer): TAtlasTestSelection;
var
  mTest: TDUnitXTest;
begin
  Result := Default(TAtlasTestSelection);
  Result.BreakLine := -1;
  if (AFixtureIndex < 0) or (AFixtureIndex > High(AUnit.Fixtures)) then
  begin
    Exit;
  end;
  Result.UnitName := AUnit.UnitName;
  Result.Fixture := AUnit.Fixtures[AFixtureIndex].Name;
  Result.Names := TDUnitXCommandLine.RunNames(AUnit, AFixtureIndex, ATestIndex, ACaseIndex);
  if (ATestIndex < 0) or (ATestIndex > High(AUnit.Fixtures[AFixtureIndex].Tests)) then
  begin
    Exit;
  end;
  mTest := AUnit.Fixtures[AFixtureIndex].Tests[ATestIndex];
  Result.Method := mTest.Method;
  if (ACaseIndex >= 0) and (ACaseIndex <= High(mTest.Cases)) and not mTest.Ignored then
  begin
    Result.CaseName := mTest.Cases[ACaseIndex];
  end;
  Result.BreakLine := mTest.BeginLine;
end;

class function TAtlasTestDebug.SelectAt(const AUnit: TDUnitXUnit; ALine: Integer;
  out ASelection: TAtlasTestSelection): Boolean;
var
  mFixtureIndex, mTestIndex, mCaseIndex: Integer;
begin
  ASelection := Default(TAtlasTestSelection);
  ASelection.BreakLine := -1;
  Result := AUnit.TestAt(ALine, mFixtureIndex, mTestIndex, mCaseIndex);
  if Result then
  begin
    ASelection := Selection(AUnit, mFixtureIndex, mTestIndex, mCaseIndex);
  end;
end;

/// <summary>Test oder Testfall namens AName in der Fixture AFixture; ACaseIndex -1 für den ganzen Test.</summary>
function FindTest(const AFixture: TDUnitXFixture; const AName: string; out ATestIndex, ACaseIndex: Integer): Boolean;
var
  mTest: TDUnitXTest;
  mTestIndex, mCaseIndex: Integer;
begin
  Result := True;
  for mTestIndex := 0 to High(AFixture.Tests) do
  begin
    mTest := AFixture.Tests[mTestIndex];
    ATestIndex := mTestIndex;
    ACaseIndex := -1;
    if SameText(AName, AFixture.Name + '.' + mTest.Method) then
    begin
      Exit;
    end;
    for mCaseIndex := 0 to High(mTest.Cases) do
    begin
      ACaseIndex := mCaseIndex;
      if SameText(TDUnitXCommandLine.CaseName('', AFixture.Name, mTest.Method, mTest.Cases[mCaseIndex]), AName) then
      begin
        Exit;
      end;
    end;
  end;
  ATestIndex := -1;
  ACaseIndex := -1;
  Result := False;
end;

class function TAtlasTestDebug.SelectByName(const AUnit: TDUnitXUnit; const AFullName: string;
  out ASelection: TAtlasTestSelection): Boolean;
var
  mFixtureIndex, mTestIndex, mCaseIndex: Integer;
  mName: string;
begin
  ASelection := Default(TAtlasTestSelection);
  ASelection.BreakLine := -1;
  mName := Trim(AFullName);
  // Der Unitname steht davor oder fehlt (Fixture.Methode).
  if (AUnit.UnitName <> '') and SameText(Copy(mName, 1, Length(AUnit.UnitName) + 1), AUnit.UnitName + '.') then
  begin
    mName := Copy(mName, Length(AUnit.UnitName) + 2, MaxInt);
  end;
  for mFixtureIndex := 0 to High(AUnit.Fixtures) do
  begin
    if SameText(mName, AUnit.Fixtures[mFixtureIndex].Name) then
    begin
      ASelection := Selection(AUnit, mFixtureIndex, -1, -1);
      Exit(True);
    end;
    if FindTest(AUnit.Fixtures[mFixtureIndex], mName, mTestIndex, mCaseIndex) then
    begin
      ASelection := Selection(AUnit, mFixtureIndex, mTestIndex, mCaseIndex);
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasTestDebug.SplitArguments(const AText: string): TArray<string>;
var
  mIndex, mStart: Integer;
  mQuoted: Boolean;
begin
  Result := nil;
  mQuoted := False;
  // Anfang des laufenden Arguments; 0 zwischen zwei Argumenten.
  mStart := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if not mQuoted and ((AText[mIndex] = ' ') or (AText[mIndex] = #9) or (AText[mIndex] = #13) or
      (AText[mIndex] = #10)) then
    begin
      if mStart > 0 then
      begin
        Result := Result + [Copy(AText, mStart, mIndex - mStart)];
      end;
      mStart := 0;
      Continue;
    end;
    if AText[mIndex] = '"' then
    begin
      mQuoted := not mQuoted;
    end;
    if mStart = 0 then
    begin
      mStart := mIndex;
    end;
  end;
  if mStart > 0 then
  begin
    Result := Result + [Copy(AText, mStart, MaxInt)];
  end;
end;

class function TAtlasTestDebug.OptionName(const AArgument: string): string;
var
  mText: string;
  mColon: Integer;
begin
  Result := '';
  mText := StringReplace(AArgument, '"', '', [rfReplaceAll]);
  if Copy(mText, 1, 2) = '--' then
  begin
    Delete(mText, 1, 2);
  end
  else if (Copy(mText, 1, 1) = '-') or (Copy(mText, 1, 1) = '/') then
  begin
    Delete(mText, 1, 1);
  end
  else
  begin
    Exit;
  end;
  mColon := Pos(':', mText);
  if mColon > 0 then
  begin
    mText := Copy(mText, 1, mColon - 1);
  end;
  Result := LowerCase(mText);
end;

/// <summary>Bisherige Argumente ohne die Optionen, die der Testlauf selbst setzt.</summary>
function KeptArguments(const AExisting: string): TArray<string>;
var
  mArgument, mName, mDropped: string;
  mDrop: Boolean;
begin
  Result := nil;
  for mArgument in TAtlasTestDebug.SplitArguments(AExisting) do
  begin
    mName := TAtlasTestDebug.OptionName(mArgument);
    mDrop := False;
    for mDropped in cDroppedOptions do
    begin
      if mName = mDropped then
      begin
        mDrop := True;
      end;
    end;
    if not mDrop then
    begin
      Result := Result + [mArgument];
    end;
  end;
end;

/// <summary>Nicht leere Namen, mit Komma verbunden.</summary>
function JoinedNames(const ANames: TArray<string>): string;
var
  mName: string;
begin
  Result := '';
  for mName in ANames do
  begin
    if mName = '' then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mName;
  end;
end;

class function TAtlasTestDebug.Parameters(const AExisting: string; const ANames: TArray<string>;
  const AXmlFile: string): string;
var
  mParts: TArray<string>;
  mRun: string;
begin
  mParts := KeptArguments(AExisting);
  mRun := JoinedNames(ANames);
  if mRun <> '' then
  begin
    mParts := mParts + [TTextCommandLine.QuoteForParamStr('--run:' + mRun)];
  end;
  mParts := mParts + ['--exitbehavior:Continue'];
  if AXmlFile <> '' then
  begin
    mParts := mParts + [TTextCommandLine.QuoteForParamStr('--xmlfile:' + AXmlFile)];
  end;
  Result := string.Join(' ', mParts);
end;

class function TAtlasTestDebug.DebugWanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := RunWanted(ASettings) and TAtlasTestingSettings.From(ASettings).TestDebug;
end;

class function TAtlasTestDebug.RunWanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and ASettings.TestRun and TAtlasTestingSettings.From(ASettings).CodeLensTests;
end;

class function TAtlasTestDebug.LensWanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and TAtlasTestingSettings.From(ASettings).CodeLensTests and ASettings.TestRun;
end;

class function TAtlasTestDebug.LensDebugWanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := LensWanted(ASettings) and DebugWanted(ASettings);
end;

class function TAtlasTestDebug.BreakWanted(const ASettings: TAtlasTestingValues;
  const ASelection: TAtlasTestSelection): Boolean;
begin
  Result := (ASettings.TestBreakAtStart or ASelection.BreakForced) and (ASelection.Method <> '') and
    (ASelection.BreakLine >= 0);
end;

class function TAtlasTestDebug.BuildStep(ASucceeded: Boolean; const AError: string): TAtlasTestBuildStep;
begin
  if AError <> '' then
  begin
    Result := TAtlasTestBuildStep.Refused;
  end
  else if not ASucceeded then
  begin
    Result := TAtlasTestBuildStep.Failed;
  end
  else
  begin
    Result := TAtlasTestBuildStep.Go;
  end;
end;

class function TAtlasTestDebug.WaitStep(AProcesses: Integer; AReportExists: Boolean;
  AElapsedMs: UInt64): TAtlasTestDebugWait;
begin
  if AProcesses > 0 then
  begin
    Result := TAtlasTestDebugWait.Running;
  end
  // Schneller als ein Takt gelaufen: der Bericht ist schon da.
  else if AReportExists then
  begin
    Result := TAtlasTestDebugWait.Finished;
  end
  else if AElapsedMs > cStartTimeoutMs then
  begin
    Result := TAtlasTestDebugWait.TimedOut;
  end
  else
  begin
    Result := TAtlasTestDebugWait.Wait;
  end;
end;

class function TAtlasTestDebug.PauseDue(ALimitMs, ARunningMs: UInt64; AStopped, APaused: Boolean): Boolean;
begin
  Result := (ALimitMs > 0) and (ARunningMs >= ALimitMs) and not AStopped and not APaused;
end;

class function TAtlasTestDebug.UnitNamesOf(const AFullName: string): TArray<string>;
var
  mName: string;
  mIndex: Integer;
begin
  Result := nil;
  mName := Trim(AFullName);
  for mIndex := Length(mName) downto 1 do
  begin
    if mName[mIndex] = '.' then
    begin
      Result := Result + [Copy(mName, 1, mIndex - 1)];
    end;
  end;
end;

end.
