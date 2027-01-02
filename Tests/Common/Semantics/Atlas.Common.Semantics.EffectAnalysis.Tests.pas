unit Atlas.Common.Semantics.EffectAnalysis.Tests;

// Wirkungen einer Routine (#3928): blockierende Aufrufe über Aufrufketten, VCL-Zugriff, Threads, Tiefe, Rekursion,
// mögliche Ziele virtueller Aufrufe, nicht verfolgte Aufrufe, Zwischenspeicher und Laufzeit. Dazu, welcher Rumpf und
// welche Klasse gilt (Überladungen, lokale Routinen, geerbte Bibliotheksmethoden), die Grenzen der Suche und was
// außerhalb von Aufrufen zählt (Eigenschaften ohne Empfänger, Funktionen ohne Klammern, Getter und Setter).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RoutineEffects,
  Atlas.Common.Semantics.EffectAnalysis;

type
  [TestFixture]
  TEffectAnalysisTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function SourceOf(ADepth: Integer): TEffectSource;
    function RoutineIn(const AContainer, AName: string): TResolvedSymbol;
    function EffectsOf(const AName: string): TRoutineEffects; overload;
    function EffectsOf(const AName: string; const ASource: TEffectSource): TRoutineEffects; overload;
    function EffectsIn(const AContainer, AName: string): TRoutineEffects;
    function SiteOf(const AEffects: TRoutineEffects; AKind: TEffectKind): TEffectSite;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SleepInBodyBlocksWithLocation;
    [Test]
    procedure FileCallTwoLevelsDownShowsPath;
    [Test]
    procedure FileTypeOutsideIndexCountsByName;
    [Test]
    procedure PropertyOfVclUnitIsVclAccess;
    [Test]
    procedure ThreadConstructorAndAnonymousThreadStartThreads;
    [Test]
    procedure CodeInAnonymousMethodDoesNotBlock;
    [Test]
    procedure PureRoutineHasNoEffects;
    [Test]
    procedure DepthLimitsLevels;
    [Test]
    procedure RecursionEndsOnce;
    [Test]
    procedure VirtualCallIsPossibleAndPointersAreCounted;
    /// <summary>Aufruf über ein Interface: Der Weg nennt die Umsetzung, alle verfolgt heißt vollständig.</summary>
    [Test]
    procedure InterfaceCallNamesPossibleTarget;
    /// <summary>Eine sichere Stelle geht einer möglichen vor, auch wenn sie später kommt.</summary>
    [Test]
    procedure CertainSiteWinsOverPossible;
    /// <summary>inherited ist statisch gebunden: sicher und ohne die übrigen Umsetzungen.</summary>
    [Test]
    procedure InheritedCallIsCertain;
    /// <summary>„inherited;“ ohne Namen ruft die gleichnamige Methode des Vorfahren.</summary>
    [Test]
    procedure BareInheritedIsFollowed;
    /// <summary>Nur eine abstrakte Deklaration: Der Aufruf bleibt offen.</summary>
    [Test]
    procedure AbstractWithoutTargetStaysOpen;
    /// <summary>Mehr Umsetzungen als cMaxTargets: verfolgt und trotzdem unvollständig.</summary>
    [Test]
    procedure TooManyTargetsStayOpen;
    [Test]
    procedure OwnRoutineNamedSleepIsFollowed;
    [Test]
    procedure RoutineLimitTruncates;
    [Test]
    procedure CacheKeepsBodies;
    [Test]
    [Category('Benchmark')]
    procedure LongCallChainStaysWithinLimits;
  end;

  /// <summary>Welcher Rumpf und welche Klasse bei einem Aufruf gilt und was die Grenzen offen lassen; jeder Test mit
  /// eigenem Quelltext.</summary>
  [TestFixture]
  TEffectTargetTests = class
  private
    /// <summary>Zusammenfassung der Routine, deren Zeile AMarker enthält, in der Unit AText.</summary>
    function SummaryAt(const AText, AMarker: string): string;
    /// <summary>Zusammenfassung einer Methode von TNutzer, die wartet und dann AStatement ausführt.</summary>
    function SummaryOfStatement(const AStatement: string): string;
  public
    [Test]
    procedure OverloadHasItsOwnBody;
    [Test]
    procedure CallOfOverloadFollowsItsBody;
    [Test]
    procedure OverloadedFreeRoutinesAreDistinct;
    [Test]
    procedure BodyWithoutParametersIsFound;
    [Test]
    procedure NestedRoutineBelongsToItsOuterRoutine;
    [Test]
    procedure ForwardNestedRoutineHasItsBody;
    /// <summary>Eine freie Routine nimmt nicht den Rumpf einer gleichnamigen lokalen.</summary>
    [Test]
    procedure UnitRoutineIgnoresNestedNamesake;
    [Test]
    procedure VirtualOverloadFollowsMatchingTargets;
    /// <summary>Aufruf über eine überschreibende Methode, deren Kopf „overload“ nicht wiederholt.</summary>
    [Test]
    procedure OverrideOfOverloadFollowsMatchingTargets;
    [Test]
    procedure InterfaceOverloadFollowsMatchingTargets;
    /// <summary>Typparameter des Interfaces steht in der Klasse als konkreter Typ.</summary>
    [Test]
    procedure GenericInterfaceOverloadKeepsConcreteTarget;
    [Test]
    procedure InheritedHttpGetIsNetwork;
    [Test]
    procedure InheritedWaitForOfEventWaits;
    [Test]
    procedure InheritedSaveToFileIsFileIo;
    /// <summary>Vorfahren des Empfängers bis zur deklarierenden Klasse, auch über eine eigene Klasse und ohne
    /// Empfänger.</summary>
    [Test]
    procedure OwnDescendantOfLibraryClassCounts;
    /// <summary>Free und Create eines HTTP-Clients sind kein Netzzugriff.</summary>
    [Test]
    procedure CommonMembersOfHttpClientDoNotBlock;
    [Test]
    procedure DepthLimitForbidsNoVcl;
    /// <summary>Was die Tiefe auf einem Weg abschneidet, zählt nicht, wenn ein kürzerer Weg es untersucht hat.</summary>
    [Test]
    procedure RoutineReachedOnShorterWayIsNotCutOff;
    [Test]
    procedure PointerCallWithParensIsIncomplete;
    [Test]
    procedure PointerCallWithoutParensIsIncomplete;
    [Test]
    procedure PointerInArrayIsIncomplete;
    /// <summary>Je Methode eine Suche nach Umsetzungen, egal wie oft sie aufgerufen wird.</summary>
    [Test]
    procedure RepeatedVirtualCallsSearchOnce;
    /// <summary>Die Zeitgrenze gilt auch zwischen den Aufrufen eines Rumpfs; dessen Wirkungen davor bleiben.</summary>
    [Test]
    procedure TimeLimitStopsWithinBody;
    /// <summary>Ein Rumpf aus lauter gewöhnlichen Aufrufen endet an der Zeitgrenze, auch ohne Zugriff und ohne Suche
    /// nach Umsetzungen dazwischen (#4354).</summary>
    [Test]
    procedure TimeLimitStopsBetweenCalls;
    /// <summary>Ein abgebrochener Rumpf kommt nicht in den Zwischenspeicher: Der nächste Lauf untersucht ihn neu.
    /// </summary>
    [Test]
    procedure CutBodyIsNotCached;
    /// <summary>Ist die Anfrage abgebrochen, endet der Lauf wie an der Zeitgrenze, auch mitten im Rumpf, und der
    /// angefangene Rumpf bleibt aus dem Zwischenspeicher.</summary>
    [Test]
    procedure CancelledRequestStopsRun;
  end;

  /// <summary>Zugriffe außerhalb von Aufrufzielen: Eigenschaften, Funktionen ohne Klammern und Routinen als Wert. Jeder
  /// Test führt Anweisungen in einer Methode des Formulars TMaske aus.</summary>
  [TestFixture]
  TEffectAccessTests = class
  private
    /// <summary>Zusammenfassung von TMaske.Ruf mit den Anweisungen AStatements.</summary>
    function SummaryOf(const AStatements: string): string;
    /// <summary>Jeder Eintrag aus AStatements ergibt AExpected.</summary>
    procedure CheckAll(const AExpected: string; const AStatements: TArray<string>);
    /// <summary>Wie CheckAll hinter Sleep: Erst mit einer Wirkung steht „kein VCL“ da.</summary>
    procedure CheckAfterSleep(const AExpected: string; const AStatements: TArray<string>);
  public
    [Test]
    procedure PropertyWithoutReceiverIsVclAccess;
    [Test]
    procedure PropertyInWithIsVclAccess;
    [Test]
    procedure RedeclaredVclPropertyIsVclAccess;
    [Test]
    procedure VclVariableIsVclAccess;
    /// <summary>Typen, Konstanten und Aufzählungswerte der VCL greifen auf nichts zu.</summary>
    [Test]
    procedure VclTypesAndConstantsAreNoAccess;
    [Test]
    procedure FunctionWithoutParensIsFollowed;
    [Test]
    procedure InheritedFunctionInExpressionIsFollowed;
    /// <summary>Ohne Klammern gilt die Überladung ohne Parameter.</summary>
    [Test]
    procedure OverloadWithoutArgumentsIsChosen;
    [Test]
    procedure GetterAndSetterAreFollowed;
    [Test]
    procedure IndexedAndDefaultPropertyAreFollowed;
    [Test]
    procedure PropertyOnFieldHasNoEffect;
    /// <summary>@Routine, Ereignis- und Prozedurtypen: Die Routine steht für sich selbst.</summary>
    [Test]
    procedure RoutineAsValueIsNotCalled;
    /// <summary>Der Name der eigenen Funktion links von := und als var-Argument ist ihr Ergebnis.</summary>
    [Test]
    procedure OwnFunctionResultIsNotCalled;
    [Test]
    procedure NameWithoutResolutionForbidsNoVcl;
    [Test]
    procedure BuiltinNamesAndLocalsAllowNoVcl;
    /// <summary>Eingebaute Routinen, Anweisungen wie Exit und Umwandlungen in eingebaute Typen bewirken
    /// nichts.</summary>
    [Test]
    procedure BuiltinCallsAllowNoVcl;
    /// <summary>Ein Methodenzeiger als Argument einer eingebauten Routine wird aufgerufen; Assigned prüft nur
    /// ihn.</summary>
    [Test]
    procedure PointerInBuiltinCallIsIncomplete;
    [Test]
    procedure RoutineWithoutReadableBodyForbidsNoVcl;
    [Test]
    procedure PointerReadForItsResultIsIncomplete;
    /// <summary>In Klammern und im Vergleich mit einem Wert läuft die Funktion hinter dem Zeiger ebenso; der Vergleich
    /// mit nil und der weitergereichte Zeiger rufen nichts auf (#4354).</summary>
    [Test]
    procedure PointerInParensOrComparisonIsIncomplete;
    /// <summary>Eine Variable im Rumpf, eine Exception und with verdecken den Namen nur dort, wo sie gelten.</summary>
    [Test]
    procedure SameNameInOtherScopeIsResolvedAgain;
    [Test]
    procedure TimeLimitStopsBetweenAccesses;
    /// <summary>Gleiche Namen werden je Rumpf einmal aufgelöst: Ein langer Rumpf kostet nicht mehr als ein kurzer.
    /// </summary>
    [Test]
    procedure RepeatedNamesAreResolvedOnce;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SourceText,
  Atlas.Tests.SymbolIndex;

const
  /// <summary>Alles → Reload → LadeIndex: die Dateistelle liegt auf der dritten Ebene.</summary>
  cThreeLevels = 3;
  /// <summary>Tiefe über cMaxDepth: wird begrenzt.</summary>
  cTooDeep = 99;
  /// <summary>Obergrenze der Laufzeit im Benchmark.</summary>
  cMaxMilliseconds = 3000;
  cRtlFile = 'C:\RTL\System.Classes.pas';
  cVclFile = 'C:\RTL\Vcl.StdCtrls.pas';
  cMainFile = 'C:\P\Dienst.pas';
  cStoreFile = 'C:\P\Speicher.pas';
  cRtl =
    'unit System.Classes;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TProc = reference to procedure;'#10 +
    '  TStrings = class'#10 +
    '  public'#10 +
    '    procedure LoadFromFile(const AName: string);'#10 +
    '  end;'#10 +
    '  TStringList = class(TStrings)'#10 +
    '  end;'#10 +
    '  TThread = class'#10 +
    '  public'#10 +
    '    constructor Create;'#10 +
    '    class function CreateAnonymousThread(const AProc: TProc): TThread;'#10 +
    '  end;'#10 +
    'procedure Sleep(AMilliseconds: Integer);'#10 +
    'implementation'#10 +
    'procedure TStrings.LoadFromFile(const AName: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'constructor TThread.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'class function TThread.CreateAnonymousThread(const AProc: TProc): TThread;'#10 +
    'begin'#10 +
    '  Result := nil;'#10 +
    'end;'#10 +
    'procedure Sleep(AMilliseconds: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cVcl =
    'unit Vcl.StdCtrls;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TLabel = class'#10 +
    '  private'#10 +
    '    FCaption: string;'#10 +
    '  public'#10 +
    '    property Caption: string read FCaption write FCaption;'#10 +
    '  end;'#10 +
    '  TForm = class'#10 +
    '  private'#10 +
    '    FCaption: string;'#10 +
    '    FOnZeige: TNotifyEvent;'#10 +
    '  public'#10 +
    '    property Caption: string read FCaption write FCaption;'#10 +
    '    property OnZeige: TNotifyEvent read FOnZeige write FOnZeige;'#10 +
    '  end;'#10 +
    '  TAusrichtung = (auLinks, auRechts);'#10 +
    'const'#10 +
    '  clRot = 255;'#10 +
    'var'#10 +
    '  Anwendung: TForm;'#10 +
    'implementation'#10 +
    'end.';
  cMain =
    'unit Dienst;'#10 +
    'interface'#10 +
    'uses System.Classes, Vcl.StdCtrls;'#10 +
    'type'#10 +
    '  TWorker = class(TThread)'#10 +
    '  end;'#10 +
    '  TDienst = class'#10 +
    '  private'#10 +
    '    FListe: TStringList;'#10 +
    '    FLabel: TLabel;'#10 +
    '    FZeiger: TProcedure;'#10 +
    '  public'#10 +
    '    procedure LadeIndex;'#10 +
    '    procedure Reload;'#10 +
    '    procedure Warte;'#10 +
    '    procedure Lies;'#10 +
    '    procedure Zeige;'#10 +
    '    procedure Starte;'#10 +
    '    procedure Anonym;'#10 +
    '    procedure Rein;'#10 +
    '    procedure Alles;'#10 +
    '    procedure Rekursiv;'#10 +
    '    procedure Virt; virtual;'#10 +
    '    procedure Offen;'#10 +
    '    procedure Sleep;'#10 +
    '    procedure Eigen;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TDienst.LadeIndex;'#10 +
    'begin'#10 +
    '  FListe.LoadFromFile(''index.dat'');'#10 +
    'end;'#10 +
    'procedure TDienst.Reload;'#10 +
    'begin'#10 +
    '  LadeIndex;'#10 +
    'end;'#10 +
    'procedure TDienst.Warte;'#10 +
    'begin'#10 +
    '  System.Classes.Sleep(100);'#10 +
    'end;'#10 +
    'procedure TDienst.Lies;'#10 +
    'var'#10 +
    '  S: string;'#10 +
    'begin'#10 +
    '  S := TFile.ReadAllText(''a.txt'');'#10 +
    'end;'#10 +
    'procedure TDienst.Zeige;'#10 +
    'begin'#10 +
    '  FLabel.Caption := ''fertig'';'#10 +
    'end;'#10 +
    'procedure TDienst.Starte;'#10 +
    'begin'#10 +
    '  TWorker.Create;'#10 +
    'end;'#10 +
    'procedure TDienst.Anonym;'#10 +
    'begin'#10 +
    '  TThread.CreateAnonymousThread('#10 +
    '    procedure'#10 +
    '    begin'#10 +
    '      System.Classes.Sleep(1);'#10 +
    '    end);'#10 +
    'end;'#10 +
    'procedure TDienst.Rein;'#10 +
    'var'#10 +
    '  X: Integer;'#10 +
    'begin'#10 +
    '  X := 1;'#10 +
    'end;'#10 +
    'procedure TDienst.Alles;'#10 +
    'begin'#10 +
    '  Reload;'#10 +
    '  Zeige;'#10 +
    '  Starte;'#10 +
    'end;'#10 +
    'procedure TDienst.Rekursiv;'#10 +
    'begin'#10 +
    '  Rekursiv;'#10 +
    '  Warte;'#10 +
    'end;'#10 +
    'procedure TDienst.Virt;'#10 +
    'begin'#10 +
    '  Warte;'#10 +
    'end;'#10 +
    'procedure TDienst.Offen;'#10 +
    'begin'#10 +
    '  Virt;'#10 +
    '  FZeiger();'#10 +
    'end;'#10 +
    'procedure TDienst.Sleep;'#10 +
    'begin'#10 +
    '  Rein;'#10 +
    'end;'#10 +
    'procedure TDienst.Eigen;'#10 +
    'begin'#10 +
    '  Sleep;'#10 +
    'end;'#10 +
    'end.';

  cStore =
    'unit Speicher;'#10 +
    'interface'#10 +
    'uses System.Classes;'#10 +
    'type'#10 +
    '  ISpeicher = interface'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    '  TRamSpeicher = class(TInterfacedObject, ISpeicher)'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    '  TDateiSpeicher = class(TInterfacedObject, ISpeicher)'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    '  TBasis = class'#10 +
    '    procedure Arbeite; virtual;'#10 +
    '    procedure Leer; virtual; abstract;'#10 +
    '  end;'#10 +
    '  TAbleitung = class(TBasis)'#10 +
    '    procedure Arbeite; override;'#10 +
    '  end;'#10 +
    '  TEnkel = class(TBasis)'#10 +
    '    procedure Arbeite; override;'#10 +
    '  end;'#10 +
    '  TNutzer = class'#10 +
    '    FSpeicher: ISpeicher;'#10 +
    '    FBasis: TBasis;'#10 +
    '    procedure Ueber;'#10 +
    '    procedure Beides;'#10 +
    '    procedure Pause;'#10 +
    '    procedure NurLeer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TRamSpeicher.Lade;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TDateiSpeicher.Lade;'#10 +
    'begin'#10 +
    '  TFile.ReadAllText(''s.txt'');'#10 +
    'end;'#10 +
    'procedure TBasis.Arbeite;'#10 +
    'begin'#10 +
    '  System.Classes.Sleep(7);'#10 +
    'end;'#10 +
    'procedure TAbleitung.Arbeite;'#10 +
    'begin'#10 +
    '  inherited Arbeite;'#10 +
    'end;'#10 +
    'procedure TEnkel.Arbeite;'#10 +
    'begin'#10 +
    '  inherited;'#10 +
    'end;'#10 +
    'procedure TNutzer.Ueber;'#10 +
    'begin'#10 +
    '  FSpeicher.Lade;'#10 +
    'end;'#10 +
    'procedure TNutzer.Beides;'#10 +
    'begin'#10 +
    '  FBasis.Arbeite;'#10 +
    '  Pause;'#10 +
    'end;'#10 +
    'procedure TNutzer.Pause;'#10 +
    'begin'#10 +
    '  System.Classes.Sleep(9);'#10 +
    'end;'#10 +
    'procedure TNutzer.NurLeer;'#10 +
    'begin'#10 +
    '  FBasis.Leer;'#10 +
    'end;'#10 +
    'end.';

function ReadSource(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := True;
  if SameText(AFileName, cMainFile) then
  begin
    AText := cMain;
  end
  else if SameText(AFileName, cRtlFile) then
  begin
    AText := cRtl;
  end
  else if SameText(AFileName, cVclFile) then
  begin
    AText := cVcl;
  end
  else if SameText(AFileName, cStoreFile) then
  begin
    AText := cStore;
  end
  else
  begin
    Result := False;
  end;
end;

{ TEffectAnalysisTests }

procedure TEffectAnalysisTests.Setup;
var
  mLibrary: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  mLibrary := TIndexExtractor.ExtractText(cRtl, cRtlFile, nil);
  mLibrary.Library_ := True;
  FIndex.AddUnit(mLibrary);
  mLibrary := TIndexExtractor.ExtractText(cVcl, cVclFile, nil);
  mLibrary.Library_ := True;
  FIndex.AddUnit(mLibrary);
  FIndex.AddUnit(TIndexExtractor.ExtractText(cMain, cMainFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cStore, cStoreFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TEffectAnalysisTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

function TEffectAnalysisTests.SourceOf(ADepth: Integer): TEffectSource;
begin
  Result := TEffectSource.Create(FResolver, FIndex, ReadSource, nil, ADepth);
end;

function TEffectAnalysisTests.RoutineIn(const AContainer, AName: string): TResolvedSymbol;
var
  mLocation: TSymbolLocation;
  mUnit: TUnitIndex;
begin
  for mLocation in FIndex.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Kind = TIndexSymbolKind.Method) and (mLocation.Symbol.Container = AContainer) and
      FIndex.FindUnit(mLocation.UnitName, mUnit) then
    begin
      Exit(TResolvedSymbol.FromIndex(mUnit, mLocation.Symbol));
    end;
  end;
  Assert.Fail('Routine fehlt: ' + AName);
  Result := TResolvedSymbol.Empty;
end;

function TEffectAnalysisTests.EffectsOf(const AName: string; const ASource: TEffectSource): TRoutineEffects;
begin
  Result := TEffectAnalysis.Collect(ASource, RoutineIn('TDienst', AName));
end;

function TEffectAnalysisTests.EffectsIn(const AContainer, AName: string): TRoutineEffects;
begin
  Result := TEffectAnalysis.Collect(SourceOf(TEffectAnalysis.cDefaultDepth), RoutineIn(AContainer, AName));
end;

function TEffectAnalysisTests.EffectsOf(const AName: string): TRoutineEffects;
begin
  Result := EffectsOf(AName, SourceOf(TEffectAnalysis.cDefaultDepth));
end;

function TEffectAnalysisTests.SiteOf(const AEffects: TRoutineEffects; AKind: TEffectKind): TEffectSite;
begin
  if not AEffects.Find(AKind, Result) then
  begin
    Assert.Fail('Wirkung fehlt: ' + IntToStr(Ord(AKind)));
  end;
end;

procedure TEffectAnalysisTests.SleepInBodyBlocksWithLocation;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsOf('Warte');
  Assert.AreEqual(1, Integer(Length(mEffects.Sites)));
  mSite := SiteOf(mEffects, TEffectKind.Wait);
  Assert.AreEqual('Sleep', mSite.Call);
  Assert.AreEqual(0, Integer(Length(mSite.Path)));
  Assert.AreEqual(cMainFile, mSite.FileName);
  Assert.AreEqual(TTestSource.LineOf(cMain, 'Sleep(100)'), mSite.Line);
  Assert.IsTrue(mEffects.IsComplete);
  Assert.AreEqual(0, mEffects.Unresolved);
end;

procedure TEffectAnalysisTests.FileCallTwoLevelsDownShowsPath;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsOf('Reload');
  mSite := SiteOf(mEffects, TEffectKind.FileIo);
  Assert.AreEqual('TStrings.LoadFromFile', mSite.Call);
  Assert.AreEqual('TDienst.LadeIndex', string.Join(',', mSite.Path));
  Assert.AreEqual(TTestSource.LineOf(cMain, 'FListe.LoadFromFile'), mSite.Line);
  Assert.IsFalse(mEffects.Find(TEffectKind.Vcl, mSite));
end;

procedure TEffectAnalysisTests.FileTypeOutsideIndexCountsByName;
var
  mSite: TEffectSite;
begin
  mSite := SiteOf(EffectsOf('Lies'), TEffectKind.FileIo);
  Assert.AreEqual('TFile.ReadAllText', mSite.Call);
  Assert.AreEqual(TTestSource.LineOf(cMain, 'TFile.ReadAllText'), mSite.Line);
end;

procedure TEffectAnalysisTests.PropertyOfVclUnitIsVclAccess;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsOf('Zeige');
  mSite := SiteOf(mEffects, TEffectKind.Vcl);
  Assert.AreEqual('TLabel.Caption', mSite.Call);
  Assert.AreEqual(TTestSource.LineOf(cMain, 'FLabel.Caption'), mSite.Line);
  Assert.IsFalse(mEffects.FirstBlocking(mSite));
end;

procedure TEffectAnalysisTests.ThreadConstructorAndAnonymousThreadStartThreads;
begin
  Assert.AreEqual('TThread.Create', SiteOf(EffectsOf('Starte'), TEffectKind.Thread).Call);
  Assert.AreEqual('TThread.CreateAnonymousThread', SiteOf(EffectsOf('Anonym'), TEffectKind.Thread).Call);
end;

procedure TEffectAnalysisTests.CodeInAnonymousMethodDoesNotBlock;
var
  mSite: TEffectSite;
begin
  Assert.IsFalse(EffectsOf('Anonym').FirstBlocking(mSite));
end;

procedure TEffectAnalysisTests.PureRoutineHasNoEffects;
var
  mEffects: TRoutineEffects;
begin
  mEffects := EffectsOf('Rein');
  Assert.IsTrue(mEffects.IsEmpty);
  Assert.IsTrue(mEffects.IsComplete);
  Assert.AreEqual('', mEffects.ToMarkdown);
end;

procedure TEffectAnalysisTests.DepthLimitsLevels;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  Assert.IsTrue(EffectsOf('Alles', SourceOf(1)).IsEmpty);
  mEffects := EffectsOf('Alles', SourceOf(2));
  Assert.IsTrue(mEffects.Find(TEffectKind.Vcl, mSite));
  Assert.IsTrue(mEffects.Find(TEffectKind.Thread, mSite));
  Assert.IsFalse(mEffects.Find(TEffectKind.FileIo, mSite));
  mSite := SiteOf(EffectsOf('Alles', SourceOf(cThreeLevels)), TEffectKind.FileIo);
  Assert.AreEqual('TDienst.Reload,TDienst.LadeIndex', string.Join(',', mSite.Path));
  Assert.AreEqual(TEffectAnalysis.cMaxDepth, SourceOf(cTooDeep).Depth);
  Assert.AreEqual(TEffectAnalysis.cMinDepth, SourceOf(0).Depth);
end;

procedure TEffectAnalysisTests.RecursionEndsOnce;
var
  mEffects: TRoutineEffects;
begin
  mEffects := EffectsOf('Rekursiv');
  Assert.AreEqual('TDienst.Warte', string.Join(',', SiteOf(mEffects, TEffectKind.Wait).Path));
  Assert.IsFalse(mEffects.Truncated);
end;

procedure TEffectAnalysisTests.VirtualCallIsPossibleAndPointersAreCounted;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsOf('Offen');
  mSite := SiteOf(mEffects, TEffectKind.Wait);
  Assert.IsTrue(mSite.Possible);
  Assert.AreEqual('TDienst.Virt,TDienst.Warte', string.Join(',', mSite.Path));
  Assert.AreEqual(1, Integer(Length(mEffects.Sites)));
  Assert.AreEqual(0, mEffects.Virtuals);
  Assert.AreEqual(1, mEffects.Pointers);
  Assert.IsFalse(mEffects.IsComplete);
end;

procedure TEffectAnalysisTests.InterfaceCallNamesPossibleTarget;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsIn('TNutzer', 'Ueber');
  mSite := SiteOf(mEffects, TEffectKind.FileIo);
  Assert.IsTrue(mSite.Possible);
  Assert.AreEqual('ISpeicher.Lade,TDateiSpeicher.Lade', string.Join(',', mSite.Path));
  Assert.AreEqual(cStoreFile, mSite.FileName);
  Assert.AreEqual(TTestSource.LineOf(cStore, 'TFile.ReadAllText'), mSite.Line);
  Assert.AreEqual(0, mEffects.Virtuals);
  Assert.IsTrue(mEffects.IsComplete);
end;

procedure TEffectAnalysisTests.CertainSiteWinsOverPossible;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsIn('TNutzer', 'Beides');
  Assert.AreEqual(1, Integer(Length(mEffects.Sites)));
  mSite := SiteOf(mEffects, TEffectKind.Wait);
  Assert.IsFalse(mSite.Possible);
  Assert.AreEqual('TNutzer.Pause', string.Join(',', mSite.Path));
  Assert.AreEqual(TTestSource.LineOf(cStore, 'Sleep(9)'), mSite.Line);
end;

procedure TEffectAnalysisTests.InheritedCallIsCertain;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsIn('TAbleitung', 'Arbeite');
  mSite := SiteOf(mEffects, TEffectKind.Wait);
  Assert.IsFalse(mSite.Possible);
  Assert.AreEqual('TBasis.Arbeite', string.Join(',', mSite.Path));
  Assert.IsTrue(mEffects.IsComplete);
end;

procedure TEffectAnalysisTests.BareInheritedIsFollowed;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsIn('TEnkel', 'Arbeite');
  mSite := SiteOf(mEffects, TEffectKind.Wait);
  Assert.IsFalse(mSite.Possible);
  Assert.AreEqual('TBasis.Arbeite', string.Join(',', mSite.Path));
  Assert.IsTrue(mEffects.IsComplete);
end;

procedure TEffectAnalysisTests.AbstractWithoutTargetStaysOpen;
var
  mEffects: TRoutineEffects;
begin
  mEffects := EffectsIn('TNutzer', 'NurLeer');
  Assert.IsTrue(mEffects.IsEmpty);
  Assert.AreEqual(1, mEffects.Virtuals);
  Assert.IsFalse(mEffects.IsComplete);
end;

procedure TEffectAnalysisTests.TooManyTargetsStayOpen;
const
  cFile = 'C:\P\Viele.pas';
var
  mTypes, mBodies: string;
  mIndex: Integer;
  mManyIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mUnit: TUnitIndex;
  mText: string;
  mEffects: TRoutineEffects;
begin
  mTypes := '';
  mBodies := '';
  for mIndex := 0 to TEffectAnalysis.cMaxTargets do
  begin
    mTypes := mTypes + Format('  T%0:d = class(TInterfacedObject, ILos)'#10'    procedure Los;'#10'  end;'#10, [mIndex]);
    mBodies := mBodies + Format('procedure T%0:d.Los;'#10'begin'#10'  Sleep(%0:d);'#10'end;'#10, [mIndex]);
  end;
  mText := 'unit Viele;'#10'interface'#10'type'#10'  ILos = interface'#10'    procedure Los;'#10'  end;'#10 + mTypes +
    'procedure Start(const ALos: ILos);'#10'implementation'#10 + mBodies +
    'procedure Start(const ALos: ILos);'#10'begin'#10'  ALos.Los;'#10'end;'#10'end.';
  mManyIndex := TSymbolIndex.Create;
  mUnit := TIndexExtractor.ExtractText(mText, cFile, nil);
  mManyIndex.AddUnit(mUnit);
  mResolver := TNameResolver.Create(mManyIndex);
  try
    mEffects := TEffectAnalysis.Collect(TEffectSource.Create(mResolver, mManyIndex, TTestSource.Reader(cFile, mText),
      nil, TEffectAnalysis.cDefaultDepth), TResolvedSymbol.FromIndex(mUnit, mManyIndex.FindSymbols('Start')[0].Symbol));
    Assert.IsTrue(SiteOf(mEffects, TEffectKind.Wait).Possible);
    Assert.AreEqual(1, mEffects.Virtuals);
    Assert.IsFalse(mEffects.IsComplete);
  finally
    mResolver.Free;
  end;
end;

procedure TEffectAnalysisTests.OwnRoutineNamedSleepIsFollowed;
var
  mEffects: TRoutineEffects;
begin
  mEffects := EffectsOf('Eigen');
  Assert.IsTrue(mEffects.IsEmpty);
  Assert.IsTrue(mEffects.IsComplete);
end;

procedure TEffectAnalysisTests.RoutineLimitTruncates;
var
  mSource: TEffectSource;
  mEffects: TRoutineEffects;
begin
  mSource := SourceOf(TEffectAnalysis.cDefaultDepth);
  mSource.MaxRoutines := 1;
  mEffects := EffectsOf('Reload', mSource);
  Assert.IsTrue(mEffects.Truncated);
  Assert.IsTrue(mEffects.IsEmpty);
end;

procedure TEffectAnalysisTests.CacheKeepsBodies;
var
  mCache: TEffectCache;
  mSource: TEffectSource;
begin
  mCache := TEffectCache.Create;
  try
    mSource := TEffectSource.Create(FResolver, FIndex, ReadSource, mCache, TEffectAnalysis.cDefaultDepth);
    Assert.AreEqual('TDienst.LadeIndex',
      string.Join(',', SiteOf(EffectsOf('Reload', mSource), TEffectKind.FileIo).Path));
    Assert.AreEqual(2, Integer(mCache.Count));
    Assert.AreEqual('TDienst.LadeIndex',
      string.Join(',', SiteOf(EffectsOf('Reload', mSource), TEffectKind.FileIo).Path));
    Assert.AreEqual(2, Integer(mCache.Count));
  finally
    mCache.Free;
  end;
end;

procedure TEffectAnalysisTests.LongCallChainStaysWithinLimits;
const
  cCount = 400;
var
  mText: string;
  mIndex: Integer;
  mChainIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mSource: TEffectSource;
  mClock: TStopwatch;
  mUnit: TUnitIndex;
  mEffects: TRoutineEffects;
begin
  // Jede Routine ruft die nächste zweimal auf; erst die letzte wartet.
  mText := 'unit Kette;'#10'interface'#10;
  for mIndex := 0 to cCount do
  begin
    mText := mText + Format('procedure R%d;'#10, [mIndex]);
  end;
  mText := mText + 'implementation'#10;
  for mIndex := cCount downto 0 do
  begin
    if mIndex = cCount then
    begin
      mText := mText + Format('procedure R%d;'#10'begin'#10'  Sleep(1);'#10'end;'#10, [mIndex]);
    end
    else
    begin
      mText := mText + Format('procedure R%d;'#10'begin'#10'  R%d;'#10'  R%d;'#10'end;'#10,
        [mIndex, mIndex + 1, mIndex + 1]);
    end;
  end;
  mText := mText + 'end.';
  mChainIndex := TSymbolIndex.Create;
  mUnit := TIndexExtractor.ExtractText(mText, 'C:\P\Kette.pas', nil);
  mChainIndex.AddUnit(mUnit);
  mResolver := TNameResolver.Create(mChainIndex);
  try
    mSource := TEffectSource.Create(mResolver, mChainIndex, TTestSource.Reader('C:\P\Kette.pas', mText), nil,
      TEffectAnalysis.cMaxDepth);
    mClock := TStopwatch.StartNew;
    mEffects := TEffectAnalysis.Collect(mSource, TResolvedSymbol.FromIndex(mUnit,
      mChainIndex.FindSymbols('R0')[0].Symbol));
    Assert.IsTrue(mClock.ElapsedMilliseconds < cMaxMilliseconds, Format('%d ms', [mClock.ElapsedMilliseconds]));
    Assert.IsTrue(mEffects.IsEmpty);
    Assert.IsTrue(mEffects.IsComplete);
    Assert.IsTrue(mEffects.DepthReached);
  finally
    mResolver.Free;
  end;
end;

{ TEffectTargetTests }

const
  cCaseFile = 'C:\P\Fall.pas';
  /// <summary>Bibliothek: Die Methoden stehen in Basisklassen, benutzt werden die Nachfahren.</summary>
  cInheritedLib =
    'unit System.Bib;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TObject = class'#10 +
    '    constructor Create;'#10 +
    '    procedure Free;'#10 +
    '  end;'#10 +
    '  THandleObject = class(TObject)'#10 +
    '    function WaitFor(ATimeout: Cardinal): Integer; virtual;'#10 +
    '  end;'#10 +
    '  TEvent = class(THandleObject)'#10 +
    '  end;'#10 +
    '  TIdCustomHTTP = class(TObject)'#10 +
    '    constructor Create(AOwner: TObject);'#10 +
    '    function Get(const AUrl: string): string;'#10 +
    '  end;'#10 +
    '  TIdHTTP = class(TIdCustomHTTP)'#10 +
    '  end;'#10 +
    '  TCustomMemoryStream = class(TObject)'#10 +
    '    procedure SaveToFile(const AName: string);'#10 +
    '  end;'#10 +
    '  TMemoryStream = class(TCustomMemoryStream)'#10 +
    '  end;'#10 +
    'procedure Sleep(AMilliseconds: Integer);'#10 +
    'implementation'#10 +
    'end.';

/// <summary>Trägt die Bibliothek und die Unit AText in AIndex ein.</summary>
procedure FillCase(const AIndex: ISymbolIndex; const AText: string);
var
  mUnit: TUnitIndex;
begin
  mUnit := TIndexExtractor.ExtractText(cInheritedLib, 'C:\RTL\System.Bib.pas', nil);
  mUnit.Library_ := True;
  AIndex.AddUnit(mUnit);
  mUnit := TIndexExtractor.ExtractText(cVcl, cVclFile, nil);
  mUnit.Library_ := True;
  AIndex.AddUnit(mUnit);
  AIndex.AddUnit(TIndexExtractor.ExtractText(AText, cCaseFile, nil));
end;

/// <summary>Symbol der Unit AText, dessen Name in der Zeile von AMarker steht.</summary>
function SymbolAt(const AIndex: ISymbolIndex; const AText, AMarker: string): TResolvedSymbol;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mLine: Integer;
begin
  Assert.IsTrue(AIndex.FindFile(cCaseFile, mUnit));
  mLine := TTestSource.LineOf(AText, AMarker);
  for mSymbol in mUnit.Symbols do
  begin
    if mSymbol.SelectionRange.StartPos.Line = mLine then
    begin
      Exit(TResolvedSymbol.FromIndex(mUnit, mSymbol));
    end;
  end;
  Assert.Fail('Symbol fehlt: ' + AMarker);
  Result := TResolvedSymbol.Empty;
end;

/// <summary>Wirkungen der Routine an AMarker über AIndex.</summary>
function CaseEffects(const AIndex: ISymbolIndex; const AText, AMarker: string): TRoutineEffects;
var
  mResolver: TNameResolver;
begin
  mResolver := TNameResolver.Create(AIndex);
  try
    Result := TEffectAnalysis.Collect(TEffectSource.Create(mResolver, AIndex, TTestSource.Reader(cCaseFile, AText), nil,
      TEffectAnalysis.cDefaultDepth), SymbolAt(AIndex, AText, AMarker));
  finally
    mResolver.Free;
  end;
end;

function TEffectTargetTests.SummaryAt(const AText, AMarker: string): string;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  FillCase(mIndex, AText);
  Result := CaseEffects(mIndex, AText, AMarker).Summary;
end;

/// <summary>Unit „Fall“ mit den Typen ATypes und dem implementation-Teil ABodies.</summary>
function CaseUnit(const ATypes, ABodies: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'uses System.Bib, Vcl.StdCtrls;'#10'type'#10 + ATypes +
    'implementation'#10 + ABodies + 'end.';
end;

const
  cOverloads =
    '  TBasis = class'#10 +
    '    procedure Stat(A: Integer); overload;'#10 +
    '    procedure Stat(const AText: string); overload;'#10 +
    '    procedure Ruf;'#10 +
    '  end;'#10;
  cOverloadBodies =
    'procedure TBasis.Stat(A: Integer);'#10'begin'#10'  TFile.WriteAllText(''a'', ''b'');'#10'end;'#10 +
    'procedure TBasis.Stat(const AText: string);'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure TBasis.Ruf;'#10'begin'#10'  Stat(''a'');'#10'end;'#10;

procedure TEffectTargetTests.OverloadHasItsOwnBody;
var
  mText: string;
begin
  mText := CaseUnit(cOverloads, cOverloadBodies);
  Assert.AreEqual('blockiert (Datei-IO: TFile.WriteAllText) · kein VCL', SummaryAt(mText, 'Stat(A: Integer); overload'));
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL', SummaryAt(mText, 'Stat(const AText: string); overload'));
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL', SummaryAt(mText, 'procedure TBasis.Stat(const AText'));
end;

procedure TEffectTargetTests.CallOfOverloadFollowsItsBody;
begin
  Assert.AreEqual('blockiert (Warten über TBasis.Stat → Sleep) · kein VCL',
    SummaryAt(CaseUnit(cOverloads, cOverloadBodies), 'procedure TBasis.Ruf'));
end;

procedure TEffectTargetTests.OverloadedFreeRoutinesAreDistinct;
var
  mText: string;
begin
  mText := CaseUnit('  TLeer = class'#10'  end;'#10'procedure Frei(A: Integer); overload;'#10 +
    'procedure Frei(const AText: string); overload;'#10,
    'procedure Frei(A: Integer);'#10'begin'#10'  TFile.Delete(''x'');'#10'end;'#10 +
    'procedure Frei(const AText: string);'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure Ruf;'#10'begin'#10'  Frei(''a'');'#10'end;'#10);
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL', SummaryAt(mText, 'Frei(const AText: string); overload'));
  Assert.AreEqual('blockiert (Warten über Frei → Sleep) · kein VCL', SummaryAt(mText, 'procedure Ruf'));
end;

procedure TEffectTargetTests.BodyWithoutParametersIsFound;
begin
  // Ohne Überladung darf die Implementierung die Parameterliste weglassen.
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL',
    SummaryAt(CaseUnit('  TBasis = class'#10'    procedure Kurz(A: Integer);'#10'  end;'#10,
    'procedure TBasis.Kurz;'#10'begin'#10'  Sleep(1);'#10'end;'#10), 'procedure Kurz(A: Integer)'));
end;

const
  cTwoOuters = '  TDienst = class'#10'    procedure A;'#10'    procedure B;'#10'  end;'#10;

procedure TEffectTargetTests.NestedRoutineBelongsToItsOuterRoutine;
begin
  Assert.AreEqual('blockiert (Datei-IO über Add → TFile.Delete) · kein VCL', SummaryAt(CaseUnit(cTwoOuters,
    'procedure TDienst.A;'#10'  procedure Add;'#10'  begin'#10'    Sleep(1);'#10'  end;'#10'begin'#10'  Add;'#10'end;'#10 +
    'procedure TDienst.B;'#10'  procedure Add;'#10'  begin'#10'    TFile.Delete(''x'');'#10'  end;'#10'begin'#10'  Add;'#10 +
    'end;'#10), 'procedure TDienst.B'));
end;

procedure TEffectTargetTests.ForwardNestedRoutineHasItsBody;
begin
  Assert.AreEqual('blockiert (Datei-IO über Add → TFile.Delete) · kein VCL', SummaryAt(CaseUnit(cTwoOuters,
    'procedure TDienst.A;'#10'  procedure Add;'#10'  begin'#10'    Sleep(1);'#10'  end;'#10'begin'#10'  Add;'#10'end;'#10 +
    'procedure TDienst.B;'#10'  procedure Add; forward;'#10'  procedure Vor;'#10'  begin'#10'  end;'#10'  procedure Add;'#10 +
    '  begin'#10'    TFile.Delete(''x'');'#10'  end;'#10'begin'#10'  Add;'#10'end;'#10), 'procedure TDienst.B'));
end;

procedure TEffectTargetTests.UnitRoutineIgnoresNestedNamesake;
begin
  Assert.AreEqual('blockiert (Datei-IO: TFile.Delete) · kein VCL', SummaryAt(
    CaseUnit('  TLeer = class'#10'  end;'#10'procedure Add;'#10,
    'procedure Vorher;'#10'  procedure Add;'#10'  begin'#10'    Sleep(1);'#10'  end;'#10'begin'#10'  Add;'#10'end;'#10 +
    'procedure Add;'#10'begin'#10'  TFile.Delete(''x'');'#10'end;'#10), 'procedure Add;'));
end;

/// <summary>TKind überschreibt nur Lauf mit Integer, TEnkel beide Fassungen; ACaller ruft Lauf('a').</summary>
function OverridesText(const ACaller: string): string;
begin
  Result := CaseUnit('  TBasis = class'#10'    procedure Lauf(A: Integer); overload; virtual;'#10 +
    '    procedure Lauf(const A: string); overload; virtual;'#10'  end;'#10 +
    '  TKind = class(TBasis)'#10'    procedure Lauf(A: Integer); override;'#10'  end;'#10 +
    '  TEnkel = class(TBasis)'#10'    procedure Lauf(const A: string); override;'#10 +
    '    procedure Lauf(A: Integer); override;'#10'  end;'#10 +
    '  TUrenkel = class(TEnkel)'#10'    procedure Lauf(A: Integer); override;'#10'  end;'#10,
    'procedure TBasis.Lauf(A: Integer);'#10'begin'#10'  TFile.Delete(''b'');'#10'end;'#10 +
    'procedure TBasis.Lauf(const A: string);'#10'begin'#10'end;'#10 +
    'procedure TKind.Lauf(A: Integer);'#10'begin'#10'  TFile.Delete(''k'');'#10'end;'#10 +
    'procedure TEnkel.Lauf(const A: string);'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure TEnkel.Lauf(A: Integer);'#10'begin'#10'  TFile.Delete(''e'');'#10'end;'#10 +
    'procedure TUrenkel.Lauf(A: Integer);'#10'begin'#10'  TFile.Delete(''u'');'#10'end;'#10 +
    'procedure Ruf(AObjekt: ' + ACaller + ');'#10'begin'#10'  AObjekt.Lauf(''a'');'#10'end;'#10);
end;

procedure TEffectTargetTests.VirtualOverloadFollowsMatchingTargets;
begin
  Assert.AreEqual('möglicherweise blockiert (Warten über TBasis.Lauf → TEnkel.Lauf → Sleep) · kein VCL',
    SummaryAt(OverridesText('TBasis'), 'procedure Ruf'));
end;

procedure TEffectTargetTests.OverrideOfOverloadFollowsMatchingTargets;
begin
  Assert.AreEqual('möglicherweise blockiert (Warten über TEnkel.Lauf → Sleep) · kein VCL',
    SummaryAt(OverridesText('TEnkel'), 'procedure Ruf'));
end;

procedure TEffectTargetTests.InterfaceOverloadFollowsMatchingTargets;
begin
  Assert.AreEqual('möglicherweise blockiert (Warten über ILauf.Lauf → TLauf.Lauf → Sleep) · kein VCL', SummaryAt(CaseUnit(
    '  ILauf = interface'#10'    procedure Lauf(A: Integer); overload;'#10 +
    '    procedure Lauf(const A: string); overload;'#10'  end;'#10 +
    '  TLauf = class(TInterfacedObject, ILauf)'#10'    procedure Lauf(const A: string); overload;'#10 +
    '    procedure Lauf(A: Integer); overload;'#10'  end;'#10'procedure Ruf(const ALauf: ILauf);'#10,
    'procedure TLauf.Lauf(const A: string);'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure TLauf.Lauf(A: Integer);'#10'begin'#10'  TFile.Delete(''e'');'#10'end;'#10 +
    'procedure Ruf(const ALauf: ILauf);'#10'begin'#10'  ALauf.Lauf(''a'');'#10'end;'#10), 'procedure Ruf'));
end;

procedure TEffectTargetTests.GenericInterfaceOverloadKeepsConcreteTarget;
begin
  Assert.AreEqual('möglicherweise blockiert (Warten über ILager.Lege → TLager.Lege → Sleep) · kein VCL', SummaryAt(CaseUnit(
    '  TWare = class'#10'  end;'#10 +
    '  ILager<T> = interface'#10'    procedure Lege(A: T); overload;'#10 +
    '    procedure Lege(A: T; B: Integer); overload;'#10'  end;'#10 +
    '  TLager = class(TInterfacedObject, ILager<TWare>)'#10'    procedure Lege(A: TWare); overload;'#10 +
    '    procedure Lege(A: TWare; B: Integer); overload;'#10'  end;'#10 +
    'procedure Ruf(const ALager: ILager<TWare>; AWare: TWare);'#10,
    'procedure TLager.Lege(A: TWare);'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure TLager.Lege(A: TWare; B: Integer);'#10'begin'#10'  TFile.Delete(''e'');'#10'end;'#10 +
    'procedure Ruf(const ALager: ILager<TWare>; AWare: TWare);'#10'begin'#10'  ALager.Lege(AWare);'#10'end;'#10),
    'procedure Ruf'));
end;

const
  cUser =
    '  TLauf = reference to procedure;'#10 +
    '  TMeinHttp = class(TIdHTTP)'#10 +
    '    procedure Hole;'#10 +
    '  end;'#10 +
    '  TNutzer = class'#10 +
    '    FHttp: TIdHTTP;'#10 +
    '    FMein: TMeinHttp;'#10 +
    '    FEvent: TEvent;'#10 +
    '    FStream: TMemoryStream;'#10 +
    '    FProc: TLauf;'#10 +
    '    FProcs: TArray<TLauf>;'#10 +
    '    FLabel: TLabel;'#10 +
    '    procedure Start(AProc: TLauf);'#10 +
    '  end;'#10;

function UserText(const AStatements: string): string;
begin
  Result := CaseUnit(cUser, 'procedure TNutzer.Start(AProc: TLauf);'#10'begin'#10 + AStatements + #10'end;'#10 +
    'procedure TMeinHttp.Hole;'#10'begin'#10'  Get(''u'');'#10'end;'#10);
end;

function TEffectTargetTests.SummaryOfStatement(const AStatement: string): string;
begin
  Result := SummaryAt(UserText('  Sleep(1);'#10'  ' + AStatement), 'procedure TNutzer.Start');
end;

procedure TEffectTargetTests.InheritedHttpGetIsNetwork;
begin
  Assert.AreEqual('blockiert (Netz: TIdCustomHTTP.Get) · kein VCL',
    SummaryAt(UserText('  FHttp.Get(''u'');'), 'procedure TNutzer.Start'));
end;

procedure TEffectTargetTests.InheritedWaitForOfEventWaits;
begin
  Assert.AreEqual('blockiert (Warten: THandleObject.WaitFor) · kein VCL',
    SummaryAt(UserText('  FEvent.WaitFor(5);'), 'procedure TNutzer.Start'));
end;

procedure TEffectTargetTests.InheritedSaveToFileIsFileIo;
begin
  Assert.AreEqual('blockiert (Datei-IO: TCustomMemoryStream.SaveToFile) · kein VCL',
    SummaryAt(UserText('  FStream.SaveToFile(''u'');'), 'procedure TNutzer.Start'));
end;

procedure TEffectTargetTests.OwnDescendantOfLibraryClassCounts;
begin
  Assert.AreEqual('blockiert (Netz: TIdCustomHTTP.Get) · kein VCL',
    SummaryAt(UserText('  FMein.Get(''u'');'), 'procedure TNutzer.Start'));
  Assert.AreEqual('blockiert (Netz: TIdCustomHTTP.Get) · kein VCL',
    SummaryAt(UserText(''), 'procedure TMeinHttp.Hole'));
end;

procedure TEffectTargetTests.CommonMembersOfHttpClientDoNotBlock;
begin
  Assert.AreEqual('', SummaryAt(UserText('  FHttp := TIdHTTP.Create(nil);'#10'  FHttp.Free;'),
    'procedure TNutzer.Start'));
end;

/// <summary>T1 ruft ADirect und dann T2, jede weitere Routine die nächste; T5 greift auf die VCL zu.</summary>
function ChainText(const ADirect: string): string;
begin
  Result := CaseUnit('  TKette = class'#10'    FLabel: TLabel;'#10'    procedure T1;'#10'    procedure T2;'#10 +
    '    procedure T3;'#10'    procedure T4;'#10'    procedure T5;'#10'    procedure Ende;'#10'  end;'#10,
    'procedure TKette.T1;'#10'begin'#10'  Sleep(1);'#10 + ADirect + '  T2;'#10'end;'#10 +
    'procedure TKette.T2;'#10'begin'#10'  T3;'#10'end;'#10'procedure TKette.T3;'#10'begin'#10'  T4;'#10'end;'#10 +
    'procedure TKette.T4;'#10'begin'#10'  Ende;'#10'end;'#10'procedure TKette.T5;'#10'begin'#10'  T1;'#10'end;'#10 +
    'procedure TKette.Ende;'#10'begin'#10'end;'#10);
end;

procedure TEffectTargetTests.DepthLimitForbidsNoVcl;
begin
  // T1 bis T4 sind vier Ebenen; Ende bleibt ungelesen.
  Assert.AreEqual('blockiert (Warten: Sleep)', SummaryAt(ChainText(''), 'procedure TKette.T1'));
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL',
    SummaryAt(ChainText('').Replace('  T2;'#10'end;', '  T3;'#10'end;'), 'procedure TKette.T1'));
end;

procedure TEffectTargetTests.RoutineReachedOnShorterWayIsNotCutOff;
begin
  Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL', SummaryAt(ChainText('  Ende;'#10), 'procedure TKette.T1'));
end;

const
  cIncomplete = 'blockiert (Warten: Sleep) · unvollständig';

procedure TEffectTargetTests.PointerCallWithParensIsIncomplete;
begin
  Assert.AreEqual(cIncomplete, SummaryOfStatement('AProc();'));
end;

procedure TEffectTargetTests.PointerCallWithoutParensIsIncomplete;
begin
  Assert.AreEqual(cIncomplete, SummaryOfStatement('AProc;'));
  Assert.AreEqual(cIncomplete, SummaryOfStatement('FProc;'));
  Assert.AreEqual(cIncomplete, SummaryOfStatement('Self.FProc;'));
end;

procedure TEffectTargetTests.PointerInArrayIsIncomplete;
begin
  Assert.AreEqual(cIncomplete, SummaryOfStatement('FProcs[0]();'));
end;

/// <summary>Basisklasse mit zwei virtuellen Methoden, einem Nachfahren und ACalls Aufrufen im Wechsel in Alles.</summary>
function VirtualCallsText(ACalls: Integer): string;
var
  mIndex: Integer;
  mCalls: string;
begin
  mCalls := '';
  for mIndex := 0 to ACalls - 1 do
  begin
    mCalls := mCalls + Format('  M%d;'#10, [mIndex mod 2]);
  end;
  Result := CaseUnit('  TBasis = class'#10'    procedure M0; virtual;'#10'    procedure M1; virtual;'#10 +
    '    procedure Alles;'#10'  end;'#10 +
    '  TKind = class(TBasis)'#10'    procedure M0; override;'#10'    procedure M1; override;'#10'  end;'#10,
    'procedure TBasis.M0;'#10'begin'#10'end;'#10'procedure TBasis.M1;'#10'begin'#10'end;'#10 +
    'procedure TKind.M0;'#10'begin'#10'end;'#10'procedure TKind.M1;'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure TBasis.Alles;'#10'begin'#10 + mCalls + 'end;'#10);
end;

/// <summary>So oft fragt die Analyse bei ACalls virtuellen Aufrufen nach Nachfahren.</summary>
function SearchesOf(ACalls: Integer): Integer;
var
  mCounting: TCountingIndex;
  mIndex: ISymbolIndex;
  mText: string;
begin
  mText := VirtualCallsText(ACalls);
  mCounting := TCountingIndex.Create;
  mIndex := mCounting;
  FillCase(mIndex, mText);
  Assert.AreEqual('möglicherweise blockiert (Warten über TBasis.M1 → TKind.M1 → Sleep) · kein VCL',
    CaseEffects(mIndex, mText, 'procedure TBasis.Alles').Summary);
  Result := mCounting.Searches;
end;

procedure TEffectTargetTests.RepeatedVirtualCallsSearchOnce;
const
  cFew = 2;
  cMany = 40;
var
  mFew: Integer;
begin
  mFew := SearchesOf(cFew);
  Assert.IsTrue(mFew > 0);
  Assert.AreEqual(mFew, SearchesOf(cMany));
end;

/// <summary>Gestellte Uhr: Die ersten ACalls Fragen liegen am Anfang des Laufs, alle weiteren hinter der Zeitgrenze.
/// </summary>
function ClockAfter(ACalls: Integer): TEffectClock;
var
  mAsked: Integer;
begin
  mAsked := 0;
  Result :=
    function: Int64
    begin
      Inc(mAsked);
      Result := 0;
      if mAsked > ACalls then
      begin
        Result := TEffectAnalysis.cTimeLimitMs + 1;
      end;
    end;
end;

/// <summary>Wartet, ruft M0 und dann M1 auf (jede einmal).</summary>
function LimitText: string;
begin
  Result := VirtualCallsText(2).Replace('begin'#10'  M0;', 'begin'#10'  Sleep(1);'#10'  M0;');
end;

/// <summary>Wirkungen von TBasis.Alles aus LimitText mit der Uhr AClock (nil = Stoppuhr), dem Abbruch ACancelled (nil =
/// keiner) und dem Speicher ACache.</summary>
function StoppableEffects(const AIndex: ISymbolIndex; const AClock: TEffectClock; const ACancelled: TFunc<Boolean>;
  ACache: TEffectCache): TRoutineEffects;
var
  mResolver: TNameResolver;
  mSource: TEffectSource;
begin
  mResolver := TNameResolver.Create(AIndex);
  try
    mSource := TEffectSource.Create(mResolver, AIndex, TTestSource.Reader(cCaseFile, LimitText), ACache,
      TEffectAnalysis.cDefaultDepth);
    mSource.Clock := AClock;
    mSource.Cancelled := ACancelled;
    Result := TEffectAnalysis.Collect(mSource, SymbolAt(AIndex, LimitText, 'procedure TBasis.Alles'));
  finally
    mResolver.Free;
  end;
end;

/// <summary>Wie StoppableEffects ohne Abbruch.</summary>
function LimitedEffects(const AIndex: ISymbolIndex; const AClock: TEffectClock; ACache: TEffectCache):
  TRoutineEffects;
begin
  Result := StoppableEffects(AIndex, AClock, nil, ACache);
end;

/// <summary>Abbruch nach ACalls Fragen.</summary>
function CancelAfter(ACalls: Integer): TFunc<Boolean>;
var
  mAsked: Integer;
begin
  mAsked := 0;
  Result :=
    function: Boolean
    begin
      Inc(mAsked);
      Result := mAsked > ACalls;
    end;
end;

procedure TEffectTargetTests.TimeLimitStopsWithinBody;
const
  // Vor dem Rumpf, vor Sleep, vor M0 und dessen Suche, vor M1; vor der zweiten Suche ist die Zeit um.
  cInTime = 5;
  cMethods = 2;
var
  mCounting: TCountingIndex;
  mIndex: ISymbolIndex;
  mAll: Integer;
  mEffects: TRoutineEffects;
begin
  mCounting := TCountingIndex.Create;
  mIndex := mCounting;
  FillCase(mIndex, LimitText);
  Assert.IsFalse(LimitedEffects(mIndex, nil, nil).Truncated);
  mAll := mCounting.Searches;
  mEffects := LimitedEffects(mIndex, ClockAfter(cInTime), nil);
  Assert.IsTrue(mEffects.Truncated);
  Assert.AreEqual('blockiert (Warten: Sleep) · unvollständig', mEffects.Summary);
  Assert.AreEqual(mAll div cMethods, mCounting.Searches - mAll);
end;

procedure TEffectTargetTests.TimeLimitStopsBetweenCalls;
const
  // Vor dem Rumpf und vor dem ersten Aufruf; vor dem zweiten ist die Zeit um.
  cInTime = 2;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mSource: TEffectSource;
  mEffects: TRoutineEffects;
  mText: string;
begin
  mText := CaseUnit('  TBasis = class'#10'    procedure Alles;'#10'  end;'#10,
    'procedure TBasis.Alles;'#10'begin'#10'  Sleep(1);'#10'  TFile.ReadAllText(''a'');'#10'end;'#10);
  mIndex := TSymbolIndex.Create;
  FillCase(mIndex, mText);
  mResolver := TNameResolver.Create(mIndex);
  try
    mSource := TEffectSource.Create(mResolver, mIndex, TTestSource.Reader(cCaseFile, mText), nil,
      TEffectAnalysis.cDefaultDepth);
    mSource.Clock := ClockAfter(cInTime);
    mEffects := TEffectAnalysis.Collect(mSource, SymbolAt(mIndex, mText, 'procedure TBasis.Alles'));
  finally
    mResolver.Free;
  end;
  Assert.IsTrue(mEffects.Truncated);
  Assert.AreEqual('blockiert (Warten: Sleep) · unvollständig', mEffects.Summary);
end;

procedure TEffectTargetTests.CutBodyIsNotCached;
var
  mCache: TEffectCache;
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  FillCase(mIndex, LimitText);
  mCache := TEffectCache.Create;
  try
    Assert.IsTrue(LimitedEffects(mIndex, ClockAfter(1), mCache).Truncated);
    Assert.AreEqual(0, Integer(mCache.Count));
    Assert.AreEqual('blockiert (Warten: Sleep) · kein VCL', LimitedEffects(mIndex, nil, mCache).Summary);
    Assert.IsTrue(mCache.Count > 0);
  finally
    mCache.Free;
  end;
end;

procedure TEffectTargetTests.CancelledRequestStopsRun;
var
  mCache: TEffectCache;
  mIndex: ISymbolIndex;
  mEffects: TRoutineEffects;
begin
  mIndex := TSymbolIndex.Create;
  FillCase(mIndex, LimitText);
  mCache := TEffectCache.Create;
  try
    mEffects := StoppableEffects(mIndex, nil, CancelAfter(0), mCache);
    Assert.IsTrue(mEffects.Truncated, 'vor dem ersten Rumpf');
    Assert.AreEqual(0, Integer(Length(mEffects.Sites)));
    Assert.AreEqual('blockiert (Warten: Sleep) · unvollständig',
      StoppableEffects(mIndex, nil, CancelAfter(1), mCache).Summary, 'mitten im Rumpf');
    Assert.AreEqual(0, Integer(mCache.Count));
  finally
    mCache.Free;
  end;
end;

{ TEffectAccessTests }

const
  cMaske =
    '  TLesen = reference to function: string;'#10 +
    '  TDaten = class'#10 +
    '    FTitel: string;'#10 +
    '    function Name: string;'#10 +
    '    function Titel: string; virtual;'#10 +
    '    function Hole(A: Integer): string; overload;'#10 +
    '    function Hole: string; overload;'#10 +
    '  end;'#10 +
    '  TKind = class(TDaten)'#10 +
    '    function Titel: string; override;'#10 +
    '    procedure Start;'#10 +
    '  end;'#10 +
    '  TMeinLabel = class(TLabel)'#10 +
    '  published'#10 +
    '    property Caption;'#10 +
    '  end;'#10 +
    '  TMaske = class(TForm)'#10 +
    '  private'#10 +
    '    FLabel: TLabel;'#10 +
    '    FMein: TMeinLabel;'#10 +
    '    FDaten: TDaten;'#10 +
    '    FMaske: TMaske;'#10 +
    '    FLeser: TLesen;'#10 +
    '    FEreignis: TProc<string>;'#10 +
    '    FPruefer: TFunc<Boolean>;'#10 +
    '    FAdresse: Pointer;'#10 +
    '    FWert: string;'#10 +
    '    FZahl: Integer;'#10 +
    '    FZahlen: array of Integer;'#10 +
    '    FNamen: TArray<string>;'#10 +
    '    FOffen: TFremdeListe;'#10 +
    '    FAusrichtung: TAusrichtung;'#10 +
    '    function GetText: string;'#10 +
    '    procedure SetText(const AText: string);'#10 +
    '    function GetZeile(AIndex: Integer): string;'#10 +
    '    procedure SetZeile(AIndex: Integer; const AText: string);'#10 +
    '  public'#10 +
    '    function LadeText: string;'#10 +
    '    procedure Nimm(ALeser: TLesen);'#10 +
    '    procedure Schreib(const AText: string);'#10 +
    '    procedure Fremd;'#10 +
    '    procedure Ruf;'#10 +
    '    property Text: string read GetText write SetText;'#10 +
    '    property Wert: string read FWert write FWert;'#10 +
    '    property Zeilen[AIndex: Integer]: string read GetZeile write SetZeile; default;'#10 +
    '  end;'#10;
  cMaskeBodies =
    'function TDaten.Name: string;'#10'begin'#10'  Result := TFile.ReadAllText(''n'');'#10'end;'#10 +
    'function TDaten.Titel: string;'#10'begin'#10'  Titel := ''abc'';'#10'  SetLength(Titel, 2);'#10'  Sleep(1);'#10 +
    'end;'#10 +
    'function TDaten.Hole(A: Integer): string;'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'function TDaten.Hole: string;'#10'begin'#10'  Result := TFile.ReadAllText(''h'');'#10'end;'#10 +
    'function TKind.Titel: string;'#10'begin'#10'  Result := TFile.ReadAllText(''t'');'#10'end;'#10 +
    'procedure TKind.Start;'#10'begin'#10'  FTitel := inherited Titel;'#10'end;'#10 +
    'function TMaske.GetText: string;'#10'begin'#10'  Result := TFile.ReadAllText(''g'');'#10'end;'#10 +
    'procedure TMaske.SetText(const AText: string);'#10'begin'#10'  FLabel.Caption := AText;'#10'end;'#10 +
    'function TMaske.GetZeile(AIndex: Integer): string;'#10'begin'#10'  Result := TFile.ReadAllText(''z'');'#10 +
    'end;'#10 +
    'procedure TMaske.SetZeile(AIndex: Integer; const AText: string);'#10'begin'#10'  FLabel.Caption := AText;'#10 +
    'end;'#10 +
    'function TMaske.LadeText: string;'#10'begin'#10'  Result := TFile.ReadAllText(''a'');'#10 +
    '  Caption := Result;'#10'end;'#10 +
    'procedure TMaske.Nimm(ALeser: TLesen);'#10'begin'#10'end;'#10 +
    'procedure TMaske.Schreib(const AText: string);'#10'begin'#10'end;'#10 +
    'procedure TMaske.Fremd; external ''fremd.dll'';'#10;
  cWaits = 'blockiert (Warten: Sleep)';
  cWaitsWithoutVcl = cWaits + ' · kein VCL';

/// <summary>Unit mit dem Formular TMaske, dessen Methode Ruf AStatements ausführt.</summary>
function MaskeText(const AStatements: string): string;
begin
  Result := CaseUnit(cMaske, cMaskeBodies + 'procedure TMaske.Ruf;'#10'var'#10'  mLokal: string;'#10'begin'#10'  ' +
    AStatements + #10'end;'#10);
end;

/// <summary>Wirkungen der Routine an AMarker in AText.</summary>
function EffectsAt(const AText, AMarker: string): TRoutineEffects;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  FillCase(mIndex, AText);
  Result := CaseEffects(mIndex, AText, AMarker);
end;

function TEffectAccessTests.SummaryOf(const AStatements: string): string;
begin
  Result := EffectsAt(MaskeText(AStatements), 'procedure TMaske.Ruf').Summary;
end;

procedure TEffectAccessTests.CheckAll(const AExpected: string; const AStatements: TArray<string>);
var
  mStatement: string;
begin
  for mStatement in AStatements do
  begin
    Assert.AreEqual(AExpected, SummaryOf(mStatement), mStatement);
  end;
end;

procedure TEffectAccessTests.CheckAfterSleep(const AExpected: string; const AStatements: TArray<string>);
var
  mStatement: string;
begin
  for mStatement in AStatements do
  begin
    Assert.AreEqual(AExpected, SummaryOf('Sleep(1); ' + mStatement), mStatement);
  end;
end;

procedure TEffectAccessTests.PropertyWithoutReceiverIsVclAccess;
begin
  CheckAfterSleep(cWaits + ' · VCL-Zugriff (TForm.Caption)', ['Caption := ''x'';', 'FWert := Caption;',
    'mLokal := Self.Caption;', 'if Caption = '''' then ;', 'FWert := inherited Caption;']);
end;

procedure TEffectAccessTests.PropertyInWithIsVclAccess;
begin
  Assert.AreEqual(cWaits + ' · VCL-Zugriff (TLabel.Caption)', SummaryOf('Sleep(1); with FLabel do Caption := ''x'';'));
end;

procedure TEffectAccessTests.RedeclaredVclPropertyIsVclAccess;
begin
  Assert.AreEqual('VCL-Zugriff (TMeinLabel.Caption)', SummaryOf('FMein.Caption := ''x'';'));
end;

procedure TEffectAccessTests.VclVariableIsVclAccess;
begin
  Assert.AreEqual('VCL-Zugriff (Anwendung)', SummaryOf('if Anwendung <> nil then ;'));
end;

procedure TEffectAccessTests.VclTypesAndConstantsAreNoAccess;
begin
  CheckAfterSleep(cWaitsWithoutVcl, ['FZahl := clRot;', 'FAusrichtung := auLinks;',
    'FAusrichtung := TAusrichtung.auLinks;', 'if FDaten is TLabel then ;',
    'if FAusrichtung = Vcl.StdCtrls.auLinks then ;', 'FLabel := FMein as TLabel;', 'FLabel := FMein as TUnbekannt;']);
end;

procedure TEffectAccessTests.FunctionWithoutParensIsFollowed;
begin
  CheckAll('blockiert (Datei-IO über TMaske.LadeText → TFile.ReadAllText) · ' +
    'VCL-Zugriff (TMaske.LadeText → TForm.Caption)', ['FWert := LadeText();', 'FWert := LadeText;',
    'if LadeText = '''' then ;', 'Schreib(Self.LadeText);', 'Schreib(LadeText + ''x'');', 'Schreib(LadeText);',
    'with FDaten do FTitel := LadeText;', 'if LadeText[1] = ''a'' then ;']);
  CheckAll('blockiert (Datei-IO über TDaten.Name → TFile.ReadAllText) · kein VCL', ['FWert := FDaten.Name;',
    'with FDaten do FWert := Name;', 'mLokal := FDaten.Name + FWert;']);
end;

procedure TEffectAccessTests.InheritedFunctionInExpressionIsFollowed;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  mEffects := EffectsAt(MaskeText(''), 'procedure TKind.Start');
  Assert.IsTrue(mEffects.Find(TEffectKind.Wait, mSite));
  Assert.AreEqual('TDaten.Titel', string.Join(',', mSite.Path));
  Assert.IsFalse(mEffects.Find(TEffectKind.FileIo, mSite));
end;

procedure TEffectAccessTests.OverloadWithoutArgumentsIsChosen;
begin
  Assert.AreEqual('blockiert (Datei-IO über TDaten.Hole → TFile.ReadAllText) · kein VCL',
    SummaryOf('FWert := FDaten.Hole;'));
end;

procedure TEffectAccessTests.GetterAndSetterAreFollowed;
begin
  CheckAll('blockiert (Datei-IO über TMaske.GetText → TFile.ReadAllText) · kein VCL', ['FWert := Text;',
    'FWert := Self.Text;', 'Schreib(Text);']);
  CheckAll('VCL-Zugriff (TMaske.SetText → TLabel.Caption)', ['Text := ''x'';', 'Self.Text := FWert;']);
end;

procedure TEffectAccessTests.IndexedAndDefaultPropertyAreFollowed;
begin
  CheckAll('blockiert (Datei-IO über TMaske.GetZeile → TFile.ReadAllText) · kein VCL', ['FWert := Zeilen[0];',
    'FWert := Self.Zeilen[0];', 'FWert := FMaske[0];']);
  CheckAll('VCL-Zugriff (TMaske.SetZeile → TLabel.Caption)', ['Zeilen[0] := ''x'';', 'FMaske[0] := ''x'';']);
end;

procedure TEffectAccessTests.PropertyOnFieldHasNoEffect;
begin
  CheckAfterSleep(cWaitsWithoutVcl, ['Wert := Wert + ''x'';', 'FWert := FMaske.Wert;', 'FZahl := FZahlen[0];',
    'FZahlen[FZahl] := 1;', 'if Wert[1] = ''a'' then ;']);
end;

procedure TEffectAccessTests.RoutineAsValueIsNotCalled;
begin
  CheckAfterSleep(cWaitsWithoutVcl, ['FLeser := LadeText;', 'Nimm(LadeText);', 'Nimm(Self.LadeText);',
    'FAdresse := @LadeText;', 'FAdresse := @TMaske.LadeText;', 'FEreignis := SetText;', 'Nimm(FLeser);',
    'var mLeser: TLesen := LadeText;']);
end;

procedure TEffectAccessTests.OwnFunctionResultIsNotCalled;
var
  mEffects: TRoutineEffects;
  mSite: TEffectSite;
begin
  // TKind.Titel liest eine Datei: Als Aufruf gezählt, stünde sie hier als mögliche Umsetzung.
  mEffects := EffectsAt(MaskeText(''), 'function TDaten.Titel');
  Assert.IsTrue(mEffects.Find(TEffectKind.Wait, mSite));
  Assert.IsFalse(mEffects.Find(TEffectKind.FileIo, mSite));
end;

procedure TEffectAccessTests.NameWithoutResolutionForbidsNoVcl;
begin
  CheckAfterSleep(cWaits, ['FWert := Unbekannt;', 'Unbekannt := FWert;', 'FWert := FLabel.Unbekannt;',
    'with Unbekannt do FWert := Name;', 'FWert := FOffen[0];', 'FAdresse := THTTPClient.Create;', 'asm end;']);
end;

procedure TEffectAccessTests.BuiltinNamesAndLocalsAllowNoVcl;
begin
  CheckAfterSleep(cWaitsWithoutVcl, ['mLokal := FWert;', 'if True and not False then ;', 'FLabel := nil;',
    'FMaske := Self;', 'var mNeu := 1; FZahl := mNeu;', 'try except on E: Exception do ; end;',
    'goto Marke; Marke: FZahl := 1;']);
end;

procedure TEffectAccessTests.BuiltinCallsAllowNoVcl;
begin
  CheckAfterSleep(cWaitsWithoutVcl, ['FZahl := Length(FWert);', 'Inc(FZahl);', 'SetLength(FWert, 2);',
    'if Assigned(FLeser) then ;', 'if FZahl = 1 then Exit;', 'while True do Break;', 'FZahl := Integer(FLabel);']);
end;

procedure TEffectAccessTests.PointerInBuiltinCallIsIncomplete;
begin
  // Length braucht das Ergebnis der Funktion hinter dem Zeiger.
  CheckAfterSleep(cWaits + ' · unvollständig', ['FZahl := Length(FLeser);']);
  Assert.AreEqual(cWaits + ' · unvollständig', EffectsAt(MaskeText('Sleep(1); Exit(FLeser);').Replace('procedure Ruf;',
    'function Ruf: string;').Replace('procedure TMaske.Ruf;', 'function TMaske.Ruf: string;'),
    'function TMaske.Ruf').Summary);
end;

procedure TEffectAccessTests.RoutineWithoutReadableBodyForbidsNoVcl;
begin
  Assert.AreEqual(cWaits, SummaryOf('Sleep(1); Fremd;'));
end;

procedure TEffectAccessTests.PointerReadForItsResultIsIncomplete;
begin
  CheckAfterSleep(cWaits + ' · unvollständig', ['if FPruefer then ;', 'FWert := FLeser;', 'Schreib(FLeser);']);
end;

procedure TEffectAccessTests.PointerInParensOrComparisonIsIncomplete;
begin
  CheckAfterSleep(cWaits + ' · unvollständig', ['if (FPruefer) then ;', 'if ((FPruefer)) and (FZahl = 1) then ;',
    'if FPruefer = True then ;', 'if False <> (FPruefer) then ;', 'FWert := (FLeser);', 'Schreib((FLeser));',
    'if FLeser = FWert then ;']);
  CheckAfterSleep(cWaitsWithoutVcl, ['if @FLeser = nil then ;', 'if (@FLeser <> nil) then ;', 'FLeser := (FLeser);',
    'Nimm((FLeser));']);
end;

procedure TEffectAccessTests.SameNameInOtherScopeIsResolvedAgain;
begin
  CheckAfterSleep(cWaits + ' · VCL-Zugriff (TForm.Caption)', [
    'begin var Caption: string; Caption := ''a''; end; Caption := ''b'';',
    'for var Caption in FNamen do FWert := Caption; FWert := Caption;',
    'try except on Caption: Exception do raise Caption; end; FWert := Caption;']);
  CheckAll('blockiert (Datei-IO über TMaske.GetText → TFile.ReadAllText) · VCL-Zugriff (TLabel.Caption)', [
    'FWert := Text; with FLabel do FWert := Caption;']);
end;

/// <summary>Wirkungen von TMaske.Ruf mit den Anweisungen AStatements und der Uhr AClock.</summary>
function TimedEffects(const AStatements: string; const AClock: TEffectClock): TRoutineEffects;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mSource: TEffectSource;
  mText: string;
begin
  mText := MaskeText(AStatements);
  mIndex := TSymbolIndex.Create;
  FillCase(mIndex, mText);
  mResolver := TNameResolver.Create(mIndex);
  try
    mSource := TEffectSource.Create(mResolver, mIndex, TTestSource.Reader(cCaseFile, mText), nil,
      TEffectAnalysis.cDefaultDepth);
    mSource.Clock := AClock;
    Result := TEffectAnalysis.Collect(mSource, SymbolAt(mIndex, mText, 'procedure TMaske.Ruf'));
  finally
    mResolver.Free;
  end;
end;

procedure TEffectAccessTests.TimeLimitStopsBetweenAccesses;
const
  // Vor dem Rumpf und vor dem ersten Zugriff; vor dem zweiten ist die Zeit um.
  cInTime = 2;
begin
  Assert.AreEqual(cWaits + ' · unvollständig',
    TimedEffects('Sleep(1); FWert := mLokal; Caption := FWert;', ClockAfter(cInTime)).Summary);
end;

/// <summary>Wie oft die Uhr gefragt wird, wenn dieselbe Anweisung ACount-mal dasteht: vor jedem Rumpf und vor jedem
/// Zugriff, der aufzulösen ist.</summary>
function ClockCallsOf(ACount: Integer): Integer;
var
  mAsked, mIndex: Integer;
  mStatements: string;
  mClock: TEffectClock;
begin
  mAsked := 0;
  mClock :=
    function: Int64
    begin
      Inc(mAsked);
      Result := 0;
    end;
  mStatements := 'Sleep(1);';
  for mIndex := 1 to ACount do
  begin
    mStatements := mStatements + #10'  FWert := Wert + mLokal + FDaten.FTitel;';
  end;
  Assert.AreEqual(cWaitsWithoutVcl, TimedEffects(mStatements, mClock).Summary);
  Result := mAsked;
end;

procedure TEffectAccessTests.RepeatedNamesAreResolvedOnce;
const
  cMany = 100;
begin
  Assert.AreEqual(ClockCallsOf(1), ClockCallsOf(cMany));
end;

end.
