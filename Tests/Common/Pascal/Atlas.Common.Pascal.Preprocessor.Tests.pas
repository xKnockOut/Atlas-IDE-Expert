unit Atlas.Common.Pascal.Preprocessor.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPascalPreprocessorTests = class
  public
    [Test]
    procedure KeepsCodeWithoutDirectives;
    /// <summary>#3133: Konstanten der Datei vor dem $IF entscheiden die Bedingung.</summary>
    [Test]
    procedure FileConstantsDecideIf;
    /// <summary>#3133: SizeOf einer Aufzählung der Datei aus Anzahl der Werte und {$Z}.</summary>
    [Test]
    procedure EnumSizeDecidesIf;
    [Test]
    procedure HandlesIfdefElse;
    [Test]
    procedure HandlesNestedConditions;
    [Test]
    procedure DefineAndUndefChangeSymbols;
    [Test]
    procedure DefinesInInactiveBranchAreIgnored;
    [Test]
    procedure EvaluatesIfExpressions;
    [Test]
    procedure HandlesElseIfChains;
    [Test]
    procedure ReportsInvalidExpression;
    [Test]
    procedure ReportsMissingEndif;
    [Test]
    procedure ReportsUnexpectedEndif;
    [Test]
    procedure CollectsInactiveRanges;
    [Test]
    procedure IncludesFilesWithOwnPositions;
    [Test]
    procedure ReportsMissingAndRecursiveIncludes;
    [Test]
    procedure TreatsIoSwitchNotAsInclude;
    [Test]
    procedure KeepsOtherDirectives;
    [Test]
    procedure PredefinesPlatformSymbols;
    /// <summary>#1380: Plattform zu den Symbolen; ParseActive legt sie am Baum ab.</summary>
    [Test]
    procedure PlatformFromSymbols;
    [Test]
    procedure MapsBdsToCompilerVersion;
    [Test]
    procedure CompilerVersionFollowsVerDefine;
    /// <summary>#102: wirksame $DEFINE/$UNDEF mit Stelle, aus Include-Dateien an der $I-Direktive.</summary>
    [Test]
    procedure RecordsDefineSites;
    /// <summary>#847: SizeOf, High, Low und Ord nach Zielplattform, mit Teilwerten für den Hover.</summary>
    [Test]
    procedure EvaluatesSizeOfHighLowOrd;
    /// <summary>#847: RTLVersion111 usw. aus der Compilerversion, auch in Declared.</summary>
    [Test]
    procedure EvaluatesRtlVersionConstants;
    /// <summary>#847: Unbekannte Werte gelten als aktiv, das $ELSE dazu ebenfalls; kein Befund.</summary>
    [Test]
    procedure UnknownValuesKeepBothBranchesActive;
    /// <summary>#847: Declared fragt Options.Declared; ohne Rückruf ist die Antwort unbekannt.</summary>
    [Test]
    procedure DeclaredAsksIndex;
    /// <summary>SourceFor: ohne Quelle die Vordefinitionen, sonst die Antwort der Quelle samt Declared; SourceOptions
    /// und EditorOptions geben Declared weiter.</summary>
    [Test]
    procedure SourceForCarriesDeclared;
    /// <summary>#847: $IFOPT folgt den Schaltern der .dproj und lokalen Schaltern davor.</summary>
    [Test]
    procedure IfoptFollowsProjectAndLocalSwitches;
    /// <summary>#847: $PUSHOPT/$POPOPT sichern und stellen den Schalterstand wieder her.</summary>
    [Test]
    procedure PushOptRestoresSwitches;
    /// <summary>#847: Schalter aus den Eigenschaften der .dproj.</summary>
    [Test]
    procedure MapsProjectPropertiesToSwitches;
    /// <summary>#847: Jede ausgewertete Bedingung steht mit Wert und Teilwerten in Checks.</summary>
    [Test]
    procedure RecordsConditionChecks;
    [Test]
    procedure SourceOptionsCarryFileDefinesAndIncludes;
    /// <summary>Quelle je Datei: aus der Funktion, ohne Funktion die Vorgabe.</summary>
    [Test]
    procedure SourceForFileAsksFunctionOrDefaults;
    /// <summary>Die Bedingung des $ELSE-Zweigs verneint den ganzen Ausdruck, nicht nur seinen ersten Teil
    /// (#4609).</summary>
    [Test]
    procedure ElseNegatesWholeCondition;
    /// <summary>Zahlen mit Ziffertrennern und über 32 Bit in $IF (#4631).</summary>
    [Test]
    procedure SeparatedAndLargeNumbers;
    /// <summary>Meldungen zu $ELSE, $ENDIF und $POPOPT ohne Gegenstück in der Sprache von Atlas (#4631).</summary>
    [Test]
    procedure IssuesInEnglish;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.Preprocessor.Run,
  Atlas.Common.Pascal.Preprocessor.Shared,
  Atlas.Common.Localization.Texts;

function Options(const ADefines: array of string): TPreprocessorOptions;
var
  I: Integer;
begin
  Result := TPreprocessorOptions.Default;
  SetLength(Result.Defines, Length(ADefines));
  for I := 0 to High(ADefines) do
  begin
    Result.Defines[I] := ADefines[I];
  end;
  Result.CompilerVersion := 37.0;
  Result.RTLVersion := 37.0;
  Result.FileName := 'Main.pas';
end;

function Words(const AResult: TPreprocessorResult): string;
var
  mToken: TPascalToken;
begin
  Result := '';
  for mToken in AResult.Tokens do
  begin
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + mToken.Text;
  end;
end;

/// <summary>Wie Words, ohne die übrigen Direktiven (Schalter bleiben als Token erhalten).</summary>
function Code(const AResult: TPreprocessorResult): string;
var
  mToken: TPascalToken;
begin
  Result := '';
  for mToken in AResult.Tokens do
  begin
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      if Result <> '' then
      begin
        Result := Result + ' ';
      end;
      Result := Result + mToken.Text;
    end;
  end;
end;

function Run(const AText: string; const ADefines: array of string): TPreprocessorResult;
begin
  Result := TPascalPreprocessor.Process(AText, Options(ADefines));
end;

{ TPascalPreprocessorTests }

procedure TPascalPreprocessorTests.KeepsCodeWithoutDirectives;
var
  R: TPreprocessorResult;
begin
  R := Run('a b c', []);
  Assert.AreEqual('a b c', Words(R));
  Assert.AreEqual<NativeInt>(0, Length(R.Issues));
  Assert.AreEqual<NativeInt>(0, Length(R.InactiveRanges));
  Assert.AreEqual('Main.pas', R.Files[0]);
end;

procedure TPascalPreprocessorTests.HandlesIfdefElse;
begin
  Assert.AreEqual('a x c', Words(Run('a {$IFDEF DEBUG} x {$ELSE} y {$ENDIF} c', ['debug'])));
  Assert.AreEqual('a y c', Words(Run('a {$IFDEF DEBUG} x {$ELSE} y {$ENDIF} c', [])));
  Assert.AreEqual('a y c', Words(Run('a {$IFNDEF DEBUG} x {$ELSE} y {$ENDIF} c', ['DEBUG'])));
  Assert.AreEqual('a x c', Words(Run('a (*$IFDEF DEBUG*) x (*$ENDIF*) c', ['DEBUG'])));
end;

procedure TPascalPreprocessorTests.HandlesNestedConditions;
const
  cSource = '{$IFDEF A} a {$IFDEF B} b {$ELSE} nb {$ENDIF} {$ELSE} na {$IFDEF B} b2 {$ENDIF} {$ENDIF}';
begin
  Assert.AreEqual('a b', Words(Run(cSource, ['A', 'B'])));
  Assert.AreEqual('a nb', Words(Run(cSource, ['A'])));
  Assert.AreEqual('na b2', Words(Run(cSource, ['B'])));
  Assert.AreEqual('na', Words(Run(cSource, [])));
end;

procedure TPascalPreprocessorTests.DefineAndUndefChangeSymbols;
var
  R: TPreprocessorResult;
begin
  R := Run('{$DEFINE X} {$IFDEF X} x {$ENDIF} {$UNDEF X} {$IFDEF X} y {$ENDIF}', []);
  Assert.AreEqual('x', Words(R));
  Assert.AreEqual<NativeInt>(0, Length(R.Defines));
  R := Run('{$DEFINE Zwei}', ['EINS']);
  Assert.AreEqual<NativeInt>(2, Length(R.Defines));
  Assert.AreEqual('EINS', R.Defines[0]);
  Assert.AreEqual('ZWEI', R.Defines[1]);
end;

procedure TPascalPreprocessorTests.DefinesInInactiveBranchAreIgnored;
begin
  Assert.AreEqual('', Words(Run('{$IFDEF NIE} {$DEFINE X} {$ENDIF} {$IFDEF X} x {$ENDIF}', [])));
end;

procedure TPascalPreprocessorTests.EvaluatesIfExpressions;
var
  mOpts: TPreprocessorOptions;
  mError: string;
begin
  mOpts := Options([]);
  mOpts.Constants := [TPair<string, Double>.Create('MeineKonstante', 3)];
  Assert.IsTrue(TPascalPreprocessor.Evaluate('CompilerVersion >= 37.0', mOpts, [], mError));
  Assert.IsFalse(TPascalPreprocessor.Evaluate('CompilerVersion < 36', mOpts, [], mError));
  Assert.IsTrue(TPascalPreprocessor.Evaluate('Defined(MSWINDOWS) and not Defined(LINUX)', mOpts, ['MSWINDOWS'], mError));
  Assert.IsTrue(TPascalPreprocessor.Evaluate('Defined(A) or (RTLVersion > 30)', mOpts, [], mError));
  Assert.IsTrue(TPascalPreprocessor.Evaluate('MeineKonstante * 2 = 6', mOpts, [], mError));
  // Unbekannt gilt als aktiv (#847).
  Assert.IsTrue(TPascalPreprocessor.Evaluate('Declared(TFoo)', mOpts, [], mError));
  Assert.AreEqual('', mError);
  Assert.AreEqual('ok', Words(TPascalPreprocessor.Process('{$IF CompilerVersion > 30} ok {$IFEND}', mOpts)));
end;

procedure TPascalPreprocessorTests.HandlesElseIfChains;
const
  cSource = '{$IF Defined(A)} a {$ELSEIF Defined(B)} b {$ELSEIF Defined(C)} c {$ELSE} n {$ENDIF}';
begin
  Assert.AreEqual('a', Words(Run(cSource, ['A', 'B'])));
  Assert.AreEqual('b', Words(Run(cSource, ['B', 'C'])));
  Assert.AreEqual('c', Words(Run(cSource, ['C'])));
  Assert.AreEqual('n', Words(Run(cSource, [])));
end;

procedure TPascalPreprocessorTests.ReportsInvalidExpression;
var
  R: TPreprocessorResult;
begin
  R := Run('{$IF Unbekannt(1) > 1} x {$ELSE} y {$ENDIF}', []);
  Assert.AreEqual('y', Words(R));
  Assert.AreEqual<NativeInt>(1, Length(R.Issues));
  Assert.Contains(R.Issues[0].Message, 'Unbekannt');
  Assert.AreEqual(0, R.Issues[0].Range.StartPos.Character);
end;

procedure TPascalPreprocessorTests.ReportsMissingEndif;
var
  R: TPreprocessorResult;
begin
  R := Run('a'#10'{$IFDEF X} b', []);
  Assert.AreEqual('a', Words(R));
  Assert.AreEqual<NativeInt>(1, Length(R.Issues));
  Assert.AreEqual(1, R.Issues[0].Range.StartPos.Line);
end;

procedure TPascalPreprocessorTests.ReportsUnexpectedEndif;
var
  R: TPreprocessorResult;
begin
  R := Run('a {$ENDIF} {$ELSE} b', []);
  Assert.AreEqual('a b', Words(R));
  Assert.AreEqual<NativeInt>(2, Length(R.Issues));
end;

procedure TPascalPreprocessorTests.CollectsInactiveRanges;
var
  R: TPreprocessorResult;
begin
  // Zeile 0: {$IFDEF X}, Zeilen 1-2 inaktiv, Zeile 3: {$ENDIF}
  R := Run('{$IFDEF X}'#10'a'#10'b'#10'{$ENDIF}'#10'c', []);
  Assert.AreEqual('c', Words(R));
  Assert.AreEqual<NativeInt>(1, Length(R.InactiveRanges));
  Assert.AreEqual(0, R.InactiveRanges[0].Range.StartPos.Line);
  Assert.AreEqual(10, R.InactiveRanges[0].Range.StartPos.Character);
  Assert.AreEqual(3, R.InactiveRanges[0].Range.EndPos.Line);
  Assert.AreEqual(0, R.InactiveRanges[0].Range.EndPos.Character);
end;

function ResolveTestInclude(const AName, AFromFile: string; out AFileName, AText: string): Boolean;
begin
  Result := True;
  AFileName := LowerCase(AName);
  if SameText(AName, 'defs.inc') then
  begin
    AText := '{$DEFINE AUS_INC}'#10'  inc1';
  end
  else if SameText(AName, 'self.inc') then
  begin
    AText := '{$I self.inc}';
  end
  else
  begin
    Result := False;
  end;
end;

procedure TPascalPreprocessorTests.IncludesFilesWithOwnPositions;
var
  mOpts: TPreprocessorOptions;
  R: TPreprocessorResult;
begin
  mOpts := Options([]);
  mOpts.ResolveInclude := ResolveTestInclude;
  R := TPascalPreprocessor.Process('a {$I ''defs.inc''} {$IFDEF AUS_INC} b {$ENDIF}', mOpts);
  Assert.AreEqual('a inc1 b', Words(R));
  Assert.AreEqual<NativeInt>(2, Length(R.Files));
  Assert.AreEqual('defs.inc', R.Files[1]);
  Assert.AreEqual(0, R.FileIndexes[0]);
  Assert.AreEqual(1, R.FileIndexes[1]);
  Assert.AreEqual(0, R.FileIndexes[2]);
  // inc1 steht in Zeile 1, Spalte 2 der Include-Datei.
  Assert.AreEqual(1, R.Tokens[1].StartPos.Line);
  Assert.AreEqual(2, R.Tokens[1].StartPos.Character);
end;

procedure TPascalPreprocessorTests.ReportsMissingAndRecursiveIncludes;
var
  mOpts: TPreprocessorOptions;
  R: TPreprocessorResult;
begin
  mOpts := Options([]);
  mOpts.ResolveInclude := ResolveTestInclude;
  R := TPascalPreprocessor.Process('{$INCLUDE fehlt.inc} {$I self.inc}', mOpts);
  Assert.AreEqual<NativeInt>(2, Length(R.Issues));
  Assert.Contains(R.Issues[0].Message, 'fehlt.inc');
  Assert.AreEqual(1, R.Issues[1].FileIndex);
end;

procedure TPascalPreprocessorTests.TreatsIoSwitchNotAsInclude;
var
  R: TPreprocessorResult;
begin
  R := Run('{$I-} a {$I+}', []);
  Assert.AreEqual<NativeInt>(0, Length(R.Issues));
  Assert.AreEqual('{$I-} a {$I+}', Words(R));
end;

procedure TPascalPreprocessorTests.KeepsOtherDirectives;
begin
  Assert.AreEqual('{$R *.res} a', Words(Run('{$R *.res} a {$IFDEF X} {$R x.res} {$ENDIF}', [])));
end;

procedure TPascalPreprocessorTests.PredefinesPlatformSymbols;
var
  mSymbols: TArray<string>;

  function Has(const AName: string): Boolean;
  var
    S: string;
  begin
    Result := False;
    for S in mSymbols do
    begin
      if S = AName then
      begin
        Exit(True);
      end;
    end;
  end;

begin
  mSymbols := TPascalPreprocessor.PredefinedSymbols('Win64', 37.0);
  Assert.IsTrue(Has('MSWINDOWS'));
  Assert.IsTrue(Has('WIN64'));
  Assert.IsTrue(Has('CPUX64'));
  Assert.IsTrue(Has('VER370'));
  Assert.IsFalse(Has('WIN32'));
  mSymbols := TPascalPreprocessor.PredefinedSymbols('Linux64', 37.0);
  Assert.IsTrue(Has('LINUX'));
  Assert.IsTrue(Has('POSIX'));
  Assert.IsFalse(Has('MSWINDOWS'));
end;

procedure TPascalPreprocessorTests.PlatformFromSymbols;
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual('Win64', TPascalPreprocessor.PlatformOf(TPascalPreprocessor.PredefinedSymbols('Win64', 37.0)));
  Assert.AreEqual('Win32', TPascalPreprocessor.PlatformOf(TPascalPreprocessor.PredefinedSymbols('Win32', 36.0)));
  Assert.AreEqual('Linux64', TPascalPreprocessor.PlatformOf(TPascalPreprocessor.PredefinedSymbols('Linux64', 37.0)));
  Assert.AreEqual('Win32', TPascalPreprocessor.PlatformOf(TArray<string>.Create('debug', 'win32')));
  Assert.AreEqual('', TPascalPreprocessor.PlatformOf(TArray<string>.Create('DEBUG')));
  // Ohne Symbole liest der Editor für Win32; Parse ohne Präprozessor kennt keine Plattform.
  mTree := TPascalParser.ParseActive('unit A;'#10'interface'#10'implementation'#10'end.', nil);
  try
    Assert.AreEqual('Win32', mTree.Platform);
  finally
    mTree.Free;
  end;
  mTree := TPascalParser.ParseActive('unit A;'#10'interface'#10'{$IFDEF X}{$ENDIF}'#10'implementation'#10'end.',
    TPascalPreprocessor.PredefinedSymbols('Win64', 37.0));
  try
    Assert.AreEqual('Win64', mTree.Platform);
  finally
    mTree.Free;
  end;
  mTree := TPascalParser.Parse('unit A;'#10'interface'#10'implementation'#10'end.');
  try
    Assert.AreEqual('', mTree.Platform);
  finally
    mTree.Free;
  end;
end;

procedure TPascalPreprocessorTests.MapsBdsToCompilerVersion;
begin
  // Delphi 12 hat BDS 23.0, aber Compilerversion 36.0 (VER360); ab Delphi 13 sind beide 37.0.
  Assert.AreEqual(36.0, TPascalPreprocessor.CompilerVersionOfBds(23.0), 0.001);
  Assert.AreEqual(35.0, TPascalPreprocessor.CompilerVersionOfBds(22.0), 0.001);
  Assert.AreEqual(37.0, TPascalPreprocessor.CompilerVersionOfBds(37.0), 0.001);
  Assert.AreEqual(0.0, TPascalPreprocessor.CompilerVersionOfBds(0), 0.001);
end;

procedure TPascalPreprocessorTests.CompilerVersionFollowsVerDefine;

  function Branch(const ADefine: string; const AName: string): string; overload;
  var
    mOpts: TPreprocessorOptions;
  begin
    // Ohne ausdrückliche CompilerVersion, wie im Server.
    mOpts := TPreprocessorOptions.Default;
    mOpts.Defines := [ADefine];
    Result := Words(TPascalPreprocessor.Process('{$IF ' + AName + ' >= 36} neu {$ELSE} alt {$IFEND}', mOpts));
  end;

function Branch(const ADefine: string): string; overload;
begin
  Result := Branch(ADefine, 'CompilerVersion');
end;

begin
  Assert.AreEqual(36.0, TPascalPreprocessor.CompilerVersionFromDefines(['DEBUG', 'VER360']), 0.001);
  Assert.AreEqual(0.0, TPascalPreprocessor.CompilerVersionFromDefines(['VERBOSE']), 0.001);
  Assert.AreEqual('neu', Branch('VER360'));
  Assert.AreEqual('neu', Branch('VER360', 'RTLVersion'));
  Assert.AreEqual('alt', Branch('VER350'));
end;

procedure TPascalPreprocessorTests.RecordsDefineSites;
var
  mOpts: TPreprocessorOptions;
  R: TPreprocessorResult;
begin
  mOpts := Options([]);
  mOpts.ResolveInclude := ResolveTestInclude;
  R := TPascalPreprocessor.Process('{$DEFINE A}'#10'{$IFDEF NIE}{$DEFINE B}{$ENDIF}'#10'  {$I defs.inc}'#10 +
    '{$UNDEF a}', mOpts);
  // B liegt im inaktiven Zweig und zählt nicht.
  Assert.AreEqual(3, Integer(Length(R.DefineSites)));
  Assert.AreEqual('A', R.DefineSites[0].Name);
  Assert.AreEqual(0, R.DefineSites[0].FileIndex);
  Assert.IsFalse(R.DefineSites[0].Undefine);
  // Aus defs.inc: Stelle in der Include-Datei, RootPos an der $I-Direktive.
  Assert.AreEqual('AUS_INC', R.DefineSites[1].Name);
  Assert.AreEqual(1, R.DefineSites[1].FileIndex);
  Assert.AreEqual(0, R.DefineSites[1].Range.StartPos.Line);
  Assert.AreEqual(2, R.DefineSites[1].RootPos.Line);
  Assert.AreEqual(2, R.DefineSites[1].RootPos.Character);
  Assert.AreEqual('A', R.DefineSites[2].Name);
  Assert.IsTrue(R.DefineSites[2].Undefine);
  Assert.AreEqual(3, R.DefineSites[2].RootPos.Line);
end;

function Part(const AParts: TArray<TConditionPart>; const AText: string): TConditionPart;
var
  mItem: TConditionPart;
begin
  for mItem in AParts do
  begin
    if mItem.Text = AText then
    begin
      Exit(mItem);
    end;
  end;
  Result.Text := '';
  Result.Value := '';
  Result.Origin := '';
end;

procedure TPascalPreprocessorTests.EvaluatesSizeOfHighLowOrd;
var
  mOpts: TPreprocessorOptions;
  mParts: TArray<TConditionPart>;
  mError: string;
  mWin64, mWin32: TArray<string>;
begin
  mOpts := Options([]);
  mWin64 := ['MSWINDOWS', 'WIN64', 'CPU64BITS', 'CPUX64'];
  mWin32 := ['MSWINDOWS', 'WIN32', 'CPU32BITS', 'CPUX86'];
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('SizeOf(Pointer) = 8', mOpts, mWin64, mParts, mError));
  Assert.AreEqual('8', Part(mParts, 'SizeOf(Pointer)').Value);
  Assert.AreEqual('Zielplattform Win64', Part(mParts, 'SizeOf(Pointer)').Origin);
  Assert.AreEqual<TConditionValue>(TConditionValue.No,
    TPascalPreprocessor.Explain('SizeOf(Pointer) = 8', mOpts, mWin32, mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('SizeOf(Integer) = 4', mOpts, mWin32, mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('High(NativeInt) > High(Integer)', mOpts, mWin64, mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.No,
    TPascalPreprocessor.Explain('High(NativeInt) > High(Integer)', mOpts, mWin32, mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('Low(Integer) < 0', mOpts, mWin32, mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('High(Byte) = 255', mOpts, [], mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('Ord(''A'') = 65', mOpts, [], mParts, mError));
  // Ohne Plattform ist die Zeigergröße unbekannt.
  Assert.AreEqual<TConditionValue>(TConditionValue.Unknown,
    TPascalPreprocessor.Explain('SizeOf(Pointer) = 8', mOpts, [], mParts, mError));
  Assert.AreEqual('', mError);
  Assert.AreEqual('a', Words(Run('{$IF SizeOf(Pointer) = 8} a {$ELSE} b {$ENDIF}', ['WIN64', 'CPU64BITS'])));
end;

procedure TPascalPreprocessorTests.EvaluatesRtlVersionConstants;
var
  mOpts: TPreprocessorOptions;
  mParts: TArray<TConditionPart>;
  mError: string;
begin
  mOpts := Options([]);
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('RTLVersion111', mOpts, [], mParts, mError));
  Assert.AreEqual('wahr', Part(mParts, 'RTLVersion111').Value);
  Assert.AreEqual('Delphi 13', Part(mParts, 'RTLVersion111').Origin);
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('Declared(RTLVersion111)', mOpts, [], mParts, mError));
  Assert.AreEqual('wahr', Part(mParts, 'Declared(RTLVersion111)').Value);
  mOpts.CompilerVersion := 34;
  Assert.AreEqual<TConditionValue>(TConditionValue.No,
    TPascalPreprocessor.Explain('RTLVersion111', mOpts, [], mParts, mError));
  mOpts.CompilerVersion := 36;
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('RTLVersion122', mOpts, [], mParts, mError));
  Assert.AreEqual<TConditionValue>(TConditionValue.No,
    TPascalPreprocessor.Explain('RTLVersion131', mOpts, [], mParts, mError));
  Assert.AreEqual('Delphi 12', TPascalPreprocessor.ProductName(36));
  Assert.AreEqual('', mError);
end;

procedure TPascalPreprocessorTests.UnknownValuesKeepBothBranchesActive;
var
  R: TPreprocessorResult;
  mOpts: TPreprocessorOptions;
  mParts: TArray<TConditionPart>;
  mError: string;
begin
  R := Run('{$IF Declared(Unbekannt)} a {$ELSE} b {$ENDIF}', []);
  Assert.AreEqual('a b', Words(R));
  Assert.AreEqual<NativeInt>(0, Length(R.Issues));
  Assert.AreEqual<NativeInt>(0, Length(R.InactiveRanges));
  R := Run('{$IF MeineKonstante > 2} a {$ELSE} b {$ENDIF}', []);
  Assert.AreEqual('a b', Words(R));
  Assert.AreEqual<NativeInt>(0, Length(R.Issues));
  // Ein bekannter Teil entscheidet trotzdem: falsch und unbekannt = falsch.
  Assert.AreEqual('b', Words(Run('{$IF Defined(NIE) and (MeineKonstante > 2)} a {$ELSE} b {$ENDIF}', [])));
  Assert.AreEqual('a', Words(Run('{$IF Defined(X) or (MeineKonstante > 2)} a {$ELSE} b {$ENDIF}', ['X'])));
  // $ELSEIF nach einem unbekannten Zweig bleibt ebenfalls aktiv.
  Assert.AreEqual('a b', Words(Run('{$IF MeineKonstante > 2} a {$ELSEIF Defined(X)} b {$ELSE} c {$ENDIF}', ['X'])));
  Assert.AreEqual('a c', Words(Run('{$IF MeineKonstante > 2} a {$ELSEIF Defined(X)} b {$ELSE} c {$ENDIF}', [])));
  mOpts := Options([]);
  Assert.AreEqual<TConditionValue>(TConditionValue.Unknown,
    TPascalPreprocessor.Explain('Declared(Unbekannt)', mOpts, [], mParts, mError));
  Assert.AreEqual('unbekannt', Part(mParts, 'Declared(Unbekannt)').Value);
  Assert.AreEqual<TConditionValue>(TConditionValue.Unknown,
    TPascalPreprocessor.Explain('MeineKonstante > 2', mOpts, [], mParts, mError));
  Assert.AreEqual('Konstante aus dem Code', Part(mParts, 'MeineKonstante').Origin);
end;

/// <summary>Declared, das nur TFoo kennt.</summary>
function OnlyFoo: TDeclaredFunc;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'TFoo');
    end;
end;

procedure TPascalPreprocessorTests.SourceForCarriesDeclared;
const
  cText = '{$IF not Declared(TFoo)} a {$ELSE} b {$ENDIF}';
var
  mSource: TPascalSource;
  mSourceOf: TPascalSourceFunc;
begin
  mSourceOf :=
    function(const AFileName: string): TPascalSource
    begin
      Result := TPascalSource.Create(AFileName, ['X'], nil);
      Result.Declared := OnlyFoo();
    end;
  mSource := TPascalPreprocessor.SourceFor(nil, 'A.pas');
  Assert.IsFalse(Assigned(mSource.Declared));
  Assert.AreEqual(Integer(Length(TPascalSource.Default.Defines)), Integer(Length(mSource.Defines)));
  // Ohne Declared ist die Bedingung unbekannt, beide Zweige bleiben aktiv.
  Assert.AreEqual('a b', Words(TPascalPreprocessor.Process(cText, TPascalPreprocessor.SourceOptions(mSource))));
  mSource := TPascalPreprocessor.SourceFor(mSourceOf, 'A.pas');
  Assert.AreEqual('A.pas', mSource.FileName);
  Assert.AreEqual('X', string.Join(',', mSource.Defines));
  Assert.AreEqual('b', Words(TPascalPreprocessor.Process(cText, TPascalPreprocessor.SourceOptions(mSource))));
  Assert.AreEqual('b', Words(TPascalPreprocessor.Process(cText, TPascalPreprocessor.EditorOptions(nil, OnlyFoo()))));
end;

procedure TPascalPreprocessorTests.DeclaredAsksIndex;
var
  mOpts: TPreprocessorOptions;
  mParts: TArray<TConditionPart>;
  mError: string;
  mProvider: TDeclaredFunc;
begin
  mOpts := Options([]);
  mProvider := OnlyFoo();
  Assert.AreEqual<TConditionValue>(TConditionValue.Unknown,
    TPascalPreprocessor.Explain('Declared(TFoo)', mOpts, [], mParts, mError));
  mOpts.Declared := mProvider;
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes,
    TPascalPreprocessor.Explain('Declared(TFoo)', mOpts, [], mParts, mError));
end;

procedure TPascalPreprocessorTests.IfoptFollowsProjectAndLocalSwitches;
const
  cSource = '{$IFOPT R+} a {$ELSE} b {$ENDIF}';
var
  R: TPreprocessorResult;
begin
  R := Run(cSource, ['$R+']);
  Assert.AreEqual('a', Code(R));
  Assert.AreEqual<NativeInt>(1, Length(R.Checks));
  Assert.AreEqual('IFOPT', R.Checks[0].Directive);
  Assert.AreEqual('R+', R.Checks[0].Parts[0].Value);
  Assert.AreEqual('DCC_RangeChecking', R.Checks[0].Parts[0].Origin);
  Assert.AreEqual('b', Code(Run(cSource, ['$R-'])));
  // Unbekannt: beide Zweige aktiv.
  Assert.AreEqual('a b', Code(Run(cSource, [])));
  // Schaltereinträge sind keine Symbole.
  Assert.AreEqual<NativeInt>(0, Length(Run(cSource, ['$R+']).Defines));
  R := Run('x'#10'{$R-}'#10 + cSource, ['$R+']);
  Assert.AreEqual('x b', Code(R));
  Assert.AreEqual('{$R-} in Zeile 2', R.Checks[0].Parts[0].Origin);
  Assert.AreEqual('a', Code(Run('{$R-,Q+} {$IFOPT Q+} a {$ENDIF} {$IFOPT R+} b {$ENDIF}', ['$R+'])));
  Assert.AreEqual('b', Code(Run('{$RANGECHECKS OFF} ' + cSource, ['$R+'])));
  // {$R Datei.res} ist kein Schalter.
  Assert.AreEqual('a', Code(Run('{$R *.res} ' + cSource, ['$R+'])));
  R := Run('{$IFOPT ?} a {$ENDIF}', []);
  Assert.AreEqual<NativeInt>(1, Length(R.Issues));
end;

procedure TPascalPreprocessorTests.PushOptRestoresSwitches;
var
  R: TPreprocessorResult;
begin
  R := Run('{$PUSHOPT} {$R-} {$IFOPT R+} a {$ENDIF} {$POPOPT} {$IFOPT R+} b {$ENDIF}', ['$R+']);
  Assert.AreEqual('b', Code(R));
  Assert.AreEqual<NativeInt>(0, Length(R.Issues));
  // Verschachtelt, auch für {$M+}.
  Assert.AreEqual('a c', Code(Run('{$M-} {$PUSHOPT} {$M+} {$PUSHOPT} {$M-} {$POPOPT} {$IFOPT M+} a {$ENDIF} ' +
    '{$POPOPT} {$IFOPT M+} b {$ELSE} c {$ENDIF}', [])));
  R := Run('{$POPOPT} a', []);
  Assert.AreEqual('a', Code(R));
  Assert.AreEqual<NativeInt>(1, Length(R.Issues));
end;

procedure TPascalPreprocessorTests.MapsProjectPropertiesToSwitches;
var
  mSwitches: TArray<string>;
  R: TPreprocessorResult;
begin
  mSwitches := TPascalPreprocessor.ProjectSwitches([
    TPair<string, string>.Create('DCC_RangeChecking', 'true'),
    TPair<string, string>.Create('DCC_Optimize', 'false'),
    TPair<string, string>.Create('DCC_DebugInformation', '2'),
    TPair<string, string>.Create('DCC_IntegerOverflowCheck', 'True'),
    TPair<string, string>.Create('DCC_AssertionsAtRuntime', 'false'),
    TPair<string, string>.Create('DCC_Define', 'DEBUG')]);
  Assert.AreEqual('$C-,$D+,$I+*,$J-*,$L+*,$O-,$Q+,$R+,$W-*', string.Join(',', mSwitches));
  // Die Vorgabe des Compilers gilt mit eigener Herkunft.
  R := Run('{$IFOPT W+} a {$ELSE} b {$ENDIF}', mSwitches);
  Assert.AreEqual('b', Code(R));
  Assert.AreEqual('DCC_GenerateStackFrames (Vorgabe des Compilers)', R.Checks[0].Parts[0].Origin);
  Assert.IsTrue(TPascalPreprocessor.IsSwitchEntry('$R+'));
  Assert.IsFalse(TPascalPreprocessor.IsSwitchEntry('DEBUG'));
  Assert.AreEqual('DCC_RangeChecking', TPascalPreprocessor.SwitchProperty('r'));
  Assert.AreEqual('', TPascalPreprocessor.SwitchProperty('M'));
end;

procedure TPascalPreprocessorTests.RecordsConditionChecks;
var
  R: TPreprocessorResult;
begin
  R := Run('{$IFDEF X} {$IF SizeOf(Pointer) = 8} a {$ENDIF} {$ENDIF}'#10 +
    '{$IF Defined(A)} b {$ELSEIF RTLVersion111} c {$ENDIF}',
    ['WIN64', 'CPU64BITS']);
  // Der $IF im inaktiven $IFDEF wird nicht ausgewertet.
  Assert.AreEqual('c', Words(R));
  Assert.AreEqual<NativeInt>(2, Length(R.Checks));
  Assert.AreEqual('IF', R.Checks[0].Directive);
  Assert.AreEqual('Defined(A)', R.Checks[0].Expression);
  Assert.AreEqual<TConditionValue>(TConditionValue.No, R.Checks[0].Value);
  Assert.AreEqual(1, R.Checks[0].Range.StartPos.Line);
  Assert.AreEqual('ELSEIF', R.Checks[1].Directive);
  Assert.AreEqual<TConditionValue>(TConditionValue.Yes, R.Checks[1].Value);
  Assert.AreEqual('Delphi 13', Part(R.Checks[1].Parts, 'RTLVersion111').Origin);
end;

procedure TPascalPreprocessorTests.SourceOptionsCarryFileDefinesAndIncludes;
var
  mResolver: TIncludeResolver;
  mOptions: TPreprocessorOptions;
  mText, mFile: string;
begin
  mResolver :=
    function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
    begin
      AFileName := AName;
      AText := '{$DEFINE AUS_INCLUDE}';
      Result := True;
    end;
  mOptions := TPascalPreprocessor.SourceOptions(TPascalSource.Create('C:\P\Haupt.pas', ['WIN64'], mResolver));
  Assert.AreEqual('C:\P\Haupt.pas', mOptions.FileName);
  Assert.IsTrue(Assigned(mOptions.ResolveInclude));
  Assert.IsTrue(mOptions.ResolveInclude('a.inc', '', mFile, mText));
  Assert.AreEqual('{$DEFINE AUS_INCLUDE}', mText);
  Assert.AreEqual(TPascalPreprocessor.EditorOptions(['WIN64']).CompilerVersion, mOptions.CompilerVersion, 0);
  Assert.AreEqual('', TPascalPreprocessor.SourceOptions(TPascalSource.Default).FileName);
  Assert.IsFalse(Assigned(TPascalPreprocessor.SourceOptions(TPascalSource.Default).ResolveInclude));
end;

procedure TPascalPreprocessorTests.SourceForFileAsksFunctionOrDefaults;
var
  mSource: TPascalSourceFunc;
  mFound: TPascalSource;
begin
  mSource :=
    function(const AFileName: string): TPascalSource
    begin
      Result := TPascalSource.Create(AFileName, ['WIN64'], nil);
    end;
  mFound := TPascalPreprocessor.SourceFor(mSource, 'C:\P\U.pas');
  Assert.AreEqual('C:\P\U.pas', mFound.FileName);
  Assert.AreEqual('WIN64', mFound.Defines[0]);
  mFound := TPascalPreprocessor.SourceFor(nil, 'C:\P\U.pas');
  Assert.AreEqual('', mFound.FileName);
  Assert.AreEqual(0, Integer(Length(mFound.Defines)));
end;

procedure TPascalPreprocessorTests.FileConstantsDecideIf;
var
  R: TPreprocessorResult;
begin
  R := Run('const cShift = 32; {$IF cShift = 32} a {$ELSE} b {$IFEND}', []);
  Assert.AreEqual('const cShift = 32 ; a', Code(R));
  Assert.AreEqual('Konstante der Datei', Part(R.Checks[0].Parts, 'cShift').Origin);
  Assert.AreEqual('32', Part(R.Checks[0].Parts, 'cShift').Value);
  Assert.AreEqual('b', Code(Run('const cA = 4; cB = cA * 2; {$IF cB = 9} a {$ELSE} b {$ENDIF}', []))
    .Substring(Length('const cA = 4 ; cB = cA * 2 ; ')));
  // Der Wert mit {$IFDEF}: nur der aktive Zweig zählt.
  Assert.AreEqual('a', Code(Run('const cV = {$IFDEF X} 1 {$ELSE} 2 {$ENDIF}; {$IF cV = 1} a {$ELSE} b {$ENDIF}',
    ['X'])).Substring(Length('const cV = 1 ; ')));
  // Typisierte Konstanten, lokale Konstanten einer Routine und Konstanten aus inaktiven Zweigen bleiben unbekannt.
  Assert.EndsWith(' a b', Code(Run('const cT: Integer = 1; {$IF cT = 1} a {$ELSE} b {$ENDIF}', [])));
  Assert.EndsWith(' a b', Code(Run('implementation procedure P; const cL = 1; begin end; ' +
    '{$IF cL = 1} a {$ELSE} b {$ENDIF}', [])));
  Assert.EndsWith(' a b', Code(Run('implementation procedure P; procedure Q; begin end; const cL = 1; begin end; ' +
    '{$IF cL = 1} a {$ELSE} b {$ENDIF}', [])));
  Assert.AreEqual('a b', Code(Run('{$IFDEF NIE} const cX = 1; {$ENDIF} {$IF cX = 1} a {$ELSE} b {$ENDIF}', [])));
  // Klassenkonstanten gehören nicht dazu, nach der Klasse zählt die Unit wieder.
  Assert.EndsWith(' a b c', Code(Run('type TFoo = class const cK = 1; end; const cU = 1; ' +
    '{$IF cK = 1} a {$ELSE} b {$ENDIF} {$IF cU = 1} c {$ELSE} d {$ENDIF}', [])));
  // Nach einer Routine samt forward zählen Konstanten der Unit wieder.
  Assert.EndsWith(' a', Code(Run('implementation procedure F; forward; procedure P(const A: Integer); ' +
    'begin case A of 1: ; end; end; const cN = 2; {$IF cN = 2} a {$ELSE} b {$ENDIF}', [])));
end;

procedure TPascalPreprocessorTests.EnumSizeDecidesIf;
var
  R: TPreprocessorResult;
begin
  R := Run('type TSmall = (sA, sB); {$IF SizeOf(TSmall) = 1} a {$ELSE} b {$IFEND}', []);
  Assert.EndsWith(' a', Code(R));
  Assert.AreEqual('1', Part(R.Checks[0].Parts, 'SizeOf(TSmall)').Value);
  Assert.AreEqual('Aufzählung der Datei', Part(R.Checks[0].Parts, 'SizeOf(TSmall)').Origin);
  Assert.EndsWith(' a', Code(Run('{$Z4} type TBig = (bA, bB); {$IF SizeOf(TBig) = 4} a {$ELSE} b {$IFEND}', [])));
  Assert.EndsWith(' a', Code(Run('{$MINENUMSIZE 2} type TMid = (mA); {$IF SizeOf(TMid) = 2} a {$ELSE} b {$IFEND}',
    [])));
  Assert.EndsWith(' a', Code(Run('type TWide = (wA, wB = 300); {$IF SizeOf(TWide) = 2} a {$ELSE} b {$IFEND}', [])));
  Assert.EndsWith(' a', Code(Run('const cMax = 70000; type TLarge = (lA, lB = cMax); ' +
    '{$IF SizeOf(TLarge) = 4} a {$ELSE} b {$IFEND}', [])));
  // Records bleiben unbekannt.
  Assert.EndsWith(' a b', Code(Run('type TR = record a: Byte; end; {$IF SizeOf(TR) = 1} a {$ELSE} b {$IFEND}', [])));
end;

procedure TPascalPreprocessorTests.ElseNegatesWholeCondition;
  function ElseOf(const ACondition: string): string;
  var
    mResult: TPreprocessorResult;
  begin
    mResult := Run('{$IF ' + ACondition + '} x {$ELSE} y {$IFEND}', []);
    Assert.AreEqual(2, Integer(Length(mResult.Conditionals)));
    Result := mResult.Conditionals[1].Condition;
  end;

begin
  Assert.AreEqual('not Defined(A)', ElseOf('Defined(A)'));
  Assert.AreEqual('Defined(A)', ElseOf('not Defined(A)'));
  Assert.AreEqual('not (Defined(A) and Defined(B))', ElseOf('Defined(A) and Defined(B)'));
  Assert.AreEqual('not (not Defined(A) and Defined(B))', ElseOf('not Defined(A) and Defined(B)'));
  Assert.AreEqual('not (CompilerVersion >= 36)', ElseOf('CompilerVersion >= 36'));
  Assert.AreEqual('(Defined(A) or Defined(B))', ElseOf('not (Defined(A) or Defined(B))'));
  Assert.AreEqual('not (Defined(A) or Defined(B))', ElseOf('(Defined(A) or Defined(B))'));
end;

procedure TPascalPreprocessorTests.SeparatedAndLargeNumbers;
begin
  Assert.AreEqual('a', Words(Run('{$IF 1_000 = 1000} a {$ELSE} b {$ENDIF}', [])));
  Assert.AreEqual('a', Words(Run('{$IF $1_0000_0000 > 5} a {$ELSE} b {$ENDIF}', [])));
end;

procedure TPascalPreprocessorTests.IssuesInEnglish;
var
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    Assert.AreEqual('$ELSE without $IF', Run('{$ELSE}', []).Issues[0].Message);
    Assert.AreEqual('$ENDIF without $IF', Run('{$ENDIF}', []).Issues[0].Message);
    Assert.AreEqual('$POPOPT without $PUSHOPT', Run('{$POPOPT}', []).Issues[0].Message);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPascalPreprocessorTests);

end.
