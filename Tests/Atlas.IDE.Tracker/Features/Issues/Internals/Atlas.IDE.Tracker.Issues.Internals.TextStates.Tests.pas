unit Atlas.IDE.Tracker.Issues.Internals.TextStates.Tests;

// Zustände hinter den Issue-Kennungen im Text (#2645): Zwischenspeicher, nacheinander nachladen, begrenzen, bei
// Fehlern aufhören, alte Antworten verwerfen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks,
  Atlas.IDE.Tracker.Issues.Internals.TextStates;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTextStatesTests = class
  private
    FLookups: IAtlasIssueLookups;
    FStates: TAtlasIssueTextStates;
    FChanged: Integer;
    /// <summary>Kennungen „#1“ bis „#ACount“ in AUrl.</summary>
    class function Links(ACount: Integer; const AUrl: string = ''): TArray<TAtlasIssueTextLink>; static;
    /// <summary>Abgefragte Kennungen, mit Leerzeichen verbunden.</summary>
    function Asked: string;
    /// <summary>Älteste offene Abfrage beantworten; AState '' = Fehler AError.</summary>
    procedure Answer(const AState: string; AError: TAtlasCiFetchError = TAtlasCiFetchError.None);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Immer nur eine Abfrage; am Ende eine Meldung.</summary>
    [Test]
    procedure AsksOneAfterAnother;
    /// <summary>Frisches aus dem Zwischenspeicher fragt Atlas nicht, Veraltetes zeigt es bis zur Antwort.</summary>
    [Test]
    procedure UsesCache;
    [Test]
    procedure StopsAtLimit;
    /// <summary>Nicht gefunden: weiter; nicht erreichbar: die übrigen Kennungen des Servers entfallen.</summary>
    [Test]
    procedure ErrorsDropServer;
    /// <summary>Nach Cancel oder für ein anderes Issue zählen alte Antworten nicht.</summary>
    [Test]
    procedure IgnoresOldAnswers;
    /// <summary>Ein Abbruch mitten im Nachladen ist genau einmal nachzuholen; was schon da war, zeigt Atlas dann auch
    /// (#4307).</summary>
    [Test]
    procedure CancelledLoadIsCaughtUp;
    /// <summary>Ein neues Load erledigt den früheren Abbruch.</summary>
    [Test]
    procedure NextLoadForgetsTheCancel;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Kurzabfrage aus dem Speicher: merkt sich Abfragen, beantwortet sie der Test.</summary>
  TFakeLookups = class(TInterfacedObject, IAtlasIssueLookups)
  private
    FAsked: TArray<string>;
    FWaiting: TList<TAtlasIssueLookupDone>;
    FKeys: TList<string>;
    FStates: TDictionary<string, string>;
    FStale: string;
  public
    constructor Create;
    destructor Destroy; override;
    { IAtlasIssueLookups }
    function Peek(const ATarget: TAtlasTrackerTarget; const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean;
    function Fresh(const ADetails: TAtlasTrackerDetails): Boolean;
    procedure Lookup(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasIssueLookupDone);
    /// <summary>Älteste Abfrage beantworten.</summary>
    procedure Answer(const AState: string; AError: TAtlasCiFetchError);
    property Asked: TArray<string> read FAsked;
    property States: TDictionary<string, string> read FStates;
    /// <summary>Kennung, deren Stand veraltet ist.</summary>
    property Stale: string read FStale write FStale;
  end;

{ TFakeLookups }

constructor TFakeLookups.Create;
begin
  inherited Create;
  FWaiting := TList<TAtlasIssueLookupDone>.Create;
  FKeys := TList<string>.Create;
  FStates := TDictionary<string, string>.Create;
end;

destructor TFakeLookups.Destroy;
begin
  FStates.Free;
  FKeys.Free;
  FWaiting.Free;
  inherited Destroy;
end;

function TFakeLookups.Peek(const ATarget: TAtlasTrackerTarget; const AKey: string;
  out ADetails: TAtlasTrackerDetails): Boolean;
var
  mState: string;
begin
  ADetails := TAtlasTrackerDetails.Empty;
  Result := FStates.TryGetValue(AKey, mState);
  if Result then
  begin
    ADetails.Key := AKey;
    ADetails.State := mState;
  end;
end;

function TFakeLookups.Fresh(const ADetails: TAtlasTrackerDetails): Boolean;
begin
  Result := ADetails.Key <> FStale;
end;

procedure TFakeLookups.Lookup(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ADone: TAtlasIssueLookupDone);
begin
  FAsked := FAsked + [AKey];
  FKeys.Add(AKey);
  FWaiting.Add(ADone);
end;

procedure TFakeLookups.Answer(const AState: string; AError: TAtlasCiFetchError);
var
  mDone: TAtlasIssueLookupDone;
  mDetails: TAtlasTrackerDetails;
begin
  mDone := FWaiting[0];
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.State := AState;
  if AState <> '' then
  begin
    FStates.AddOrSetValue(FKeys[0], AState);
  end;
  FWaiting.Delete(0);
  FKeys.Delete(0);
  mDone(AState <> '', mDetails, AError);
end;

{ TAtlasIssueTextStatesTests }

procedure TAtlasIssueTextStatesTests.Setup;
begin
  FLookups := TFakeLookups.Create;
  FChanged := 0;
  FStates := TAtlasIssueTextStates.Create(FLookups,
    procedure
    begin
      Inc(FChanged);
    end);
end;

procedure TAtlasIssueTextStatesTests.TearDown;
begin
  FreeAndNil(FStates);
  FLookups := nil;
end;

class function TAtlasIssueTextStatesTests.Links(ACount: Integer; const AUrl: string): TArray<TAtlasIssueTextLink>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex].Key := '#' + IntToStr(mIndex + 1);
    Result[mIndex].Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, AUrl, 'firma/atlas', '');
  end;
end;

function TAtlasIssueTextStatesTests.Asked: string;
begin
  Result := string.Join(' ', (FLookups as TFakeLookups).Asked);
end;

procedure TAtlasIssueTextStatesTests.Answer(const AState: string; AError: TAtlasCiFetchError);
begin
  (FLookups as TFakeLookups).Answer(AState, AError);
end;

procedure TAtlasIssueTextStatesTests.AsksOneAfterAnother;
var
  mLinks: TArray<TAtlasIssueTextLink>;
begin
  mLinks := Links(2);
  FStates.Load(mLinks);
  Assert.AreEqual('#1', Asked);
  Assert.AreEqual('', FStates.StateOf(mLinks[0]));
  Answer('In Arbeit');
  Assert.AreEqual('#1 #2', Asked);
  Assert.AreEqual(0, FChanged, 'erst am Ende');
  Answer('Erledigt');
  Assert.AreEqual(1, FChanged);
  Assert.AreEqual('In Arbeit', FStates.StateOf(mLinks[0]));
  Assert.AreEqual('Erledigt', FStates.StateOf(mLinks[1]));
  mLinks := nil;
end;

procedure TAtlasIssueTextStatesTests.UsesCache;
var
  mLinks: TArray<TAtlasIssueTextLink>;
begin
  mLinks := Links(2);
  (FLookups as TFakeLookups).States.Add('#1', 'Neu');
  (FLookups as TFakeLookups).States.Add('#2', 'Alt');
  (FLookups as TFakeLookups).Stale := '#2';
  FStates.Load(mLinks);
  Assert.AreEqual('#2', Asked);
  Assert.AreEqual('Alt', FStates.StateOf(mLinks[1]));
  (FLookups as TFakeLookups).Stale := '';
  Answer('Neuer');
  Assert.AreEqual('Neuer', FStates.StateOf(mLinks[1]));
  FStates.Load(mLinks);
  Assert.AreEqual('#2', Asked, 'alles frisch');
  Assert.AreEqual(1, FChanged, 'ohne Neues keine Meldung');
  mLinks := nil;
end;

procedure TAtlasIssueTextStatesTests.StopsAtLimit;
var
  mIndex: Integer;
begin
  FStates.Load(Links(TAtlasIssueTextStates.cMaxLookups + 5));
  for mIndex := 1 to TAtlasIssueTextStates.cMaxLookups do
  begin
    Answer('Neu');
  end;
  Assert.AreEqual(TAtlasIssueTextStates.cMaxLookups, Integer(Length((FLookups as TFakeLookups).Asked)));
  Assert.AreEqual(1, FChanged);
end;

procedure TAtlasIssueTextStatesTests.ErrorsDropServer;
var
  mLinks: TArray<TAtlasIssueTextLink>;
begin
  mLinks := Links(3) + Links(1, 'https://git.firma.de');
  mLinks[3].Key := '#9';
  FStates.Load(mLinks);
  Answer('', TAtlasCiFetchError.NotFound);
  Assert.AreEqual('#1 #2', Asked, 'nicht gefunden: weiter');
  Answer('', TAtlasCiFetchError.Network);
  Assert.AreEqual('#1 #2 #9', Asked, 'nur noch der andere Server');
  Answer('', TAtlasCiFetchError.NotFound);
  Assert.AreEqual(0, FChanged, 'nichts Neues');
  mLinks := nil;
end;

procedure TAtlasIssueTextStatesTests.IgnoresOldAnswers;
begin
  FStates.Load(Links(2));
  FStates.Cancel;
  Answer('Neu');
  Assert.AreEqual('#1', Asked);
  Assert.AreEqual(0, FChanged);
end;

procedure TAtlasIssueTextStatesTests.CancelledLoadIsCaughtUp;
begin
  Assert.IsFalse(FStates.Missed);
  FStates.Load(Links(2));
  Answer('Neu');
  FStates.Cancel;
  FStates.Cancel;
  Assert.IsTrue(FStates.Missed);
  Answer('Alt');
  Assert.AreEqual(0, FChanged, 'nach dem Abbruch meldet sich nichts');
  FStates.CatchUp(Links(2));
  Assert.IsFalse(FStates.Missed);
  Assert.AreEqual('#1 #2', Asked, '#2 kam nach dem Abbruch noch im Zwischenspeicher an');
  Assert.AreEqual(1, FChanged, 'beide noch nicht gezeigt');
  FStates.Cancel;
  Assert.IsFalse(FStates.Missed, 'nichts lief mehr');
  FStates.CatchUp(Links(3));
  Assert.AreEqual('#1 #2', Asked, 'nichts nachzuholen');
end;

procedure TAtlasIssueTextStatesTests.NextLoadForgetsTheCancel;
begin
  FStates.Load(Links(1));
  FStates.Cancel;
  FStates.Load(Links(1));
  Answer('Alt');
  Answer('Neu');
  Assert.IsFalse(FStates.Missed);
  Assert.AreEqual(1, FChanged);
  FStates.Load(Links(2));
  FStates.Reset;
  Assert.IsFalse(FStates.Missed, 'anderes Issue');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTextStatesTests);

end.
