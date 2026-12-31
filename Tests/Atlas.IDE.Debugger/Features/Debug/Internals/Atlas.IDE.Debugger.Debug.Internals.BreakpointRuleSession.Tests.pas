unit Atlas.IDE.Debugger.Debug.Internals.BreakpointRuleSession.Tests;

// Regeln der Haltepunkte (#864) mit Ablage und Zustand je Sitzung: Laden und Speichern, Suchen und Verschieben,
// Scharfschalten über den Auslöser, „nur einmal“ und der Hinweis nach vielen übergangenen Halten (#2548).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBreakpointRuleSessionTests = class
  private
    FFolder: string;
    FSession: IAtlasBreakpointRuleSession;
    /// <summary>Regel an Kunde.pas, Zeile 5, die der Haltepunkt in Zeile 1 auslöst.</summary>
    function Dependent(ADepend: TAtlasDependMode): TAtlasBreakpointRule;
    /// <summary>Atlas schaltet den Haltepunkt der Regel, und zwar ein.</summary>
    function IsOn(const ARule: TAtlasBreakpointRule): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SaveAndLoad;
    [Test]
    procedure LoadWithoutUsableFileHasNoRules;
    [Test]
    procedure SaveReportsReason;
    [Test]
    procedure FindPutAndMove;
    [Test]
    procedure RulesAreACopy;
    [Test]
    procedure TriggerArmsAndOnceDisarms;
    [Test]
    procedure MissingTriggerKeepsRuleArmed;
    [Test]
    procedure HitsCountPerSession;
    [Test]
    procedure WarnsOnceAfterManyCallerSkips;
    /// <summary>Regel ohne Auslöser: Ein ausgeschalteter Haltepunkt bleibt aus, auch beim Entfernen der Regel
    /// (#4570).</summary>
    [Test]
    procedure RuleWithoutTriggerDoesNotSwitch;
    /// <summary>Auslöser entfernt: Der von Atlas ausgeschaltete Haltepunkt geht wieder an, außerhalb einer Sitzung
    /// nicht.</summary>
    [Test]
    procedure DroppedTriggerReleasesBreakpoint;
    /// <summary>Verschieben während der Sitzung: Treffer zählen weiter; eine Regel am Ziel bleibt die einzige
    /// (#4570).</summary>
    [Test]
    procedure MoveKeepsHitsAndTargetRule;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRuleSession,
  Atlas.Tests.TempFolder;

const
  cKunde = 'C:\App\Kunde.pas';

function MainThread: TAtlasStopThread;
begin
  Result := TAtlasStopThread.Create('Main', 1, 1);
end;

{ TAtlasBreakpointRuleSessionTests }

procedure TAtlasBreakpointRuleSessionTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRuleSession' + IntToStr(Random(MaxInt)));
  FSession := TAtlasBreakpointRuleSession.Create(FFolder);
end;

procedure TAtlasBreakpointRuleSessionTests.TearDown;
begin
  FSession := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasBreakpointRuleSessionTests.Dependent(ADepend: TAtlasDependMode): TAtlasBreakpointRule;
begin
  Result := Default(TAtlasBreakpointRule);
  Result.FileName := cKunde;
  Result.Line := 5;
  Result.HitCount := 1;
  Result.Depend := ADepend;
  Result.TriggerFile := cKunde;
  Result.TriggerLine := 1;
end;

function TAtlasBreakpointRuleSessionTests.IsOn(const ARule: TAtlasBreakpointRule): Boolean;
begin
  Assert.IsTrue(FSession.Switches(ARule, Result), 'mit Auslöser schaltet Atlas');
end;

procedure TAtlasBreakpointRuleSessionTests.SaveAndLoad;
var
  mOther: IAtlasBreakpointRuleSession;
  mRule: TAtlasBreakpointRule;
  mError: string;
begin
  FSession.Put(Dependent(TAtlasDependMode.Once));
  Assert.IsTrue(FSession.Save(mError), mError);
  Assert.AreEqual('', mError);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'breakpoint-rules.json')));
  mOther := TAtlasBreakpointRuleSession.Create(FFolder);
  Assert.IsTrue(mOther.IsEmpty, 'erst nach Load');
  mOther.Load;
  Assert.IsFalse(mOther.IsEmpty);
  Assert.IsTrue(mOther.RuleAt(cKunde, 5, mRule));
  Assert.IsTrue(mRule.Depend = TAtlasDependMode.Once);
  Assert.AreEqual(1, mRule.TriggerLine);
end;

procedure TAtlasBreakpointRuleSessionTests.LoadWithoutUsableFileHasNoRules;
begin
  FSession.Put(Dependent(TAtlasDependMode.Once));
  FSession.Load;
  Assert.IsTrue(FSession.IsEmpty, 'ohne Datei');
  FSession.Put(Dependent(TAtlasDependMode.Once));
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'breakpoint-rules.json'), 'kein JSON');
  FSession.Load;
  Assert.IsTrue(FSession.IsEmpty, 'unbrauchbare Datei');
end;

procedure TAtlasBreakpointRuleSessionTests.SaveReportsReason;
var
  mSession: IAtlasBreakpointRuleSession;
  mFile, mError: string;
begin
  // Eine Datei steht dort, wo der Ordner sein müsste.
  TDirectory.CreateDirectory(FFolder);
  mFile := TPath.Combine(FFolder, 'belegt');
  TFile.WriteAllText(mFile, '');
  mSession := TAtlasBreakpointRuleSession.Create(mFile);
  Assert.IsFalse(mSession.Save(mError));
  Assert.AreNotEqual('', mError);
end;

procedure TAtlasBreakpointRuleSessionTests.FindPutAndMove;
var
  mRule: TAtlasBreakpointRule;
begin
  mRule := Dependent(TAtlasDependMode.UntilEnd);
  FSession.Put(mRule);
  Assert.IsFalse(FSession.HasCallers(cKunde));
  mRule.Caller := 'TImport.*';
  FSession.Put(mRule);
  Assert.AreEqual(1, Integer(Length(FSession.Rules)), 'ersetzt');
  Assert.IsTrue(FSession.HasCallers('c:\app\KUNDE.pas'));
  Assert.IsFalse(FSession.HasCallers('C:\App\Lager.pas'));
  FSession.Move(cKunde, 5, 9);
  Assert.IsFalse(FSession.RuleAt(cKunde, 5, mRule));
  Assert.AreEqual('', mRule.FileName, 'ohne Regel leer');
  Assert.IsTrue(FSession.RuleAt(cKunde, 9, mRule));
  FSession.Move(cKunde, 1, 2);
  Assert.IsTrue(FSession.RuleAt(cKunde, 9, mRule));
  Assert.AreEqual(2, mRule.TriggerLine, 'der Auslöser zieht mit');
  mRule := Default(TAtlasBreakpointRule);
  mRule.FileName := cKunde;
  mRule.Line := 9;
  FSession.Put(mRule);
  Assert.IsTrue(FSession.IsEmpty, 'leere Regel entfällt');
end;

procedure TAtlasBreakpointRuleSessionTests.RulesAreACopy;
var
  mRules: TAtlasBreakpointRuleList;
begin
  FSession.Put(Dependent(TAtlasDependMode.Once));
  mRules := FSession.Rules;
  mRules[0].Line := 77;
  Assert.AreEqual(5, FSession.Rules[0].Line);
end;

procedure TAtlasBreakpointRuleSessionTests.TriggerArmsAndOnceDisarms;
var
  mRule: TAtlasBreakpointRule;
  mWarn: Boolean;
begin
  mRule := Dependent(TAtlasDependMode.Once);
  FSession.Put(mRule);
  FSession.BeginSession;
  FSession.StartRule(mRule, False);
  Assert.IsFalse(IsOn(mRule), 'wartet auf den Auslöser');
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Continue, 'unscharf');
  Assert.AreEqual(0, Integer(Length(FSession.TriggeredBy(cKunde, 5))));
  Assert.AreEqual(1, Integer(Length(FSession.TriggeredBy(cKunde, 1))));
  Assert.IsTrue(FSession.Arm(mRule));
  Assert.IsFalse(FSession.Arm(mRule), 'schon scharf');
  Assert.IsTrue(IsOn(mRule));
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Stop);
  Assert.IsFalse(IsOn(mRule), 'nur einmal');
end;

procedure TAtlasBreakpointRuleSessionTests.MissingTriggerKeepsRuleArmed;
var
  mRule: TAtlasBreakpointRule;
begin
  mRule := Dependent(TAtlasDependMode.UntilEnd);
  FSession.StartRule(mRule, True);
  Assert.IsTrue(IsOn(mRule));
  Assert.IsFalse(FSession.Arm(mRule), 'war scharf');
  FSession.EndSession;
  Assert.IsFalse(IsOn(mRule), 'ohne Zustand gilt der Anfang');
end;

procedure TAtlasBreakpointRuleSessionTests.HitsCountPerSession;
var
  mRule: TAtlasBreakpointRule;
  mWarn: Boolean;
begin
  mRule := Default(TAtlasBreakpointRule);
  mRule.FileName := cKunde;
  mRule.Line := 5;
  mRule.Hit := TAtlasHitMode.Exactly;
  mRule.HitCount := 2;
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Continue);
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Stop, 'zweiter Treffer');
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Continue);
  FSession.BeginSession;
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Continue);
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Stop, 'neue Sitzung');
end;

procedure TAtlasBreakpointRuleSessionTests.WarnsOnceAfterManyCallerSkips;
var
  mRule: TAtlasBreakpointRule;
  mWarn: Boolean;
  mIndex, mWarnings, mWarnedAt: Integer;
begin
  mRule := Default(TAtlasBreakpointRule);
  mRule.FileName := cKunde;
  mRule.Line := 5;
  mRule.Caller := 'TImport.*';
  mWarnings := 0;
  mWarnedAt := 0;
  for mIndex := 1 to 2 * cAtlasCallerSkipWarn do
  begin
    FSession.Decide(mRule, MainThread, mWarn);
    if mWarn then
    begin
      Inc(mWarnings);
      mWarnedAt := mIndex;
    end;
  end;
  Assert.AreEqual(1, mWarnings);
  Assert.AreEqual(cAtlasCallerSkipWarn, mWarnedAt);
end;

procedure TAtlasBreakpointRuleSessionTests.RuleWithoutTriggerDoesNotSwitch;
var
  mRule, mNone: TAtlasBreakpointRule;
  mOn: Boolean;
begin
  mRule := Default(TAtlasBreakpointRule);
  mRule.FileName := cKunde;
  mRule.Line := 5;
  mRule.Hit := TAtlasHitMode.AtLeast;
  mRule.HitCount := 3;
  FSession.Put(mRule);
  FSession.BeginSession;
  FSession.StartRule(mRule, False);
  Assert.IsFalse(FSession.Switches(mRule, mOn));
  mNone := Default(TAtlasBreakpointRule);
  mNone.FileName := cKunde;
  mNone.Line := 5;
  Assert.IsFalse(FSession.Releases(mRule, mNone), 'Atlas hat ihn nicht ausgeschaltet');
end;

procedure TAtlasBreakpointRuleSessionTests.DroppedTriggerReleasesBreakpoint;
var
  mRule, mOther: TAtlasBreakpointRule;
begin
  mRule := Dependent(TAtlasDependMode.UntilEnd);
  mOther := mRule;
  mOther.Depend := TAtlasDependMode.None;
  mOther.Hit := TAtlasHitMode.AtLeast;
  Assert.IsFalse(FSession.Releases(mRule, mOther), 'keine Sitzung');
  FSession.StartRule(mRule, False);
  Assert.IsTrue(FSession.Releases(mRule, mOther));
  Assert.IsFalse(FSession.Releases(mRule, mRule), 'Auslöser bleibt');
  FSession.EndSession;
  Assert.IsFalse(FSession.Releases(mRule, mOther), 'Sitzung zu Ende');
end;

procedure TAtlasBreakpointRuleSessionTests.MoveKeepsHitsAndTargetRule;
var
  mRule, mOther: TAtlasBreakpointRule;
  mWarn: Boolean;
begin
  mRule := Default(TAtlasBreakpointRule);
  mRule.FileName := cKunde;
  mRule.Line := 5;
  mRule.Hit := TAtlasHitMode.Exactly;
  mRule.HitCount := 2;
  FSession.Put(mRule);
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Continue);
  FSession.Move(cKunde, 5, 9);
  Assert.IsTrue(FSession.RuleAt(cKunde, 9, mRule));
  Assert.IsTrue(FSession.Decide(mRule, MainThread, mWarn) = TAtlasRuleDecision.Stop, 'zweiter Treffer');
  mOther := mRule;
  mOther.Line := 12;
  mOther.HitCount := 7;
  FSession.Put(mOther);
  FSession.Move(cKunde, 9, 12);
  Assert.AreEqual(1, Integer(Length(FSession.Rules)));
  Assert.IsTrue(FSession.RuleAt(cKunde, 12, mRule));
  Assert.AreEqual(7, mRule.HitCount, 'die Regel am Ziel bleibt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakpointRuleSessionTests);

end.
