unit Rules.Internals.Builtin.Exceptions.Tests;

// Tests für die Exception-Regeln (#277): je Regel ein positiver und ein negativer Fall;
// exception-in-destructor (#927). reraise-outside-handler (#985): Beispiel aus dem Issue,
// lokale Prozedur, anonyme Methode, finally, stille Fälle, Abschalten, Gruppe und Ausnahmen.
// exception-rewrapped (#3919): Treffer, Gegenbeispiele, Grenzfälle, Zusammenspiel mit generic-exception-raised.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExceptionRulesTests = class
  public
    [Test]
    procedure GenericExceptionReported;
    [Test]
    procedure OwnExceptionClassSilent;
    [Test]
    procedure CatchAllWithoutRaiseReportedWhenEnabled;
    [Test]
    procedure CatchAllWithRaiseOrSpecificSilent;
    [Test]
    procedure CatchAllBareExceptReported;
    [Test]
    procedure CatchAllReportersCountAsHandled;
    [Test]
    procedure CatchAllReportersOptionIsChecked;
    [Test]
    procedure CatchAllExceptionUseCountsWhenAllowed;
    [Test]
    procedure FreedInHandlerReported;
    [Test]
    procedure FreedAfterRaiseReported;
    [Test]
    procedure NoDoubleFreeSilent;
    [Test]
    procedure ExceptionInDestructorIssueExample;
    [Test]
    procedure ExceptionInDestructorVariants;
    [Test]
    procedure ExceptionInDestructorSilentCases;
    [Test]
    procedure ExceptHandlerOrderIssueExample;
    [Test]
    procedure ExceptHandlerOrderVariants;
    [Test]
    procedure ExceptHandlerOrderSilentCases;
    [Test]
    procedure ExceptHandlerOrderOffAndExclude;
    [Test]
    procedure ReraiseIssueExample;
    [Test]
    procedure ReraiseVariants;
    [Test]
    procedure ReraiseSilentCases;
    /// <summary>Eine beendete anonyme Methode vor dem raise E macht den Handler nicht still.</summary>
    [Test]
    procedure ReraiseAfterAnonymousMethod;
    [Test]
    procedure ReraiseOffAndExclude;
    [Test]
    procedure InheritedConstructorIssueExample;
    [Test]
    procedure InheritedConstructorVariants;
    [Test]
    procedure InheritedConstructorSilentCases;
    [Test]
    procedure InheritedConstructorOffAndExclude;
    /// <summary>Eine Hilfsroutine der Datei, die immer auslöst, zählt wie raise.</summary>
    [Test]
    procedure CatchAllRaisingHelperIsHandled;
    /// <summary>#4621: Ohne inherited im Destruktor nennt die Meldung keins.</summary>
    [Test]
    procedure ExceptionInDestructorWithoutInherited;
  end;

  [TestFixture]
  TReraiseOutsideHandlerTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure LocalRoutineAndAnonymousMethod;
    [Test]
    procedure HandlersAreSilent;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TExceptionRewrappedTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure CreateFmtAndToString;
    [Test]
    procedure SilentCases;
    [Test]
    procedure NoDoubleFindingWithGenericException;
    /// <summary>Steht die Meldung von exception-rewrapped nicht im Ergebnis (aus, unter der Mindestkonfidenz), meldet
    /// generic-exception-raised die Stelle selbst.</summary>
    [Test]
    procedure GenericExceptionReportsWithoutRewrapped;
    /// <summary>Unterdrückungen an der Stelle: nur exception-rewrapped, nur generic-exception-raised, beide.</summary>
    [Test]
    procedure SuppressionsDecideWhichFindingStays;
    [Test]
    procedure NestedHandlers;
    /// <summary>Nur ein raise in der anonymen Methode selbst läuft später; hinter ihrem end läuft es im Handler.
    /// </summary>
    [Test]
    procedure FinishedAnonymousMethodReports;
    /// <summary>In der anonymen Methode bleibt es still: auch hinter ihrer eigenen lokalen Routine, einem
    /// Verfahrenstyp als Variable und in einer zweiten anonymen Methode.</summary>
    [Test]
    procedure RaiseInAnonymousMethodIsSilent;
    /// <summary>Text, der beim Tippen mitten im Handler endet: Die Regeln lesen nicht hinter das letzte Token.
    /// </summary>
    [Test]
    [TestCase('Name am Ende', 'raise EMy.Create(E.Message); E')]
    [TestCase('Name in Klammern am Ende', 'raise EMy.Create(E')]
    [TestCase('Punkt am Ende', 'raise EMy.Create(E.')]
    [TestCase('Punkt und Kommentar', 'raise EMy.Create(E. // Rest')]
    [TestCase('Handlertyp mit Punkt und Kommentar', 'raise EMy.Create(E.Message); on F: System. // Rest')]
    procedure TextEndsInHandler(const AStatements: string);
    [Test]
    procedure OffAndExclude;
    /// <summary>Viele raise ohne einen Handler in der Datei: Die Handlerliste wird nur einmal gelesen.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyRaisesWithoutHandler;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Rules.Contract,
  Rules.Internals.Builtin.Exceptions,
  Rules.Internals.Builtin.Exceptions.ReraiseOutsideHandler,
  Rules.Internals.Builtin.Exceptions.InheritedConstructorAfterTry,
  Rules.Internals.Builtin.Exceptions.GenericExceptionRaised,
  Rules.Internals.Builtin.Exceptions.ExceptionObjects,
  Rules.Internals.Builtin.Exceptions.ExceptionInDestructor,
  Rules.Internals.Builtin.Exceptions.ExceptHandlerOrder,
  Rules.Internals.Builtin.Exceptions.CatchAllWithoutRaise,
  Rules.Internals.Builtin.Exceptions.Rewrapped,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Tests.Benchmark,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin.Exceptions.Shared,
  Atlas.Common.Severity.Contract;

const
  cCatchAllOn = '{ "rules": { "catch-all-without-raise": "warning" } }';
  cCatchAllReporters = '{ "rules": { "catch-all-without-raise": { "severity": "warning", ' +
    '"reporters": ["TAtlasGuard.*", "*Logger.Error"] } } }';

function InRoutine(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

{ TExceptionRulesTests }

procedure TExceptionRulesTests.GenericExceptionReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TGenericExceptionRaisedRule.Create,
    InRoutine('  raise Exception.Create(''Kunde fehlt'');'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  TRuleAssert.Reports(TGenericExceptionRaisedRule.Create,
    InRoutine('  raise System.SysUtils.Exception.CreateFmt(''%d'', [N]);'));
  // Gleich wieder gefangen, nur für den Stack im Protokoll (#1109).
  TRuleAssert.Silent(TGenericExceptionRaisedRule.Create, InRoutine('  try'#10 +
    '    raise Exception.Create(''Stack'');'#10'  except'#10'    on E: Exception do'#10'      Log(E.StackTrace);'#10 +
    '  end;'));
  // Ein except, der nur andere Klassen fängt, lässt sie durch.
  TRuleAssert.Reports(TGenericExceptionRaisedRule.Create, InRoutine('  try'#10 +
    '    raise Exception.Create(''x'');'#10'  except'#10'    on E: EConvertError do'#10'      Log(E.Message);'#10 +
    '  end;'));
end;

procedure TExceptionRulesTests.OwnExceptionClassSilent;
begin
  TRuleAssert.Silent(TGenericExceptionRaisedRule.Create,
    InRoutine('  raise EKundeFehlt.Create(''Kunde fehlt'');'#10 +
    '  raise EArgumentException.Create(''X'');'#10'  raise;'));
end;

procedure TExceptionRulesTests.CatchAllWithoutRaiseReportedWhenEnabled;
const
  cSource = '  try'#10'    Save;'#10'  except'#10'    on E: Exception do'#10'      Log(E.Message);'#10'  end;';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Ohne Profil für Bibliothekscode aus.
  TRuleAssert.Silent(TCatchAllWithoutRaiseRule.Create, InRoutine(cSource));
  mFindings := TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create, InRoutine(cSource), cCatchAllOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
end;

procedure TExceptionRulesTests.CatchAllWithRaiseOrSpecificSilent;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    InRoutine('  try Save; except on E: Exception do begin Log(E.Message); raise; end; end;'#10 +
    '  try Save; except on E: EInOutError do Log(E.Message); end;'), cCatchAllOn))));
end;

procedure TExceptionRulesTests.CatchAllBareExceptReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  // except ohne on fängt alles wie on Exception do; gemeldet wird das except.
  mFindings := TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    InRoutine('  try'#10'    Save;'#10'  except'#10'    Result := False;'#10'  end;'), cCatchAllOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  // Mit raise, mit AcquireExceptionObject (weitergereicht), leer (das meldet empty-except) oder mit on-Handler für
  // eine bestimmte Klasse: still.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    InRoutine('  try Save; except Undo; raise; end;'#10'  try Save; except end;'#10 +
    '  try Save; except on Exception do FFailure := Exception(AcquireExceptionObject); end;'#10 +
    '  try Save; except { Kommentar } end;'#10'  try Save; except on EInOutError do Undo; end;'), cCatchAllOn))));
end;

procedure TExceptionRulesTests.CatchAllReportersCountAsHandled;
begin
  // Ein Block, der eine Routine aus reporters aufruft, meldet den Fehler und gilt als behandelt.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    InRoutine('  try Save; except on E: Exception do TAtlasGuard.Report(TAtlasFeature.Menu, E); end;'#10 +
    '  try Save; except on E: Exception do begin Result := False; FLogger.Error(E.Message); end; end;'#10 +
    '  try Save; except Result := False; Atlas.Core.TAtlasGuard.Log(''x''); end;'#10 +
    '  try Save; except Result := False; tatlasguard.LogCurrent; end;'), cCatchAllReporters))));
  // Andere Aufrufe, E.Message oder ein Name, der nur ähnlich beginnt, zählen nicht.
  Assert.AreEqual(3, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    InRoutine('  try Save; except on E: Exception do ShowMessage(E.Message); end;'#10 +
    '  try Save; except on E: Exception do FLogger.Info(E.Message); end;'#10 +
    '  try Save; except TAtlasGuardian.Report(1); end;'), cCatchAllReporters))));
  // Ohne die Option gilt kein Aufruf als Meldung.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    InRoutine('  try Save; except on E: Exception do TAtlasGuard.Report(TAtlasFeature.Menu, E); end;'),
    cCatchAllOn))));
end;

procedure TExceptionRulesTests.CatchAllExceptionUseCountsWhenAllowed;
const
  cAllowUse = '{ "rules": { "catch-all-without-raise": { "severity": "warning", "allowExceptionUse": true } } }';
  cSource = '  try Save; except on E: Exception do AError := E.Message; end;'#10 +
    '  try Save; except on E: Exception do Show(E); end;'#10 +
    '  try Save; except on E: Exception do Result := False; end;'#10 +
    '  try Save; except on Exception do Result := False; end;'#10 +
    '  try Save; except on E: Exception do Result := Other.E; end;';
begin
  // Ohne die Option zählt das Lesen der Ausnahme nicht.
  Assert.AreEqual(5, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create, InRoutine(cSource),
    cCatchAllOn))));
  // Mit der Option gehen E.Message und E weiter; ungelesenes E, ein Handler ohne Namen und Other.E nicht.
  Assert.AreEqual(3, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create, InRoutine(cSource),
    cAllowUse))));
end;

procedure TExceptionRulesTests.CatchAllReportersOptionIsChecked;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TConfigurationParser.Parse(cCatchAllReporters, mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'reporters ist eine bekannte Liste von Texten');
  TConfigurationParser.Parse('{ "rules": { "catch-all-without-raise": { "reporters": "TAtlasGuard.*" } } }', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"reporters" muss eine Liste von Texten sein', mIssues[0].Message);
  mIssues := nil;
end;

procedure TExceptionRulesTests.FreedInHandlerReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TExceptionFreedRule.Create,
    InRoutine('  try Save; except on E: Exception do begin Log(E.Message); E.Free; end; end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  TRuleAssert.Reports(TExceptionFreedRule.Create,
    InRoutine('  try Save; except on Fehler: EInOutError do FreeAndNil(Fehler); end;'));
end;

procedure TExceptionRulesTests.FreedAfterRaiseReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TExceptionFreedRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure P;'#10'var'#10'  E: EKunde;'#10'begin'#10'  E := EKunde.Create(''X'');'#10'  try'#10 +
    '    raise E;'#10'  finally'#10'    E.Free;'#10'  end;'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(11, mFindings[0].Range.StartPos.Line);
end;

procedure TExceptionRulesTests.NoDoubleFreeSilent;
begin
  TRuleAssert.Silent(TExceptionFreedRule.Create,
    InRoutine('  try Save; except on E: Exception do Log(E.Message); end;'#10 +
    '  Liste.Free;'#10'  raise EKunde.Create(''X'');'));
  TRuleAssert.Silent(TExceptionFreedRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure A;'#10'begin'#10'  raise E;'#10'end;'#10'procedure B;'#10'begin'#10'  E.Free;'#10'end;'#10'end.');
end;

function Sitzung(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TSitzung = class'#10'    FOffen: Boolean;'#10 +
    '    destructor Destroy; override;'#10'  end;'#10'implementation'#10'destructor TSitzung.Destroy;'#10 +
    'begin'#10 + ABody + #10'end;'#10'end.';
end;

procedure TExceptionRulesTests.ExceptionInDestructorIssueExample;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TExceptionInDestructorRule.Create, Sitzung('  if FOffen then'#10 +
    '    raise ESitzung.Create(''Sitzung noch offen'');'#10'  inherited;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('raise im Destruktor: inherited Destroy läuft nicht mehr, Felder bleiben liegen.',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(11, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(4, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Korrigiert: Zustand protokollieren statt auslösen.
  TRuleAssert.Silent(TExceptionInDestructorRule.Create, Sitzung('  if FOffen then'#10 +
    '    Schliessen;'#10'  inherited;'));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TExceptionInDestructorRule.Create,
    Sitzung('  raise ESitzung.Create(''x'');'), '{"rules": {"exception-in-destructor": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TExceptionInDestructorRule.Create,
    Sitzung('  raise ESitzung.Create(''x'');'), '{"rules": {"exception-in-destructor": {"exclude": ["Alt/*.pas"]}}}',
    'Alt/U.pas'))));
end;

procedure TExceptionRulesTests.ExceptionInDestructorVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Nach inherited, im finally, erneutes raise im except-Teil, class destructor.
  mFindings := TRuleAssert.Findings(TExceptionInDestructorRule.Create, Sitzung('  try'#10'    Speichern;'#10 +
    '  finally'#10'    inherited;'#10'  end;'#10'  if FOffen then'#10'    raise ESitzung.Create(''x'');'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('raise im Destruktor: die Ausnahme verlässt Destroy, der Aufrufer erwartet eine Freigabe ohne ' +
    'Ausnahme.', mFindings[0].Message);
  TRuleAssert.Reports(TExceptionInDestructorRule.Create, Sitzung('  try'#10'    Speichern;'#10'  finally'#10 +
    '    raise ESitzung.Create(''x'');'#10'  end;'));
  TRuleAssert.Reports(TExceptionInDestructorRule.Create, Sitzung('  try'#10'    Speichern;'#10'  except'#10 +
    '    Protokoll;'#10'    raise;'#10'  end;'));
  TRuleAssert.Reports(TExceptionInDestructorRule.Create, 'unit U;'#10'interface'#10'type'#10'  TListe = class'#10 +
    '    class destructor Destroy;'#10'  end;'#10'implementation'#10'class destructor TListe.Destroy;'#10 +
    'begin'#10'  raise EListe.Create(''x'');'#10'end;'#10'end.');
end;

procedure TExceptionRulesTests.ExceptionInDestructorSilentCases;
begin
  // Abgefangen im try-Teil, andere Methode, eingebettete Routine und anonyme Methode.
  TRuleAssert.Silent(TExceptionInDestructorRule.Create, Sitzung('  try'#10'    if FOffen then'#10 +
    '      raise ESitzung.Create(''x'');'#10'  except'#10'    on E: ESitzung do'#10'      Protokoll(E);'#10'  end;'#10 +
    '  inherited;'));
  TRuleAssert.Silent(TExceptionInDestructorRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure TSitzung.Schliessen;'#10'begin'#10'  raise ESitzung.Create(''x'');'#10'end;'#10'end.');
  TRuleAssert.Silent(TExceptionInDestructorRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'destructor TSitzung.Destroy;'#10'  procedure Pruefen;'#10'  begin'#10'    raise ESitzung.Create(''x'');'#10 +
    '  end;'#10'begin'#10'  FAufgabe := procedure'#10'    begin'#10'      raise ESitzung.Create(''x'');'#10 +
    '    end;'#10'  inherited;'#10'end;'#10'end.');
end;

function Handler(const AHandlers: string): string;
begin
  Result := InRoutine('  try'#10'    Wert := StrToInt(Text);'#10'  except'#10 + AHandlers + '  end;');
end;

procedure TExceptionRulesTests.ExceptHandlerOrderIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Handler('    on E: Exception do'#10'      Protokoll(E.Message);'#10 +
    '    on E: EConvertError do'#10'      ShowMessage(''Ungültige Zahl'');'#10);
  mFindings := TRuleAssert.Findings(TExceptHandlerOrderRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('except-handler-order', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('Nie erreicht: EConvertError ist ein Nachfahr von Exception, das schon in Zeile 9 behandelt wird.',
    mFindings[0].Message);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('on EConvertError vor on Exception verschieben', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Handler('    on E: EConvertError do'#10'      ShowMessage(''Ungültige Zahl'');'#10 +
    '    on E: Exception do'#10'      Protokoll(E.Message);'#10), mFixed);
  TRuleAssert.Silent(TExceptHandlerOrderRule.Create, mFixed);
end;

procedure TExceptionRulesTests.ExceptHandlerOrderVariants;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Doppelter Handler: keine Korrektur.
  mFindings := TRuleAssert.Findings(TExceptHandlerOrderRule.Create, Handler('    on E: EConvertError do'#10 +
    '      Protokoll(E.Message);'#10'    on EConvertError do'#10'      Abbrechen;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Nie erreicht: EConvertError wird schon in Zeile 9 behandelt.', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Bekannte Hierarchie über zwei Stufen; letzter Handler ohne Semikolon, danach else.
  mSource := Handler('    on E: EStreamError do'#10'      Protokoll(E.Message);'#10 +
    '    on E: EFOpenError do'#10'      begin'#10'        Abbrechen;'#10'      end'#10'  else'#10'    raise;'#10);
  mFindings := TRuleAssert.Findings(TExceptHandlerOrderRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Nie erreicht: EFOpenError ist ein Nachfahr von EStreamError, das schon in Zeile 9 behandelt wird.',
    mFindings[0].Message);
  Assert.AreEqual(Handler('    on E: EFOpenError do'#10'      begin'#10'        Abbrechen;'#10'      end;'#10 +
    '    on E: EStreamError do'#10'      Protokoll(E.Message);'#10'  else'#10'    raise;'#10),
    TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  // Eigene Hierarchie aus der Unit, TObject, geschachteltes try.
  mFindings := TRuleAssert.Findings(TExceptHandlerOrderRule.Create, 'unit U;'#10'interface'#10'type'#10 +
    '  EBasis = class(Exception);'#10'  EKunde = class(EBasis);'#10'implementation'#10'procedure P;'#10'begin'#10 +
    '  try'#10'    try'#10'      Laden;'#10'    except'#10'      on EBasis do Abbrechen;'#10 +
    '      on E: EKunde do Melden(E);'#10'    end;'#10'  except'#10'    on TObject do Abbrechen;'#10 +
    '    on E: Exception do Melden(E);'#10'  end;'#10'end;'#10'end.');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Nie erreicht: Exception ist ein Nachfahr von TObject, das schon in Zeile 17 behandelt wird.',
    mFindings[1].Message);
  Assert.AreEqual('Nie erreicht: EKunde ist ein Nachfahr von EBasis, das schon in Zeile 13 behandelt wird.',
    mFindings[0].Message);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  // Beide Handler in einer Zeile: gemeldet, aber ohne Korrektur.
  mFindings := TRuleAssert.Findings(TExceptHandlerOrderRule.Create, Handler(
    '    on Exception do Abbrechen; on SysUtils.EConvertError do Melden;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('EIntError', TExceptHandlerOrderRule.KnownParent('ERangeError'));
  Assert.AreEqual('', TExceptHandlerOrderRule.KnownParent('EFremd'));
end;

procedure TExceptionRulesTests.ExceptHandlerOrderSilentCases;
begin
  // Speziell vor allgemein, unverwandte Klassen, unbekannte Klassen untereinander, Exception nach TObject-fremdem.
  TRuleAssert.Silent(TExceptHandlerOrderRule.Create, Handler('    on E: EConvertError do'#10'      Melden;'#10 +
    '    on E: EInOutError do'#10'      Melden;'#10'    on E: EFremd do'#10'      Melden;'#10 +
    '    on E: EAnders do'#10'      Melden;'#10'    on E: Exception do'#10'      Protokoll(E.Message);'#10));
  TRuleAssert.Silent(TExceptHandlerOrderRule.Create, Handler('    on E: EDivByZero do Melden;'#10 +
    '    on E: EMathError do Melden;'#10'    on E: EIntError do Melden;'#10));
  TRuleAssert.Silent(TExceptHandlerOrderRule.Create, Handler('    Protokoll;'#10));
end;

procedure TExceptionRulesTests.ExceptHandlerOrderOffAndExclude;
var
  mSource: string;
begin
  mSource := Handler('    on Exception do Abbrechen;'#10'    on EConvertError do Melden;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TExceptHandlerOrderRule.Create, mSource,
    '{"rules": {"except-handler-order": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TExceptHandlerOrderRule.Create, mSource,
    '{"rules": {"except-handler-order": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

procedure TExceptionRulesTests.ReraiseIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Handler('    on E: EDatenbank do'#10'    begin'#10'      Protokoll(E.Message);'#10'      raise E;'#10 +
    '    end;'#10);
  mFindings := TRuleAssert.Findings(TReraiseExceptionObjectRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('reraise-exception-object', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('raise E löst das Objekt neu aus: Absprungstelle (ExceptAddr) und Aufrufliste zeigen danach auf ' +
    'diesen Handler statt auf den ursprünglichen Fehler; raise; wirft die Exception unverändert weiter.',
    mFindings[0].Message);
  Assert.AreEqual(11, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(13, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual('raise E; durch raise; ersetzen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Handler('    on E: EDatenbank do'#10'    begin'#10'      Protokoll(E.Message);'#10 +
    '      raise;'#10'    end;'#10), mFixed);
  TRuleAssert.Silent(TReraiseExceptionObjectRule.Create, mFixed);
end;

procedure TExceptionRulesTests.ReraiseVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Ohne begin, vor else, im inneren try, mit at (ohne Korrektur), anderer Name.
  mFindings := TRuleAssert.Findings(TReraiseExceptionObjectRule.Create, Handler(
    '    on Fehler: EConvertError do raise Fehler'#10'  else'#10'    raise;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFindings := TRuleAssert.Findings(TReraiseExceptionObjectRule.Create, Handler(
    '    on E: Exception do'#10'    begin'#10'      try'#10'        Aufraeumen;'#10'      except'#10 +
    '        on F: EInOutError do'#10'          raise E;'#10'      end;'#10'      raise E at ReturnAddress;'#10 +
    '    end;'#10));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[1].Fixes)));
end;

procedure TExceptionRulesTests.ReraiseSilentCases;
begin
  // raise;, neue Exception, Handler ohne Namen, AcquireExceptionObject, neu zugewiesen, anonyme Methode, außerhalb.
  TRuleAssert.Silent(TReraiseExceptionObjectRule.Create, Handler('    on E: EDatenbank do'#10'      raise;'#10 +
    '    on E: EConvertError do'#10'      raise EEingabe.Create(E.Message);'#10'    on EInOutError do'#10 +
    '      raise E;'#10));
  TRuleAssert.Silent(TReraiseExceptionObjectRule.Create, Handler('    on E: EDatenbank do'#10'    begin'#10 +
    '      AcquireExceptionObject;'#10'      Merken(E);'#10'      raise E;'#10'    end;'#10));
  TRuleAssert.Silent(TReraiseExceptionObjectRule.Create, Handler('    on E: EDatenbank do'#10'    begin'#10 +
    '      E := EDatenbank.Create(''Neu'');'#10'      raise E;'#10'    end;'#10));
  TRuleAssert.Silent(TReraiseExceptionObjectRule.Create, Handler('    on E: EDatenbank do'#10 +
    '      TThread.Queue(nil, procedure begin raise E; end);'#10));
  TRuleAssert.Silent(TReraiseExceptionObjectRule.Create, InRoutine('  E := EDatenbank.Create(''x'');'#10 +
    '  raise E;'));
end;

procedure TExceptionRulesTests.ReraiseAfterAnonymousMethod;
begin
  Assert.AreEqual(1, TRuleAssert.FindingCount(TReraiseExceptionObjectRule.Create,
    Handler('    on E: EDatenbank do'#10'    begin'#10'      TThread.Synchronize(nil, procedure begin Anzeigen; end);'#10 +
    '      raise E;'#10'    end;'#10)));
end;

procedure TExceptionRulesTests.ReraiseOffAndExclude;
var
  mSource: string;
begin
  mSource := Handler('    on E: EDatenbank do'#10'      raise E;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TReraiseExceptionObjectRule.Create, mSource,
    '{"rules": {"reraise-exception-object": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TReraiseExceptionObjectRule.Create, mSource,
    '{"rules": {"reraise-exception-object": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

{ TReraiseOutsideHandlerTests }

function Import(const AStatements: string): string;
begin
  Result := 'unit Importe;'#10'interface'#10'implementation'#10'procedure TImport.Abbrechen;'#10'begin'#10 +
    AStatements + 'end;'#10'end.';
end;

{ TReraiseOutsideHandlerTests }

procedure TReraiseOutsideHandlerTests.IssueExample;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TReraiseOutsideHandlerRule.Create,
    Import('  Protokoll.Fehler(''Import abgebrochen'');'#10'  raise;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('reraise-outside-handler', mFindings[0].RuleId);
  Assert.AreEqual('raise ohne Argument ist nur in einem except-Block erlaubt (wie E2145).', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(7, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TReraiseOutsideHandlerTests.LocalRoutineAndAnonymousMethod;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Lokale Prozedur, die aus dem Handler gerufen wird, raise im finally und in einer anonymen Methode.
  mFindings := TRuleAssert.Findings(TReraiseOutsideHandlerRule.Create,
    'unit Importe;'#10'interface'#10'implementation'#10'procedure TImport.Laden;'#10 +
    '  procedure Weiterwerfen;'#10'  begin'#10'    raise;'#10'  end;'#10'begin'#10'  try'#10'    Lesen;'#10 +
    '  except'#10'    Weiterwerfen;'#10'  end;'#10'  try'#10'    Lesen;'#10'  finally'#10'    raise;'#10'  end;'#10 +
    '  Ausfuehren(procedure begin raise; end);'#10'end;'#10'end.');
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(17, mFindings[1].Range.StartPos.Line);
  Assert.AreEqual(19, mFindings[2].Range.StartPos.Line);
end;

procedure TReraiseOutsideHandlerTests.HandlersAreSilent;
begin
  // raise; in on-Handlern, im else-Teil, im except ohne Handler, verschachtelt in try und if, raise mit Objekt;
  // anonyme Methode im except (unklar) und Parserfehler.
  TRuleAssert.Silent(TReraiseOutsideHandlerRule.Create,
    Import('  try'#10'    Lesen;'#10'  except'#10'    on E: EDatenbank do'#10'      raise;'#10 +
    '    on E: EConvertError do'#10'    begin'#10'      Protokoll(E.Message);'#10'      raise;'#10'    end;'#10 +
    '  else'#10'    raise;'#10'  end;'#10'  try'#10'    Lesen;'#10'  except'#10'    try'#10'      Aufraeumen;'#10 +
    '    finally'#10'      if Fertig then'#10'        raise;'#10'    end;'#10'  end;'#10 +
    '  raise EImport.Create(''Abbruch'');'#10 +
    '  try'#10'    Lesen;'#10'  except'#10'    TThread.Synchronize(nil, procedure begin raise; end);'#10'  end;'#10));
  TRuleAssert.Silent(TReraiseOutsideHandlerRule.Create, Import('  if then'#10'  raise;'#10));
end;

procedure TReraiseOutsideHandlerTests.OffAndExclude;
const
  cStatements = '  raise;'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TReraiseOutsideHandlerRule.Create, Import(cStatements),
    '{"rules": {"reraise-outside-handler": "off"}}', 'Importe.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TReraiseOutsideHandlerRule.Create, Import(cStatements),
    '{"rules": {"group:compiler": "off"}}', 'Importe.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TReraiseOutsideHandlerRule.Create, Import(cStatements),
    '{"rules": {"reraise-outside-handler": {"exclude": ["Alt/*.pas"]}}}', 'Alt/Importe.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TReraiseOutsideHandlerRule.Create, Import(cStatements),
    '{"rules": {"reraise-outside-handler": {"exclude": ["Alt/*.pas"]}}}', 'Neu/Importe.pas'))));
end;

function Dienst(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TDienst = class(TBasis)'#10'  private'#10 +
    '    FListe: TObject;'#10'  public'#10'    constructor Create;'#10'  end;'#10'implementation'#10 +
    'constructor TDienst.Create;'#10'begin'#10 + ABody + 'end;'#10'end.';
end;

procedure TExceptionRulesTests.InheritedConstructorIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Dienst('  try'#10'    inherited Create;'#10'    FListe := TObject.Create;'#10'  except'#10 +
    '    FListe.Free;'#10'    raise;'#10'  end;'#10);
  mFindings := TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('inherited-constructor-after-try', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('try vor dem Aufruf des geerbten Konstruktors; Self ist noch nicht initialisiert (wie H2505).',
    mFindings[0].Message);
  Assert.AreEqual(12, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(5, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('inherited Create vor try ziehen', mFindings[0].Fixes[0].Title);
  Assert.IsTrue(mFindings[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Dienst('  inherited Create;'#10'  try'#10'    FListe := TObject.Create;'#10'  except'#10 +
    '    FListe.Free;'#10'    raise;'#10'  end;'#10), mFixed);
  TRuleAssert.Silent(TInheritedConstructorAfterTryRule.Create, mFixed);
end;

procedure TExceptionRulesTests.InheritedConstructorVariants;
var
  mFindings: TArray<TRuleFinding>;
  mFixed: string;
begin
  // inherited ohne Namen, auf derselben Zeile wie try.
  mFindings := TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create,
    Dienst('  try inherited;'#10'    FListe := TObject.Create;'#10'  finally'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('inherited vor try ziehen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(Dienst('  try inherited;'#10'    FListe := TObject.Create;'#10 +
    '  finally'#10'  end;'#10), mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Dienst('  inherited;'#10'  try'#10'    FListe := TObject.Create;'#10'  finally'#10'  end;'#10),
    mFixed);
  // Nicht die erste Anweisung: Meldung ohne Korrektur.
  mFindings := TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create,
    Dienst('  try'#10'    FListe := nil;'#10'    inherited Create;'#10'  finally'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Mit Argumenten, CreateNeu; verschachtelt nur das äußere try.
  mFindings := TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create,
    Dienst('  try'#10'    try'#10'      inherited CreateNeu(nil);'#10'    finally'#10'    end;'#10 +
    '  except'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(12, mFindings[0].Range.StartPos.Line);
  // {$IFDEF}: Nur der Zweig, in dem inherited im try steht.
  mFindings := TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create,
    Dienst('{$IFDEF ALT}'#10'  try'#10'    inherited Create;'#10'  finally'#10'  end;'#10'{$ELSE}'#10 +
    '  inherited Create;'#10'  try'#10'  finally'#10'  end;'#10'{$ENDIF}'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(13, mFindings[0].Range.StartPos.Line);
end;

procedure TExceptionRulesTests.InheritedConstructorSilentCases;
begin
  // Korrekte Form, kein inherited, anderer geerbter Aufruf, inherited vor try im anderen Zweig.
  TRuleAssert.Silent(TInheritedConstructorAfterTryRule.Create, Dienst('  inherited Create;'#10'  try'#10 +
    '    FListe := TObject.Create;'#10'  except'#10'    raise;'#10'  end;'#10));
  TRuleAssert.Silent(TInheritedConstructorAfterTryRule.Create, Dienst('  try'#10 +
    '    FListe := TObject.Create;'#10'  finally'#10'  end;'#10));
  TRuleAssert.Silent(TInheritedConstructorAfterTryRule.Create, Dienst('  inherited Create;'#10'  try'#10 +
    '    inherited Laden;'#10'  finally'#10'  end;'#10));
  TRuleAssert.Silent(TInheritedConstructorAfterTryRule.Create, Dienst('{$IFDEF ALT}'#10 +
    '  inherited Create;'#10'{$ELSE}'#10'  inherited Create(nil);'#10'{$ENDIF}'#10'  try'#10 +
    '    inherited Laden;'#10'  finally'#10'  end;'#10));
  // try in eingebetteter Routine und anonymer Methode, Methode statt Konstruktor, class constructor.
  TRuleAssert.Silent(TInheritedConstructorAfterTryRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'constructor TDienst.Create;'#10'  procedure Pruefen;'#10'  begin'#10'    try'#10'    finally'#10'    end;'#10 +
    '  end;'#10'begin'#10'  FAufgabe := procedure'#10'    begin'#10'      try'#10'      finally'#10'      end;'#10 +
    '    end;'#10'  inherited Create;'#10'end;'#10'procedure TDienst.Neu;'#10'begin'#10'  try'#10 +
    '    inherited Create;'#10'  finally'#10'  end;'#10'end;'#10'class constructor TDienst.Create;'#10'begin'#10 +
    '  try'#10'    inherited;'#10'  finally'#10'  end;'#10'end;'#10'end.');
end;

procedure TExceptionRulesTests.InheritedConstructorOffAndExclude;
var
  mSource: string;
begin
  mSource := Dienst('  try'#10'    inherited Create;'#10'  finally'#10'  end;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create, mSource,
    '{"rules": {"inherited-constructor-after-try": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedConstructorAfterTryRule.Create, mSource,
    '{"rules": {"inherited-constructor-after-try": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

{ TExceptionRewrappedTests }

// exception-rewrapped ist experimentell (nur strict) und ohne Schweregrad unter rules aus.
const
  cRewrappedOn = '{"rules": {"exception-rewrapped": "hint"}}';

function Rewrapped(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TExceptionRewrappedRule.Create, ASource, cRewrappedOn);
end;

procedure TExceptionRewrappedTests.IssueExample;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Rewrapped(Handler('    on E: EFOpenError do'#10 +
    '      raise EConfigError.Create(''Konfiguration: '' + E.Message);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('exception-rewrapped', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual('Die neue Ausnahme verliert Klasse und Aufrufstapel von E (EFOpenError). ' +
    'Exception.RaiseOuterException(…) verwenden, dann bleibt E als InnerException erhalten, oder mit raise; ' +
    'weiterwerfen.', mFindings[0].Message);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Character);
end;

procedure TExceptionRewrappedTests.CreateFmtAndToString;
begin
  Assert.AreEqual(1, Integer(Length(Rewrapped(Handler('    on Fehler: EConvertError do'#10 +
    '      raise Daten.EImport.CreateFmt(''Zeile %d: %s'', [Zeile, Fehler.Message]);'#10)))));
  Assert.AreEqual(1, Integer(Length(Rewrapped(Handler('    on E: Exception do'#10'    begin'#10 +
    '      Aufraeumen;'#10'      raise EImport.CreateResFmt(@sFehler, [E.ToString]);'#10'    end;'#10)))));
end;

procedure TExceptionRewrappedTests.SilentCases;
begin
  // raise;, RaiseOuterException, E an die neue Ausnahme, E an den Logger, Protokollaufruf, ohne E.Message,
  // Handler ohne Namen, anonyme Methode, außerhalb eines Handlers.
  Assert.AreEqual(0, Integer(Length(Rewrapped(Handler('    on E: EFOpenError do'#10'      raise;'#10 +
    '    on E: EConvertError do'#10 +
    '      Exception.RaiseOuterException(EConfigError.Create(''Konfiguration: '' + E.Message));'#10 +
    '    on E: EInOutError do'#10'      raise EConfigError.Create(E.Message, E);'#10)))));
  Assert.AreEqual(0, Integer(Length(Rewrapped(Handler('    on E: Exception do'#10'    begin'#10 +
    '      FLogger.Error(E, ''Konfiguration'');'#10'      raise EConfigError.Create(E.Message);'#10 +
    '    end;'#10)))));
  Assert.AreEqual(0, Integer(Length(Rewrapped(Handler('    on E: Exception do'#10'    begin'#10 +
    '      LogError(''Konfiguration: '' + E.Message);'#10'      raise EConfigError.Create(E.Message);'#10 +
    '    end;'#10)))));
  Assert.AreEqual(0, Integer(Length(Rewrapped(Handler('    on E: EFOpenError do'#10 +
    '      raise EConfigError.Create(''Konfiguration nicht lesbar'');'#10'    on EInOutError do'#10 +
    '      raise EConfigError.Create(''Platte'');'#10'    on E: EConvertError do'#10 +
    '      TThread.Queue(nil, procedure begin raise EImport.Create(E.Message); end);'#10)))));
  Assert.AreEqual(0, Integer(Length(Rewrapped(InRoutine('  raise EImport.Create(E.Message);')))));
end;

/// <summary>Befunde von generic-exception-raised und exception-rewrapped aus einem gemeinsamen Lauf.</summary>
function BothRules(const ASource, AConfig: string): TArray<TRuleFinding>;
var
  mRules: TArray<IRule>;
begin
  SetLength(mRules, 2);
  mRules[0] := TGenericExceptionRaisedRule.Create;
  mRules[1] := TExceptionRewrappedRule.Create;
  Result := TRuleAssert.FindingsOfAll(mRules, ASource, AConfig);
end;

procedure TExceptionRewrappedTests.NoDoubleFindingWithGenericException;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Handler('    on E: EFOpenError do'#10'      raise Exception.Create(''Konfiguration: '' + E.Message);'#10);
  mFindings := BothRules(mSource, cRewrappedOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('exception-rewrapped', mFindings[0].RuleId);
  Assert.IsTrue(mFindings[0].Message.EndsWith(
    ' Die neue Klasse Exception ist außerdem zu allgemein (generic-exception-raised).'));
  // Ohne Umpacken bleibt es bei generic-exception-raised.
  TRuleAssert.Reports(TGenericExceptionRaisedRule.Create,
    Handler('    on E: EFOpenError do'#10'      raise Exception.Create(''Konfiguration'');'#10));
end;

procedure TExceptionRewrappedTests.GenericExceptionReportsWithoutRewrapped;
const
  cConfigs: array[0..1] of string = ('{"rules": {"exception-rewrapped": "off"}}', '{"minConfidence": "high"}');
var
  mConfig: string;
  mFindings: TArray<TRuleFinding>;
begin
  for mConfig in cConfigs do
  begin
    mFindings := BothRules(Handler('    on E: EFOpenError do'#10 +
      '      raise Exception.Create(''Konfiguration: '' + E.Message);'#10), mConfig);
    Assert.AreEqual(1, Integer(Length(mFindings)), mConfig);
    Assert.AreEqual('generic-exception-raised', mFindings[0].RuleId, mConfig);
  end;
end;

procedure TExceptionRewrappedTests.SuppressionsDecideWhichFindingStays;
const
  cIgnored: array[0..2] of string = ('exception-rewrapped', 'generic-exception-raised',
    'exception-rewrapped, generic-exception-raised');
  cLeft: array[0..2] of string = ('generic-exception-raised', 'exception-rewrapped', '');
var
  mIndex: Integer;
  mFinding: TRuleFinding;
  mIds: string;
begin
  for mIndex := Low(cIgnored) to High(cIgnored) do
  begin
    mIds := '';
    for mFinding in BothRules(Handler('    on E: EFOpenError do'#10 +
      '      raise Exception.Create(''Konfiguration: '' + E.Message); // lsp-ignore: ' + cIgnored[mIndex] + #10),
      cRewrappedOn) do
    begin
      mIds := Trim(mIds + ' ' + mFinding.RuleId);
    end;
    Assert.AreEqual(cLeft[mIndex], mIds, cIgnored[mIndex]);
  end;
end;

procedure TExceptionRewrappedTests.NestedHandlers;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Ein innerer Handler mit demselben Namen verdeckt das äußere E: gemeldet wird die innere Ausnahme, einmal.
  mFindings := Rewrapped(Handler('    on E: EFOpenError do'#10'      try'#10'        Wiederholen;'#10 +
    '      except'#10'        on E: EInOutError do'#10'          raise EConfigError.Create(E.Message);'#10 +
    '      end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, '(EInOutError)');
  // Das äußere E in einem inneren except ohne Handler geht ebenso verloren.
  mFindings := Rewrapped(Handler('    on E: EFOpenError do'#10'      try'#10'        Wiederholen;'#10 +
    '      except'#10'        raise EConfigError.Create(E.Message);'#10'      end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, '(EFOpenError)');
end;

procedure TExceptionRewrappedTests.FinishedAnonymousMethodReports;
const
  cBefore: array[0..3] of string = (
    'TThread.Synchronize(nil, procedure begin Anzeigen; end);',
    'Ausfuehren(function: Integer var X: Integer; begin if A then begin X := 1; end; Result := X; end);',
    'Ausfuehren(procedure procedure Innen; begin Anzeigen; end; begin Innen; end, procedure begin end);',
    'Ausfuehren(procedure var F: procedure; begin try F; except case A of 1: F; end; end; end);');
var
  mBefore: string;
begin
  for mBefore in cBefore do
  begin
    Assert.AreEqual(1, Integer(Length(Rewrapped(Handler('    on E: EConvertError do'#10'    begin'#10'      ' + mBefore +
      #10'      raise EImport.Create(E.Message);'#10'    end;'#10)))), mBefore);
  end;
end;

procedure TExceptionRewrappedTests.RaiseInAnonymousMethodIsSilent;
const
  cMethods: array[0..3] of string = (
    'procedure begin Anzeigen; raise EImport.Create(E.Message); end',
    'procedure procedure Innen; begin Anzeigen; end; begin Innen; raise EImport.Create(E.Message); end',
    'procedure var F: procedure; begin F; raise EImport.Create(E.Message); end',
    'procedure begin Anzeigen; end, procedure begin raise EImport.Create(E.Message); end');
var
  mMethod: string;
begin
  for mMethod in cMethods do
  begin
    Assert.AreEqual(0, Integer(Length(Rewrapped(Handler('    on E: EConvertError do'#10'      Spaeter(' + mMethod +
      ');'#10)))), mMethod);
  end;
end;

procedure TExceptionRewrappedTests.TextEndsInHandler(const AStatements: string);
var
  mTree: TSyntaxTree;
  mTokens: TTokens;
  mHandler: THandler;
  mIndex, mClass, mRaises: Integer;
begin
  // Direkt gefragt: Die Regel-Engine finge eine Bereichsverletzung still ab.
  mTree := TSyntaxTreeCache.Parse('unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  try'#10 +
    '    Laden;'#10'  except'#10'    on E: Exception do'#10'    begin'#10'      ' + AStatements);
  try
    mTokens := mTree.Tokens;
    mRaises := 0;
    for mIndex := 0 to High(mTokens) do
    begin
      if mTokens[mIndex].IsKeyword('raise') then
      begin
        Inc(mRaises);
        RewrappedRaise(mTokens, Handlers(mTokens), mIndex, mHandler, mClass);
      end;
    end;
    Assert.AreEqual(1, mRaises);
  finally
    mTree.Free;
  end;
end;

procedure TExceptionRewrappedTests.ManyRaisesWithoutHandler;
const
  cBudgetMs = 1000;
  cRoutines = 2000;
var
  mBuilder: TStringBuilder;
  mText: string;
  mIndex: Integer;
  mBench: TTestBenchmark;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('unit U;'#10'interface'#10'implementation'#10);
    for mIndex := 1 to cRoutines do
    begin
      mBuilder.Append('procedure P' + IntToStr(mIndex) + ';'#10'begin'#10'  if A > 1 then'#10 +
        '    raise EFehler.Create(B);'#10'end;'#10);
    end;
    mBuilder.Append('end.');
    mText := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
  mBench := TTestBenchmark.Measure(cBudgetMs, 3,
    procedure
    begin
      Rewrapped(mText);
    end);
  Assert.IsTrue(mBench.Within(cBudgetMs), mBench.Describe(Format('%d raise ohne Handler', [cRoutines]), cBudgetMs));
end;

procedure TExceptionRewrappedTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Handler('    on E: EFOpenError do'#10'      raise EConfigError.Create(E.Message);'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TExceptionRewrappedRule.Create, mSource,
    '{"rules": {"exception-rewrapped": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TExceptionRewrappedRule.Create, mSource,
    '{"rules": {"exception-rewrapped": {"severity": "hint", "exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

procedure TExceptionRulesTests.CatchAllRaisingHelperIsHandled;
const
  cSource = 'unit U;'#10'interface'#10'implementation'#10'procedure Weiter(E: Exception);'#10'begin'#10 +
    '  %s'#10'end;'#10'procedure P;'#10'begin'#10'  try'#10'    Tue;'#10'  except'#10'    on E: Exception do'#10 +
    '      Weiter(E);'#10'  end;'#10'end;'#10'end.';
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    Format(cSource, ['raise EDruck.Create(E.Message);']), cCatchAllOn))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TCatchAllWithoutRaiseRule.Create,
    Format(cSource, ['FText := E.Message;']), cCatchAllOn))));
end;

procedure TExceptionRulesTests.ExceptionInDestructorWithoutInherited;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TExceptionInDestructorRule.Create, Sitzung('  raise ESitzung.Create(''x'');'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('raise im Destruktor: die Ausnahme verlässt Destroy, der Aufrufer erwartet eine Freigabe ohne ' +
    'Ausnahme.', mFindings[0].Message);
end;

initialization
  TDUnitX.RegisterTestFixture(TExceptionRulesTests);
  TDUnitX.RegisterTestFixture(TReraiseOutsideHandlerTests);
  TDUnitX.RegisterTestFixture(TExceptionRewrappedTests);

end.
