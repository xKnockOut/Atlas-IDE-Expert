unit Atlas.Plugin.Notifications.Entries.Tests;

// Einträge der Benachrichtigungszentrale (#601, #3743) ohne Zentrale: Aufnehmen, Zusammenfassen und Einsortieren,
// Auswahlen für Lesen und Entfernen und die geteilten Aktionen, die nie länger leben als ihr Eintrag in der Liste.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.Plugin.Notifications.Entries;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNotificationEntriesTests = class
  public
    /// <summary>Eingeschaltete Liste für zwei Sitzungseinträge mit Verlauf der Quelle issues.</summary>
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gleiche Quelle und gleicher Titel binnen 10 s: ein Eintrag mit Zähler und der höheren Schwere.
    /// </summary>
    [Test]
    procedure AddMergesWithinLimit;
    /// <summary>Bei gleicher Zeit entscheidet der Schlüssel: Die Reihenfolge hängt nicht vom Aufruf ab; Einträge der
    /// Sitzung stehen darüber.</summary>
    [Test]
    procedure EqualTimesSortByKey;
    /// <summary>Eine Meldung der Sitzung steht oben, auch wenn der Verlauf eine spätere Zeit trägt (Uhr des Servers).
    /// </summary>
    [Test]
    procedure SessionEntryGoesOnTop;
    /// <summary>MarkRead liefert nur, was vorher ungelesen war, und ändert keine schon herausgegebene Kopie.</summary>
    [Test]
    procedure MarkReadReturnsChangedOnly;
    /// <summary>Jede Auswahl trifft genau ihre Einträge; Schlüssel gelten nur im Verlauf der genannten Quelle.</summary>
    [Test]
    procedure MatchesSelectTheirEntries;
    /// <summary>Zusammenfassen und Entfernen erreichen auch Kopien: Sie zeigen die neuen bzw. keine Aktionen.</summary>
    [Test]
    procedure CopiesFollowTheirActions;
    /// <summary>DropOwned zählt und entfernt Aktionen über alle Einträge.</summary>
    [Test]
    procedure DropOwnedCountsActions;
    /// <summary>Was die Aktionen einfangen, wird nach der Sperre frei: beim Ersetzen, Kürzen, Entfernen, Abmelden des
    /// Verlaufs und Ausschalten.</summary>
    [Test]
    procedure ReleasedActionsAreFreedOutsideLock;
    /// <summary>Für das Bild gilt dasselbe: beim Ersetzen, Entfernen und Entladen.</summary>
    [Test]
    procedure ReleasedPictureIsFreedOutsideLock;
  private
    FEntries: TAtlasNotificationEntries;
    FNow: TDateTime;
    /// <summary>Hinweis der Sitzung um FNow plus ASeconds aufnehmen.</summary>
    procedure Add(const ASource, ATitle: string; ASeconds: Integer;
      const AActions: TArray<TAtlasNotificationAction> = nil);
    /// <summary>Eintrag AKey der Quelle ASource um FNow plus ASeconds aufnehmen; der Titel ist der Schlüssel.</summary>
    procedure Put(const ASource, AKey: string; ASeconds: Integer;
      const AActions: TArray<TAtlasNotificationAction> = nil);
    /// <summary>Hinweis ATitle der Quelle build mit einer Probe. Eigene Routine: Delphi hält Funktionsergebnisse bis zu
    /// ihrem Ende, die Probe lebte sonst so lange wie der Test.</summary>
    procedure AddProbe(const ATitle: string; ASeconds: Integer);
    /// <summary>Eintrag k der Quelle issues mit einer Probe; eigene Routine wie AddProbe.</summary>
    procedure PutProbe;
    /// <summary>Eintrag k der Quelle issues mit einem Bild, das eine Probe einfängt; eigene Routine wie AddProbe.
    /// </summary>
    procedure PutPictureProbe;
    /// <summary>Titel der Liste von oben nach unten, mit Komma getrennt.</summary>
    function Titles: string;
  end;

implementation

uses
  System.Classes,
  System.Types;

const
  cIssues = 'issues';
  cBuild = 'build';
  cInfo = TAtlasNotificationSeverity.Info;

type
  /// <summary>Liest beim Freigeben die Liste aus einem anderen Thread; kommt er nicht durch, war sie noch gesperrt.
  /// </summary>
  TLockProbe = class(TInterfacedObject)
  private
    FEntries: TAtlasNotificationEntries;
  public
    /// <summary>Freigegebene Proben und davon die, bei denen die Liste gesperrt war.</summary>
    class var Freed, Blocked: Integer;
    /// <summary>Probe für AEntries.</summary>
    constructor Create(AEntries: TAtlasNotificationEntries);
    destructor Destroy; override;
  end;

constructor TLockProbe.Create(AEntries: TAtlasNotificationEntries);
begin
  inherited Create;
  FEntries := AEntries;
end;

destructor TLockProbe.Destroy;
const
  /// <summary>So viele Millisekunden darf der andere Thread höchstens brauchen.</summary>
  cWaitMs = 2000;
var
  mEntries: TAtlasNotificationEntries;
  mReader: TThread;
  mDone: Boolean;
  mWaited: Integer;
begin
  mEntries := FEntries;
  mDone := False;
  mReader := TThread.CreateAnonymousThread(
    procedure
    begin
      mEntries.ToArray;
      mDone := True;
    end);
  mReader.FreeOnTerminate := False;
  mReader.Start;
  mWaited := 0;
  while not mDone and (mWaited < cWaitMs) do
  begin
    TThread.Sleep(1);
    Inc(mWaited);
  end;
  Inc(Freed);
  if mDone then
  begin
    mReader.WaitFor;
    mReader.Free;
  end
  else
  begin
    // Gesperrt: WaitFor hinge, bis dieser Aufruf zurückkehrt. Im Fehlerfall bleibt der Thread deshalb stehen.
    Inc(Blocked);
  end;
  inherited Destroy;
end;

/// <summary>Eine Aktion mit der Beschriftung ACaption und ohne Code.</summary>
function Actions(const ACaption: string): TArray<TAtlasNotificationAction>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Caption := ACaption;
end;

/// <summary>Eine Aktion, die eine Probe einfängt; mit der letzten Referenz auf die Aktion wird die Probe frei.
/// </summary>
function ProbeActions(AEntries: TAtlasNotificationEntries): TArray<TAtlasNotificationAction>;
var
  mProbe: IInterface;
begin
  mProbe := TLockProbe.Create(AEntries);
  Result := Actions('Probe');
  Result[0].Run :=
    procedure
    begin
      mProbe := nil;
    end;
end;

/// <summary>Bild, das eine Probe einfängt; wie ProbeActions.</summary>
function ProbePicture(AEntries: TAtlasNotificationEntries): TAtlasNotificationPicture;
var
  mProbe: IInterface;
begin
  mProbe := TLockProbe.Create(AEntries);
  Result :=
    procedure(ADC: THandle; const AArea: TRect)
    begin
      mProbe := nil;
    end;
end;

{ TAtlasNotificationEntriesTests }

procedure TAtlasNotificationEntriesTests.Setup;
begin
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(12, 0, 0, 0);
  FEntries := TAtlasNotificationEntries.Create(2);
  FEntries.OpenHistory(cIssues);
  TLockProbe.Freed := 0;
  TLockProbe.Blocked := 0;
end;

procedure TAtlasNotificationEntriesTests.TearDown;
begin
  FreeAndNil(FEntries);
end;

procedure TAtlasNotificationEntriesTests.Add(const ASource, ATitle: string; ASeconds: Integer;
  const AActions: TArray<TAtlasNotificationAction>);
var
  mMode: TAtlasNotificationMode;
begin
  FEntries.Add(TAtlasNotificationData.Notice(ASource, cInfo, ATitle, '', FNow + ASeconds / SecsPerDay), AActions, mMode);
end;

procedure TAtlasNotificationEntriesTests.Put(const ASource, AKey: string; ASeconds: Integer;
  const AActions: TArray<TAtlasNotificationAction>);
var
  mEntry: TAtlasKeptNotification;
  mMode: TAtlasNotificationMode;
begin
  mEntry := Default(TAtlasKeptNotification);
  mEntry.Key := AKey;
  mEntry.Title := AKey;
  mEntry.Time := FNow + ASeconds / SecsPerDay;
  mEntry.Actions := AActions;
  FEntries.Put(ASource, [mEntry], mMode);
end;

procedure TAtlasNotificationEntriesTests.AddProbe(const ATitle: string; ASeconds: Integer);
begin
  Add(cBuild, ATitle, ASeconds, ProbeActions(FEntries) + Actions('ohne Code'));
end;

procedure TAtlasNotificationEntriesTests.PutProbe;
begin
  Put(cIssues, 'k', 0, ProbeActions(FEntries));
end;

procedure TAtlasNotificationEntriesTests.PutPictureProbe;
var
  mEntry: TAtlasKeptNotification;
  mMode: TAtlasNotificationMode;
begin
  mEntry := Default(TAtlasKeptNotification);
  mEntry.Key := 'k';
  mEntry.Time := FNow;
  mEntry.Picture := ProbePicture(FEntries);
  FEntries.Put(cIssues, [mEntry], mMode);
end;

function TAtlasNotificationEntriesTests.Titles: string;
var
  mEntry: IAtlasNotification;
begin
  Result := '';
  for mEntry in FEntries.ToArray do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mEntry.Caption;
  end;
end;

procedure TAtlasNotificationEntriesTests.AddMergesWithinLimit;
var
  mMode: TAtlasNotificationMode;
begin
  Assert.IsTrue(FEntries.Add(TAtlasNotificationData.Notice(cBuild, TAtlasNotificationSeverity.Error, 'a', '1', FNow),
    nil, mMode));
  Assert.IsTrue(FEntries.Add(TAtlasNotificationData.Notice('BUILD', cInfo, 'a', '2', FNow + 9 / SecsPerDay), nil,
    mMode));
  Assert.AreEqual('2 × a', Titles);
  Assert.AreEqual('2', FEntries.ToArray[0].Text);
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Error), Ord(FEntries.ToArray[0].Severity));
  Add(cBuild, 'a', 20);
  Assert.AreEqual('a,2 × a', Titles);
  FEntries.SetMode(cBuild, TAtlasNotificationMode.Off);
  Assert.IsFalse(FEntries.Add(TAtlasNotificationData.Notice(cBuild, cInfo, 'b', '', FNow), nil, mMode));
  Assert.AreEqual(Ord(TAtlasNotificationMode.Off), Ord(mMode));
end;

procedure TAtlasNotificationEntriesTests.EqualTimesSortByKey;
begin
  Put(cIssues, 'b', 0);
  Put(cIssues, 'c', 0);
  Put(cIssues, 'a', 0);
  Add(cBuild, 'Sitzung', 0);
  Put(cIssues, 'd', 0);
  Assert.AreEqual('Sitzung,a,b,c,d', Titles);
  Put(cIssues, 'b', 0);
  Assert.AreEqual('Sitzung,a,b,c,d', Titles, 'ersetzt an seiner Stelle');
end;

procedure TAtlasNotificationEntriesTests.SessionEntryGoesOnTop;
begin
  Put(cIssues, 'a', 300);
  Add(cBuild, 'jetzt', 0);
  Assert.AreEqual('jetzt,a', Titles);
end;

procedure TAtlasNotificationEntriesTests.MarkReadReturnsChangedOnly;
var
  mBefore: TArray<IAtlasNotification>;
  mRead: TArray<TAtlasNotificationData>;
begin
  Add(cBuild, 'Sitzung', 0);
  Put(cIssues, 'a', -1);
  mBefore := FEntries.ToArray;
  mRead := FEntries.MarkRead(TAtlasNotificationMatches.ById(mBefore[1].Id));
  Assert.AreEqual(1, Integer(Length(mRead)));
  Assert.AreEqual('a', mRead[0].Key);
  Assert.IsTrue(mRead[0].Read);
  Assert.IsFalse(mBefore[1].Read, 'Kopie von vorher');
  Assert.IsTrue(FEntries.ToArray[1].Read);
  mRead := FEntries.MarkRead(TAtlasNotificationMatches.All());
  Assert.AreEqual(1, Integer(Length(mRead)));
  Assert.IsFalse(mRead[0].Kept);
  mBefore := nil;
  mRead := nil;
end;

procedure TAtlasNotificationEntriesTests.MatchesSelectTheirEntries;
var
  mKeys: TArray<string>;
begin
  FEntries.OpenHistory(cBuild);
  Add(cIssues, 'Sitzung', 0);
  Put(cIssues, 'a', -1);
  Put(cIssues, 'b', -2);
  Put(cBuild, 'a', -3);
  mKeys := TArray<string>.Create('a', 'B', '');
  Assert.AreEqual(0, Integer(Length(FEntries.Remove(TAtlasNotificationMatches.WithKeys('', mKeys)))), 'ohne Quelle');
  Assert.AreEqual(1, Integer(Length(FEntries.Remove(TAtlasNotificationMatches.WithKeys('ISSUES', mKeys)))));
  Assert.AreEqual('Sitzung,b,a', Titles, 'gleicher Schlüssel in der anderen Quelle bleibt');
  Assert.AreEqual(2, Integer(Length(FEntries.Remove(TAtlasNotificationMatches.OfSource(cIssues)))));
  Assert.AreEqual(1, Integer(Length(FEntries.Remove(TAtlasNotificationMatches.OfSource('')))), 'leer = alle');
  Assert.AreEqual('', Titles);
end;

procedure TAtlasNotificationEntriesTests.CopiesFollowTheirActions;
var
  mShown: TArray<IAtlasNotification>;
begin
  Add(cBuild, 'a', 0, Actions('alt'));
  mShown := FEntries.ToArray;
  Add(cBuild, 'a', 1, Actions('neu'));
  Assert.AreEqual(1, Integer(Length(mShown[0].Actions)));
  Assert.AreEqual('neu', mShown[0].Actions[0].Caption, 'zusammengefasst');
  Add(cBuild, 'b', 2);
  Add(cBuild, 'c', 3);
  Assert.AreEqual('c,b', Titles);
  Assert.AreEqual(0, Integer(Length(mShown[0].Actions)), 'gekürzt');
  Add(cBuild, 'c', 4, Actions('c'));
  mShown := FEntries.ToArray;
  FEntries.Remove(TAtlasNotificationMatches.All());
  Assert.AreEqual(0, Integer(Length(mShown[0].Actions)), 'entfernt');
  mShown := nil;
end;

procedure TAtlasNotificationEntriesTests.DropOwnedCountsActions;
begin
  AddProbe('a', 1);
  PutProbe;
  Assert.AreEqual(0, TLockProbe.Freed);
  Assert.AreEqual(2, FEntries.DropOwned(
    function(AReference: Pointer): Boolean
    begin
      Result := True;
    end));
  Assert.AreEqual(2, TLockProbe.Freed);
  Assert.AreEqual(0, Integer(Length(FEntries.ToArray[1].Actions)));
  Assert.AreEqual(1, Integer(Length(FEntries.ToArray[0].Actions)), 'ohne Code gehört sie niemandem');
  Assert.AreEqual('ohne Code', FEntries.ToArray[0].Actions[0].Caption);
end;

procedure TAtlasNotificationEntriesTests.ReleasedActionsAreFreedOutsideLock;
begin
  AddProbe('a', 0);
  Add(cBuild, 'a', 1);
  Assert.AreEqual(1, TLockProbe.Freed, 'zusammengefasst');
  PutProbe;
  PutProbe;
  Assert.AreEqual(2, TLockProbe.Freed, 'ersetzt');
  FEntries.Remove(TAtlasNotificationMatches.WithKeys(cIssues, TArray<string>.Create('k')));
  Assert.AreEqual(3, TLockProbe.Freed, 'entfernt');
  PutProbe;
  FEntries.CloseHistory(cIssues);
  Assert.AreEqual(4, TLockProbe.Freed, 'Verlauf abgemeldet');
  AddProbe('b', 2);
  AddProbe('c', 3);
  AddProbe('d', 4);
  Assert.AreEqual(5, TLockProbe.Freed, 'gekürzt');
  FEntries.SetMaxEntries(1);
  Assert.AreEqual(6, TLockProbe.Freed, 'kleinere Höchstzahl');
  FEntries.SetEnabled(False);
  Assert.AreEqual(7, TLockProbe.Freed, 'ausgeschaltet');
  Assert.AreEqual(0, TLockProbe.Blocked);
end;

procedure TAtlasNotificationEntriesTests.ReleasedPictureIsFreedOutsideLock;
begin
  PutPictureProbe;
  PutPictureProbe;
  Assert.AreEqual(1, TLockProbe.Freed, 'ersetzt');
  FEntries.Remove(TAtlasNotificationMatches.All());
  Assert.AreEqual(2, TLockProbe.Freed, 'entfernt');
  PutPictureProbe;
  Assert.AreEqual(1, FEntries.DropOwned(
    function(AReference: Pointer): Boolean
    begin
      Result := True;
    end));
  Assert.AreEqual(3, TLockProbe.Freed, 'entladen');
  Assert.AreEqual(0, TLockProbe.Blocked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotificationEntriesTests);

end.
