unit Rules.Internals.MinimalCase.Tests;

// Tests für den Minimalfall zu einem Fehlalarm (#2604): Kandidaten, Verkleinern, Neutralisieren, Stummel und der
// Ablauf im Ganzen; die Prüfung "schlägt die Regel noch an?" ersetzt hier ein Textvergleich.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMinimalCaseCandidatesTests = class
  public
    [Test]
    procedure FindsRoutinesStatementsAndUses;
    [Test]
    procedure RemovesRangesFromText;
    [Test]
    procedure MethodHeaderAndBodyFallTogether;
    [Test]
    procedure TypeFallsWithItsMethodBodies;
  end;

  [TestFixture]
  TMinimalCaseReducerTests = class
  public
    [Test]
    procedure KeepsOnlyWhatTheCheckNeeds;
    [Test]
    procedure KeepsAnchorRoutine;
    [Test]
    procedure NeverIntroducesSyntaxErrors;
    [Test]
    procedure LeavesTextAloneWhenCheckFailsFromTheStart;
    [Test]
    procedure StopsAtTheCheckLimit;
  end;

  [TestFixture]
  TMinimalCaseNeutralizerTests = class
  public
    [Test]
    procedure StripsCommentsButKeepsDirectives;
    [Test]
    procedure StripsCommentOnItsOwnLineWithTheLineBreak;
    /// <summary>{$REGION} und {$ENDREGION} tragen freien Text und keine Bedeutung für den Compiler.</summary>
    [Test]
    procedure StripsRegions;
    [Test]
    procedure ScrubsStringsAndKeepsEmptyOnes;
    [Test]
    procedure ScrubsStringsKeepsFormatsOnRequest;
    /// <summary>Freie Texte in Direktiven, auch mit AKeepFormats; Dateinamen und Schalter bleiben.</summary>
    [Test]
    procedure ScrubsTextsInDirectives;
    /// <summary>Text hinter {$ELSE} und {$ENDIF} übergeht der Compiler; er entfällt.</summary>
    [Test]
    procedure DropsRemarksInDirectives;
    /// <summary>Eine GUID wird eine gültige neutrale, gleiche GUIDs bekommen dieselbe.</summary>
    [Test]
    procedure ScrubsGuidsToValidOnes;
    [Test]
    procedure RenamesProjectNamesAndKeepsLibraryNames;
    [Test]
    procedure RenamingKeepsPrefixClasses;
    [Test]
    procedure RenamingGivesTheSameWordTheSameName;
    [Test]
    procedure RenamingKeepsLanguageWords;
    [Test]
    procedure RenamesProjectUnitsButKeepsLibraryUnits;
    /// <summary>Bezeichner in Direktiven heißen wie im Code, auch zwischen den Units einer uses-Klausel.</summary>
    [Test]
    procedure RenamesNamesInDirectivesLikeInCode;
    /// <summary>#4620: Dieselbe Unit heißt in jedem uses-Zweig und als Qualifizierer gleich.</summary>
    [Test]
    procedure RenamingGivesTheSameUnitTheSameName;
    /// <summary>#4620: Kein Bezeichner heißt wie eine umbenannte Unit, und keine Unit wie ein beibehaltener.</summary>
    [Test]
    procedure UnitNamesDoNotHitOtherNames;
  end;

  [TestFixture]
  TMinimalCaseTests = class
  public
    [Test]
    procedure BuildsTheSmallCaseAndNeutralizesIt;
    [Test]
    procedure KeepsNamesWhenTheRuleDependsOnThem;
    [Test]
    procedure ReportsWhenTheRuleDoesNotFireAlone;
    [Test]
    procedure KeepsStringsWhenTheRuleDependsOnThem;
    /// <summary>Bleiben Formatketten stehen, weil die Regel sie braucht, steht die Stufe auch in Kept.</summary>
    [Test]
    procedure ReportsKeptFormats;
    /// <summary>Eigene Bedingungssymbole und Dateinamen stehen nicht mehr im Fall.</summary>
    [Test]
    procedure NeutralizesDirectives;
    /// <summary>Hängt die Regel an einem Symbol, bleiben die Direktiven und stehen in Kept; die übrigen Namen werden
    /// trotzdem neutral.</summary>
    [Test]
    procedure KeepsDirectivesWhenTheRuleDependsOnThem;
    /// <summary>Hängt die Regel an einem Bezeichner, werden die Direktiven trotzdem neutral.</summary>
    [Test]
    procedure NeutralizesDirectivesWhenNamesStay;
    [Test]
    procedure CountsLines;
    [Test]
    procedure StubsOfOtherUnitsMakeTheCaseSelfContained;
    /// <summary>#4620: Verworfene Stummel stehen in Kept.</summary>
    [Test]
    procedure ReportsDiscardedStubs;
    /// <summary>#4620: Ohne uses im interface steht die neue Klausel vor den Stummeln.</summary>
    [Test]
    procedure StubsFollowTheNewUsesClause;
    /// <summary>#4620: Eine Unit, die ein Stummel braucht, wandert aus dem uses der implementation ins
    /// interface.</summary>
    [Test]
    procedure StubsTakeTheirUnitIntoTheInterface;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Internals.MinimalCase,
  Rules.Internals.MinimalCase.Candidates,
  Rules.Internals.MinimalCase.Types,
  Rules.Internals.MinimalCase.Neutralizer,
  Rules.Internals.MinimalCase.Reducer,
  Rules.Internals.MinimalCase.Stubs,
  Atlas.Tests.SourceText;

const
  cNl = #13#10;

  cCustomers =
    'unit Kunden;' + cNl +
    cNl +
    'interface' + cNl +
    cNl +
    'uses' + cNl +
    '  System.SysUtils, Helper;' + cNl +
    cNl +
    'type' + cNl +
    '  TKunde = class' + cNl +
    '  private' + cNl +
    '    FName: string;' + cNl +
    '    FOwner: TObject;' + cNl +
    '  public' + cNl +
    '    procedure Speichern;' + cNl +
    '    procedure Loeschen;' + cNl +
    '  end;' + cNl +
    cNl +
    'implementation' + cNl +
    cNl +
    'procedure TKunde.Speichern;' + cNl +
    'begin' + cNl +
    '  FName := ''Meier'';' + cNl +
    '  FOwner.Free;' + cNl +
    '  FOwner := nil;' + cNl +
    'end;' + cNl +
    cNl +
    'procedure TKunde.Loeschen;' + cNl +
    'begin' + cNl +
    '  FName := '''';' + cNl +
    'end;' + cNl +
    cNl +
    'end.' + cNl;

  cDirectives =
    'unit Kunden;' + cNl +
    '{$I ..\Meier\Kunde.inc}' + cNl +
    'interface' + cNl +
    'var' + cNl +
    '  FKunde: TObject;' + cNl +
    'implementation' + cNl +
    'procedure Buche;' + cNl +
    'begin' + cNl +
    '  {$IFDEF KUNDE_MEIER}' + cNl +
    '  Beep;' + cNl +
    '  {$ENDIF KUNDE_MEIER}' + cNl +
    '  FKunde.Free;' + cNl +
    'end;' + cNl +
    'end.' + cNl;

/// <summary>Wie oft ASub in AText vorkommt (ohne Überlappung).</summary>
function CountOf(const AText, ASub: string): Integer;
begin
  Result := Length(AText.Split([ASub])) - 1;
end;

function Contains(const AText, ASub: string): Boolean;
begin
  Result := Pos(ASub, AText) > 0;
end;

/// <summary>Zahl der Stufen in ASteps.</summary>
function StepCount(ASteps: TMinimalCaseSteps): Integer;
var
  mStep: TMinimalCaseStep;
begin
  Result := 0;
  for mStep in ASteps do
  begin
    Inc(Result);
  end;
end;

function Collect(const AText: string): TArray<TMinimalCaseCandidate>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TMinimalCaseCandidates.Collect(mTree, AText);
  finally
    mTree.Free;
  end;
end;

function HasLevel(const ACandidates: TArray<TMinimalCaseCandidate>; ALevel: Integer; const AText, ASub: string):
  Boolean;
var
  mCandidate: TMinimalCaseCandidate;
  mRange: TMinimalCaseRange;
begin
  Result := False;
  for mCandidate in ACandidates do
  begin
    if mCandidate.Level <> ALevel then
    begin
      Continue;
    end;
    for mRange in mCandidate.Ranges do
    begin
      if Contains(Copy(AText, mRange.StartOffset + 1, mRange.Length), ASub) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

{ TMinimalCaseCandidatesTests }

procedure TMinimalCaseCandidatesTests.FindsRoutinesStatementsAndUses;
var
  mCandidates: TArray<TMinimalCaseCandidate>;
begin
  mCandidates := Collect(cCustomers);
  Assert.IsTrue(HasLevel(mCandidates, 0, cCustomers, 'procedure TKunde.Loeschen'), 'Routine');
  Assert.IsTrue(HasLevel(mCandidates, 2, cCustomers, 'FOwner: TObject'), 'Feld');
  Assert.IsTrue(HasLevel(mCandidates, 3, cCustomers, 'Helper'), 'uses-Eintrag');
  Assert.IsTrue(HasLevel(mCandidates, 4, cCustomers, 'FOwner.Free'), 'Anweisung');
  Assert.IsTrue(HasLevel(mCandidates, 1, cCustomers, 'TKunde = class'), 'Typ');
end;

procedure TMinimalCaseCandidatesTests.RemovesRangesFromText;
var
  mText: string;
begin
  mText := TMinimalCaseCandidates.Remove('0123456789', [TMinimalCaseRange.Make(2, 4), TMinimalCaseRange.Make(3, 6),
    TMinimalCaseRange.Make(8, 9)]);
  Assert.AreEqual('01679', mText);
end;

procedure TMinimalCaseCandidatesTests.MethodHeaderAndBodyFallTogether;
var
  mCandidates: TArray<TMinimalCaseCandidate>;
  mCandidate: TMinimalCaseCandidate;
  mFound: Boolean;
  mRange: TMinimalCaseRange;
  mHeader, mBody: Boolean;
begin
  mCandidates := Collect(cCustomers);
  mFound := False;
  for mCandidate in mCandidates do
  begin
    mHeader := False;
    mBody := False;
    for mRange in mCandidate.Ranges do
    begin
      mHeader := mHeader or Contains(Copy(cCustomers, mRange.StartOffset + 1, mRange.Length),
        '    procedure Loeschen;');
      mBody := mBody or Contains(Copy(cCustomers, mRange.StartOffset + 1, mRange.Length),
        'procedure TKunde.Loeschen;');
    end;
    mFound := mFound or (mHeader and mBody);
  end;
  Assert.IsTrue(mFound, 'Kopf und Rumpf in einem Schritt');
end;

procedure TMinimalCaseCandidatesTests.TypeFallsWithItsMethodBodies;
var
  mCandidates: TArray<TMinimalCaseCandidate>;
  mCandidate: TMinimalCaseCandidate;
  mFound: Boolean;
  mRange: TMinimalCaseRange;
  mType, mBodies: Boolean;
begin
  mCandidates := Collect(cCustomers);
  mFound := False;
  for mCandidate in mCandidates do
  begin
    mType := False;
    mBodies := False;
    for mRange in mCandidate.Ranges do
    begin
      mType := mType or Contains(Copy(cCustomers, mRange.StartOffset + 1, mRange.Length), 'TKunde = class');
      mBodies := mBodies or Contains(Copy(cCustomers, mRange.StartOffset + 1, mRange.Length), 'TKunde.Speichern');
    end;
    mFound := mFound or (mType and mBodies);
  end;
  Assert.IsTrue(mFound);
end;

{ TMinimalCaseReducerTests }

procedure TMinimalCaseReducerTests.KeepsOnlyWhatTheCheckNeeds;
var
  mOptions: TMinimalCaseOptions;
  mComplete: Boolean;
  mChecks: Integer;
  mText: string;
begin
  mOptions := TMinimalCaseOptions.Default;
  mOptions.AnchorRoutine := 'TKunde.Speichern';
  mChecks := 0;
  mText := TMinimalCaseReducer.Reduce(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'FOwner.Free;');
    end, mOptions, mComplete, mChecks);
  Assert.IsTrue(mComplete, 'bis zum Ende verkleinert');
  Assert.IsTrue(Contains(mText, 'FOwner.Free;'));
  Assert.IsFalse(Contains(mText, 'Loeschen'), 'zweite Routine entfällt samt Deklaration');
  Assert.IsFalse(Contains(mText, 'Meier'), 'Zuweisung entfällt');
  Assert.IsFalse(Contains(mText, 'Helper'), 'uses-Eintrag entfällt');
  Assert.IsFalse(Contains(mText, 'FName'), 'Feld entfällt');
  Assert.AreEqual(0, TTestSource.SyntaxErrors(mText), mText);
  Assert.IsTrue(mChecks > 0);
end;

procedure TMinimalCaseReducerTests.KeepsAnchorRoutine;
var
  mOptions: TMinimalCaseOptions;
  mComplete: Boolean;
  mChecks: Integer;
  mText: string;
begin
  mOptions := TMinimalCaseOptions.Default;
  mOptions.AnchorRoutine := 'tkunde.loeschen';
  mChecks := 0;
  // Die Prüfung ist schon mit einer leeren Unit zufrieden; die Routine des Befunds bleibt trotzdem.
  mText := TMinimalCaseReducer.Reduce(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'unit Kunden');
    end, mOptions, mComplete, mChecks);
  Assert.IsTrue(Contains(mText, 'procedure TKunde.Loeschen;'));
  Assert.IsFalse(Contains(mText, 'Speichern'));
end;

procedure TMinimalCaseReducerTests.NeverIntroducesSyntaxErrors;
var
  mOptions: TMinimalCaseOptions;
  mComplete: Boolean;
  mChecks: Integer;
  mText: string;
begin
  mOptions := TMinimalCaseOptions.Default;
  mChecks := 0;
  mText := TMinimalCaseReducer.Reduce(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'begin');
    end, mOptions, mComplete, mChecks);
  Assert.AreEqual(0, TTestSource.SyntaxErrors(mText), mText);
end;

procedure TMinimalCaseReducerTests.LeavesTextAloneWhenCheckFailsFromTheStart;
var
  mOptions: TMinimalCaseOptions;
  mComplete: Boolean;
  mChecks: Integer;
begin
  mOptions := TMinimalCaseOptions.Default;
  mChecks := 0;
  Assert.AreEqual(cCustomers, TMinimalCaseReducer.Reduce(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := False;
    end, mOptions, mComplete, mChecks));
end;

procedure TMinimalCaseReducerTests.StopsAtTheCheckLimit;
var
  mOptions: TMinimalCaseOptions;
  mComplete: Boolean;
  mChecks: Integer;
begin
  mOptions := TMinimalCaseOptions.Default;
  mOptions.MaxChecks := 3;
  mChecks := 0;
  TMinimalCaseReducer.Reduce(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'FOwner.Free;');
    end, mOptions, mComplete, mChecks);
  Assert.IsFalse(mComplete);
  Assert.IsTrue(mChecks <= 4);
end;

{ TMinimalCaseNeutralizerTests }

procedure TMinimalCaseNeutralizerTests.StripsCommentsButKeepsDirectives;
var
  mText: string;
begin
  mText := TMinimalCaseNeutralizer.StripComments('{$IFDEF X}' + cNl + 'A := 1; // Kunde Meier' + cNl +
    'B := 2; { geheim } C := 3;' + cNl + '(* mehr *)' + cNl + '{$ENDIF}');
  Assert.IsTrue(Contains(mText, '{$IFDEF X}'));
  Assert.IsTrue(Contains(mText, '{$ENDIF}'));
  Assert.IsFalse(Contains(mText, 'Meier'));
  Assert.IsFalse(Contains(mText, 'geheim'));
  Assert.IsFalse(Contains(mText, 'mehr'));
  Assert.IsTrue(Contains(mText, 'A := 1;'));
  Assert.IsTrue(Contains(mText, 'B := 2; C := 3;'));
end;

procedure TMinimalCaseNeutralizerTests.StripsCommentOnItsOwnLineWithTheLineBreak;
begin
  Assert.AreEqual('A;' + cNl + 'B;', TMinimalCaseNeutralizer.StripComments('A;' + cNl + '  // weg' + cNl + 'B;'));
end;

procedure TMinimalCaseNeutralizerTests.StripsRegions;
begin
  Assert.AreEqual('A;' + cNl + 'B; C;' + cNl + '{$IFDEF X}{$ENDIF}',
    TMinimalCaseNeutralizer.StripComments('{$REGION ''Lohn Kunde Meier''}' + cNl + 'A;' + cNl +
    '  (*$region ''Sonderfall''*)' + cNl + 'B; {$REGION}C;' + cNl + '{$ENDREGION}' + cNl + '{$IFDEF X}{$ENDIF}'));
end;

procedure TMinimalCaseNeutralizerTests.ScrubsStringsAndKeepsEmptyOnes;
begin
  Assert.AreEqual('A := ''x'' + '''' + ''x'';',
    TMinimalCaseNeutralizer.ScrubStrings('A := ''Kunde Meier'' + '''' + ''it''''s'';', False));
end;

procedure TMinimalCaseNeutralizerTests.ScrubsStringsKeepsFormatsOnRequest;
begin
  Assert.AreEqual('F(''%s: %d'', ''x'');', TMinimalCaseNeutralizer.ScrubStrings('F(''%s: %d'', ''abc'');', True));
  Assert.AreEqual('F(''x'', ''x'');', TMinimalCaseNeutralizer.ScrubStrings('F(''%s: %d'', ''abc'');', False));
end;

procedure TMinimalCaseNeutralizerTests.ScrubsTextsInDirectives;
const
  cKept = '{$I ''Helfer.inc''}{$R ''Bild.res'' ''Bild.rc''}{$L ''Alt.obj''}{$R *.dfm}{$RANGECHECKS ON}{$D+}';
var
  mKeepFormats: Boolean;
begin
  for mKeepFormats := False to True do
  begin
    Assert.AreEqual('{$MESSAGE HINT ''x''}{$MESSAGE ''x''}(*$message WARN ''x''*){$MESSAGE ERROR ''x''}',
      TMinimalCaseNeutralizer.ScrubStrings('{$MESSAGE HINT ''Kennwort 50% geheim''}{$MESSAGE ''Meier''}' +
      '(*$message WARN ''it''''s Meier''*){$MESSAGE ERROR Kunde Meier}', mKeepFormats));
    Assert.AreEqual('{$D ''x''}{$DESCRIPTION ''x''}{$HPPEMIT END ''x''}{$LIBSUFFIX ''x''}{$OBJTYPENAME TA ''x''}',
      TMinimalCaseNeutralizer.ScrubStrings('{$D ''Lohn Meier''}{$DESCRIPTION ''Lohn''}{$HPPEMIT END ''Meier''}' +
      '{$LIBSUFFIX ''Meier''}{$OBJTYPENAME TA ''BMeier''}', mKeepFormats));
    Assert.AreEqual(cKept, TMinimalCaseNeutralizer.ScrubStrings(cKept, mKeepFormats));
  end;
  Assert.AreEqual('{$MESSAGE HINT ''''}', TMinimalCaseNeutralizer.ScrubStrings('{$MESSAGE HINT ''''}', False));
end;

procedure TMinimalCaseNeutralizerTests.DropsRemarksInDirectives;
begin
  Assert.AreEqual('{$IFDEF KUNDE}A{$ELSE}B{$ENDIF}',
    TMinimalCaseNeutralizer.ScrubStrings('{$IFDEF KUNDE}A{$ELSE ohne Meier}B{$ENDIF KUNDE}', False));
end;

procedure TMinimalCaseNeutralizerTests.ScrubsGuidsToValidOnes;
const
  cFirst = '''{00000000-0000-0000-0000-000000000001}''';
  cSecond = '''{00000000-0000-0000-0000-000000000002}''';
begin
  Assert.AreEqual('[' + cFirst + '] [' + cSecond + '] ' + cFirst + ' ''x''',
    TMinimalCaseNeutralizer.ScrubStrings('[''{6F2C1D4E-0A1B-4C2D-8E3F-1234567890AB}''] ' +
    '[''{7F2C1D4E-0A1B-4C2D-8E3F-1234567890AB}''] ''{6f2c1d4e-0a1b-4c2d-8e3f-1234567890ab}'' ''Meier''', False));
  Assert.AreEqual('[''x''] [''x'']', TMinimalCaseNeutralizer.ScrubStrings(
    '[''{6F2C1D4E-0A1B-4C2D-8E3F-12345678ZZAB}''] [''6F2C1D4E-0A1B-4C2D-8E3F-1234567890AB'']', False),
    'keine gültige GUID');
end;

procedure TMinimalCaseNeutralizerTests.RenamesProjectNamesAndKeepsLibraryNames;
var
  mText: string;
begin
  mText := TMinimalCaseNeutralizer.RenameNames(cCustomers,
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'System.SysUtils') or SameText(AName, 'TObject') or SameText(AName, 'Free');
    end);
  Assert.IsFalse(Contains(mText, 'Kunde'), mText);
  Assert.IsFalse(Contains(mText, 'Speichern'));
  Assert.IsFalse(Contains(mText, 'FOwner'));
  Assert.IsTrue(Contains(mText, 'System.SysUtils'));
  Assert.IsTrue(Contains(mText, 'TObject'));
  Assert.IsTrue(Contains(mText, '.Free;'));
  Assert.AreEqual(0, TTestSource.SyntaxErrors(mText), mText);
end;

procedure TMinimalCaseNeutralizerTests.RenamingKeepsPrefixClasses;
var
  mText: string;
begin
  mText := TMinimalCaseNeutralizer.RenameNames('TKunde = class FName: string; procedure Tu(AWert: Integer); end;' +
    ' IDienst = interface end; mIndex := cMax;', nil);
  Assert.IsTrue(Contains(mText, 'TA = class'), mText);
  Assert.IsTrue(Contains(mText, 'FA: string'), mText);
  Assert.IsTrue(Contains(mText, 'AA: Integer'), mText);
  Assert.IsTrue(Contains(mText, 'IA = interface'), mText);
  Assert.IsTrue(Contains(mText, 'mA := cA'), mText);
  Assert.IsTrue(Contains(mText, 'procedure A('), mText);
end;

procedure TMinimalCaseNeutralizerTests.RenamingGivesTheSameWordTheSameName;
var
  mText: string;
begin
  mText := TMinimalCaseNeutralizer.RenameNames('Foo := Bar; foo := FOO; Bar := Baz;', nil);
  Assert.AreEqual('A := B; A := A; B := C;', mText);
end;

procedure TMinimalCaseNeutralizerTests.RenamingKeepsLanguageWords;
var
  mText: string;
begin
  mText := TMinimalCaseNeutralizer.RenameNames(
    'procedure P; override; function F: Integer; begin Result := 1; Exit; end; property X: Integer read FX write SetX;',
    nil);
  Assert.IsTrue(Contains(mText, '; override;'), mText);
  Assert.IsTrue(Contains(mText, ': Integer'), mText);
  Assert.IsTrue(Contains(mText, 'Result := 1; Exit;'), mText);
  Assert.IsTrue(Contains(mText, ' read '), mText);
  Assert.IsTrue(Contains(mText, ' write '), mText);
  Assert.IsFalse(Contains(mText, 'SetX'), mText);
end;

procedure TMinimalCaseNeutralizerTests.RenamesProjectUnitsButKeepsLibraryUnits;
var
  mText: string;
begin
  mText := TMinimalCaseNeutralizer.RenameNames('unit Firma.Kunden; interface uses System.Classes, Firma.Helfer; ' +
    'implementation end.',
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'System.Classes');
    end);
  Assert.AreEqual('unit U1; interface uses System.Classes, U2; implementation end.', mText);
end;

procedure TMinimalCaseNeutralizerTests.RenamesNamesInDirectivesLikeInCode;
begin
  Assert.AreEqual('uses U1, {$IF Declared(TA)}U2,{$ENDIF} U3; TA.A; {$NODEFINE TA}{$IF SizeOf(Integer) = cA}',
    TMinimalCaseNeutralizer.RenameNames('uses Meier, {$IF Declared(TKunde)}Lohn,{$ENDIF} Basis; TKunde.Buche; ' +
    '{$NODEFINE TKUNDE}{$IF SizeOf(Integer) = cKunde}', nil));
end;

{ TMinimalCaseTests }

procedure TMinimalCaseTests.BuildsTheSmallCaseAndNeutralizesIt;
var
  mOptions: TMinimalCaseOptions;
  mResult: TMinimalCaseResult;
begin
  mOptions := TMinimalCaseOptions.Default;
  mOptions.AnchorRoutine := 'TKunde.Speichern';
  mResult := TMinimalCase.Build(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, '.Free;');
    end, nil,
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'TObject') or SameText(AName, 'Free');
    end, mOptions);
  Assert.IsTrue(mResult.FiresStill);
  Assert.IsTrue(mResult.Reduced);
  Assert.IsTrue(TMinimalCaseStep.Reduce in mResult.Applied);
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Applied, 'Namen neutral');
  Assert.IsTrue(mResult.Lines < mResult.OriginalLines);
  Assert.IsFalse(Contains(mResult.Text, 'Kunde'));
  Assert.IsFalse(Contains(mResult.Text, 'Meier'));
  Assert.IsFalse(Contains(mResult.Text, 'Helper'));
  Assert.IsTrue(Contains(mResult.Text, '.Free;'));
end;

procedure TMinimalCaseTests.KeepsNamesWhenTheRuleDependsOnThem;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'FOwner.Free;');
    end, nil, nil, TMinimalCaseOptions.Default);
  Assert.IsTrue(mResult.FiresStill);
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Kept, 'Namen bleiben');
  Assert.IsFalse(TMinimalCaseStep.Names in mResult.Applied);
  Assert.IsTrue(Contains(mResult.Text, 'FOwner.Free;'));
  Assert.IsFalse(Contains(mResult.Text, 'Meier'), 'Zeichenketten sind trotzdem neutral oder entfallen');
end;

procedure TMinimalCaseTests.ReportsWhenTheRuleDoesNotFireAlone;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := False;
    end, nil, nil, TMinimalCaseOptions.Default);
  Assert.IsFalse(mResult.FiresStill);
  Assert.AreEqual(cCustomers, mResult.Text);
  Assert.AreEqual(0, StepCount(mResult.Applied));
end;

procedure TMinimalCaseTests.KeepsStringsWhenTheRuleDependsOnThem;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build('unit U; interface implementation procedure P; begin Foo(''secret''); end; end.',
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, '''secret''');
    end, nil, nil, TMinimalCaseOptions.Default);
  Assert.IsTrue(mResult.FiresStill);
  Assert.IsTrue(TMinimalCaseStep.Strings in mResult.Kept);
  Assert.IsTrue(Contains(mResult.Text, '''secret'''));
end;

procedure TMinimalCaseTests.ReportsKeptFormats;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build('unit U; interface implementation procedure P; begin Foo(''Meier %d'', ''Lohn''); ' +
    'end; end.',
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'Foo(''Meier %d'', ''');
    end, nil, nil, TMinimalCaseOptions.Default);
  Assert.IsTrue(TMinimalCaseStep.Strings in mResult.Applied, 'Lohn ist ersetzt');
  Assert.IsFalse(Contains(mResult.Text, 'Lohn'), mResult.Text);
  Assert.IsTrue(TMinimalCaseStep.Strings in mResult.Kept, 'Meier %d steht noch da');
end;

procedure TMinimalCaseTests.NeutralizesDirectives;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build(cDirectives,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, '.Free;') and Contains(AText, '{$IFDEF') and Contains(AText, '{$I ');
    end, nil,
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'TObject') or SameText(AName, 'Free');
    end, TMinimalCaseOptions.Default);
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Applied);
  Assert.IsFalse(TMinimalCaseStep.Names in mResult.Kept);
  Assert.IsFalse(mResult.Text.ToUpper.Contains('KUNDE'), mResult.Text);
  Assert.IsFalse(Contains(mResult.Text, 'Meier'), mResult.Text);
  Assert.IsTrue(Contains(mResult.Text, '{$I File1.inc}'), mResult.Text);
  Assert.IsTrue(Contains(mResult.Text, '{$IFDEF SYMBOL1}'), mResult.Text);
end;

procedure TMinimalCaseTests.KeepsDirectivesWhenTheRuleDependsOnThem;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build(cDirectives,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, '.Free;') and Contains(AText, '{$IFDEF KUNDE_MEIER}');
    end, nil,
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'TObject') or SameText(AName, 'Free');
    end, TMinimalCaseOptions.Default);
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Kept, 'Symbol steht noch da');
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Applied, 'Bezeichner sind neutral');
  Assert.IsTrue(Contains(mResult.Text, '{$IFDEF KUNDE_MEIER}'), mResult.Text);
  Assert.IsFalse(Contains(mResult.Text, 'FKunde'), mResult.Text);
end;

procedure TMinimalCaseTests.NeutralizesDirectivesWhenNamesStay;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build(cDirectives,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, 'FKunde.Free;') and Contains(AText, '{$IFDEF');
    end, nil, nil, TMinimalCaseOptions.Default);
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Kept, 'FKunde steht noch da');
  Assert.IsTrue(TMinimalCaseStep.Names in mResult.Applied, 'Symbol ist neutral');
  Assert.IsFalse(Contains(mResult.Text, 'KUNDE_MEIER'), mResult.Text);
end;

procedure TMinimalCaseTests.CountsLines;
begin
  Assert.AreEqual(0, TMinimalCase.LineCount(''));
  Assert.AreEqual(1, TMinimalCase.LineCount('a'));
  Assert.AreEqual(2, TMinimalCase.LineCount('a' + cNl + 'b'));
  Assert.AreEqual(2, TMinimalCase.LineCount('a' + cNl + 'b' + cNl));
end;

/// <summary>Stummel für einen Fall mit AUses im implementation-Abschnitt; seine Unit Basis deklariert TZaehler mit
/// einem Vorfahren aus System.Classes.</summary>
function StubsInImplementation(const AUses: string): string;
const
  cBase = 'unit Basis; interface uses System.Classes; type TZaehler = class(TComponent) end; implementation end.';
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cBase, 'Basis.pas', nil));
  Result := TMinimalCaseStubs.Substitute('unit Fall;' + cNl + 'interface' + cNl + 'implementation' + cNl +
    'uses ' + AUses + ';' + cNl + 'procedure P(AZ: TZaehler);' + cNl + 'begin' + cNl + 'end;' + cNl + 'end.', mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := SameText(AFileName, 'Basis.pas');
      AText := cBase;
    end);
end;

procedure TMinimalCaseTests.StubsOfOtherUnitsMakeTheCaseSelfContained;
const
  cOther =
    'unit Basis;' + cNl +
    'interface' + cNl +
    'uses System.Classes;' + cNl +
    'type' + cNl +
    '  TZaehler = class(TComponent)' + cNl +
    '  public' + cNl +
    '    function Next(AStep: Integer): Integer;' + cNl +
    '  end;' + cNl +
    '  TFarbe = (Rot, Gruen);' + cNl +
    'const' + cNl +
    '  cMax = 10;' + cNl +
    'implementation' + cNl +
    'function TZaehler.Next(AStep: Integer): Integer;' + cNl +
    'begin' + cNl +
    '  Result := AStep;' + cNl +
    'end;' + cNl +
    'end.' + cNl;
  cCase =
    'unit Fall;' + cNl +
    'interface' + cNl +
    'uses System.SysUtils, Basis;' + cNl +
    'implementation' + cNl +
    'procedure P(AZ: TZaehler);' + cNl +
    'begin' + cNl +
    '  if AZ.Next(cMax) = Rot then Exit;' + cNl +
    'end;' + cNl +
    'end.' + cNl;
var
  mIndex: ISymbolIndex;
  mText: string;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cOther, 'Basis.pas', nil));
  mText := TMinimalCaseStubs.Substitute(cCase, mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := SameText(AFileName, 'Basis.pas');
      AText := cOther;
    end);
  Assert.IsTrue(Contains(mText, 'TZaehler = class(TComponent)'), mText);
  Assert.IsTrue(Contains(mText, 'TFarbe = (Rot, Gruen)'), mText);
  Assert.IsTrue(Contains(mText, 'cMax = 10'), mText);
  Assert.IsTrue(Contains(mText, 'function TZaehler.Next'), 'leerer Rumpf: ' + mText);
  Assert.IsTrue(Contains(mText, 'System.Classes'), 'Bibliotheks-Unit des Stummels: ' + mText);
  Assert.AreEqual(1, CountOf(mText, 'uses'), 'ein uses ohne Basis: ' + mText);
  Assert.IsFalse(Contains(mText, ', Basis'), mText);
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)), mText);
  finally
    mTree.Free;
  end;
end;

procedure TMinimalCaseNeutralizerTests.RenamingGivesTheSameUnitTheSameName;
begin
  Assert.AreEqual('unit U1; interface uses {$IFDEF X}U2{$ELSE}U2, U3{$ENDIF}; implementation procedure A; begin ' +
    'U2.B; U3.C; U1.A; A.U3; end; end.',
    TMinimalCaseNeutralizer.RenameNames('unit Kunden; interface uses {$IFDEF X}Firma.Helfer{$ELSE}firma.helfer, ' +
    'Basis{$ENDIF}; implementation procedure Buche; begin Firma.Helfer.Tu; Basis.Lies; Kunden.Buche; Buche.Basis; ' +
    'end; end.', nil));
end;

procedure TMinimalCaseNeutralizerTests.UnitNamesDoNotHitOtherNames;
var
  mSource, mText: string;
  mIndex: Integer;
begin
  Assert.AreEqual('unit U2; interface uses U1, U3; implementation end.',
    TMinimalCaseNeutralizer.RenameNames('unit Kunden; interface uses U1, Helfer; implementation end.',
    function(const AName: string): Boolean
    begin
      Result := SameText(AName, 'U1');
    end));
  mSource := 'unit Kunden; interface implementation begin';
  for mIndex := 1 to 60 do
  begin
    mSource := mSource + ' Name' + IntToStr(mIndex) + ';';
  end;
  mText := TMinimalCaseNeutralizer.RenameNames(mSource + ' end.', nil);
  Assert.AreEqual(1, CountOf(mText, ' U1;'), mText);
end;

procedure TMinimalCaseTests.ReportsDiscardedStubs;
var
  mResult: TMinimalCaseResult;
begin
  mResult := TMinimalCase.Build(cCustomers,
    function(const AText: string): Boolean
    begin
      Result := Contains(AText, '.Free;') and not Contains(AText, 'Stummel');
    end,
    function(const AText: string): string
    begin
      Result := AText + '// Stummel';
    end, nil, TMinimalCaseOptions.Default);
  Assert.IsTrue(mResult.FiresStill);
  Assert.IsTrue(TMinimalCaseStep.Stubs in mResult.Kept, 'verworfen');
  Assert.IsFalse(TMinimalCaseStep.Stubs in mResult.Applied);
end;

procedure TMinimalCaseTests.StubsFollowTheNewUsesClause;
var
  mText: string;
begin
  mText := StubsInImplementation('Basis');
  Assert.IsTrue(Contains(mText, 'interface' + cNl + 'uses System.Classes;' + cNl + 'type' + cNl), mText);
  Assert.AreEqual(0, TTestSource.SyntaxErrors(mText), mText);
end;

procedure TMinimalCaseTests.StubsTakeTheirUnitIntoTheInterface;
var
  mText: string;
begin
  mText := StubsInImplementation('System.SysUtils, System.Classes, Basis');
  Assert.IsTrue(Contains(mText, 'interface' + cNl + 'uses System.Classes;' + cNl + 'type' + cNl), mText);
  Assert.IsTrue(Contains(mText, 'uses System.SysUtils;'), 'ohne doppeltes System.Classes: ' + mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TMinimalCaseCandidatesTests);
  TDUnitX.RegisterTestFixture(TMinimalCaseReducerTests);
  TDUnitX.RegisterTestFixture(TMinimalCaseNeutralizerTests);
  TDUnitX.RegisterTestFixture(TMinimalCaseTests);

end.
