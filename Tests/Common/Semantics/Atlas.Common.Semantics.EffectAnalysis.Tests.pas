unit Atlas.Common.Semantics.EffectAnalysis.Tests;

// Wirkungen einer Routine (#3928): blockierende Aufrufe über Aufrufketten, VCL-Zugriff, Threads, Tiefe, Rekursion,
// mögliche Ziele virtueller Aufrufe, nicht verfolgte Aufrufe, Zwischenspeicher und Laufzeit.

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

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SourceText;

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
  finally
    mResolver.Free;
  end;
end;

end.
