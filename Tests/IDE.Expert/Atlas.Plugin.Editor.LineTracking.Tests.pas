unit Atlas.Plugin.Editor.LineTracking.Tests;

// Tests der Zeilenverfolgung (#1818): Marken folgen eingefügten und gelöschten
// Zeilen sofort, gelöschte Zeilen tragen keine Marke mehr, Kennungen der IDE
// unterscheiden Atlas von Fremden, Reset beginnt neu; ein Stand ohne
// Verfolgung bleibt bis zum nächsten; Anmeldungen gehören zum Tracker und
// überstehen das Umbenennen (#4379); beim Zeichnen meldet niemand an (#4380);
// Zeitmessung für viele Befunde.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasLineTrackingTests = class
  public
    [Test]
    procedure WithoutMovesEveryLineIsItself;
    /// <summary>Akzeptanz: drei Zeilen über einem Befund eingefügt, die Marke steht drei Zeilen tiefer.</summary>
    [Test]
    procedure FollowsInsertedLines;
    /// <summary>Rückgängig: die Marke kehrt zurück.</summary>
    [Test]
    procedure UndoBringsMarkBack;
    /// <summary>Akzeptanz: Zeile gelöscht, keine Marke, auch nicht auf der Folgezeile.</summary>
    [Test]
    procedure DeletedLineHasNoMark;
    [Test]
    procedure MergedLinesPreferSmallerSource;
    [Test]
    procedure UnknownSourceIsIgnored;
    /// <summary>Korrektur eines Befunds nach eingefügten Zeilen: der Bereich folgt der Marke.</summary>
    [Test]
    procedure RemapFollowsInsertedLines;
    [Test]
    procedure RemapWithoutTrackingKeepsRange;
    [Test]
    procedure RemapDeletedStartFails;
    [Test]
    procedure RemapDeletedEndEndsInStart;
    [Test]
    procedure ResetStartsOver;
    [Test]
    procedure EncodeDecodeRoundTrip;
    [Test]
    procedure ForeignDataIsIgnored;
    /// <summary>Der IDE nur Zeilen geben, die der Puffer hat, jede einmal: Ein Befund bis zum Dateiende endet eine
    /// Zeile dahinter, und die gibt es im Editor nicht.</summary>
    [Test]
    procedure TrackableOnlyLinesOfTheBuffer;
    [Test]
    procedure ChangedReachesFileAndChannel;
    [Test]
    procedure RemoveForgetsAllChannels;
    /// <summary>Current nur zum eigenen Stand: Ein neuer Stand verlangt neues Anmelden.</summary>
    [Test]
    procedure CurrentOnlyForItsStamp;
    /// <summary>Nach einem Fehler beim Anmelden: Der Stand gilt ohne Verfolgung, jede Zeile ist sie selbst, und
    /// Current liefert ihn, damit der Zeichner nicht bei jedem Zeichnen neu anmeldet.</summary>
    [Test]
    procedure UntrackedKeepsEveryLineUntilNextStamp;
    /// <summary>Zwei Beobachter für denselben Dateinamen: Das Ende des alten löscht die Anmeldung des neuen nicht.
    /// </summary>
    [Test]
    procedure ForgetOnlyOwnRegistration;
    /// <summary>„Speichern unter“, dann die ursprüngliche Datei wieder geöffnet: Beide Beobachter bleiben bekannt,
    /// der Name gehört der neuen Anmeldung.</summary>
    [Test]
    procedure SameNameKeepsEarlierRegistrationWithoutName;
    /// <summary>Umbenannt: Der Tracker findet seine Anmeldung, sie zieht auf den neuen Namen um.</summary>
    [Test]
    procedure RenamedBufferKeepsItsRegistration;
    /// <summary>Umbenannt auf den Namen einer anderen Anmeldung: Diese verliert ihn.</summary>
    [Test]
    procedure RenameTakesNameFromOtherRegistration;
    /// <summary>Die Anmeldungen lassen ihre Tracker mit der Buchführung los.</summary>
    [Test]
    procedure FreeReleasesTrackers;
    /// <summary>Abmelden: erreichbar ist, wessen Tracker ein offener Puffer liefert, gleich unter welchem Namen.
    /// </summary>
    [Test]
    procedure SplitFindsRegistrationsOfOpenTrackers;
    /// <summary>Verschachteltes Zeichnen endet erst mit dem äußersten Aufruf.</summary>
    [Test]
    procedure PaintingEndsWithOutermostCall;
    /// <summary>Ein überzähliges Ende verdeckt das nächste Zeichnen nicht.</summary>
    [Test]
    procedure PaintingIgnoresExtraEnd;
    /// <summary>Zehntausend Befunde, Zeile ganz oben eingefügt: jede Meldung und das Zeichnen bleiben schnell.
    /// </summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyLinesStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Plugin.Editor.LineTracking;

type
  /// <summary>Platzhalter für den Tracker der IDE; zählt, wie viele noch leben.</summary>
  TFakeTracker = class(TInterfacedObject)
  public
    class var Alive: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

  TFakeBuffers = TAtlasLineBuffers<IInterface>;
  TFakeEntry = TAtlasLineBuffer<IInterface>;

constructor TFakeTracker.Create;
begin
  inherited Create;
  Inc(Alive);
end;

destructor TFakeTracker.Destroy;
begin
  Dec(Alive);
  inherited Destroy;
end;

/// <summary>Anmeldung für AFileName mit eigenem Tracker und neuer Seriennummer.</summary>
function Registration(ABuffers: TFakeBuffers; const AFileName: string): TFakeEntry;
begin
  Result := Default(TFakeEntry);
  Result.FileName := AFileName;
  Result.Tracker := TFakeTracker.Create;
  Result.Serial := ABuffers.NextSerial;
end;

{ TAtlasLineTrackingTests }

procedure TAtlasLineTrackingTests.WithoutMovesEveryLineIsItself;
var
  mLines: TAtlasTrackedLines;
  mSource: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [4, 9]);
    Assert.IsTrue(mLines.SourceAt(4, mSource));
    Assert.AreEqual(4, mSource);
    Assert.IsTrue(mLines.SourceAt(7, mSource), 'ohne Verschiebung gilt jede Zeile');
    Assert.AreEqual(7, mSource);
    Assert.IsFalse(mLines.HasMoved);
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.FollowsInsertedLines;
var
  mLines: TAtlasTrackedLines;
  mSource, mCurrent: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [2, 5]);
    // Drei Zeilen über Zeile 2 eingefügt: Die IDE meldet beide Marken.
    mLines.Moved(2, 5);
    mLines.Moved(5, 8);
    Assert.IsTrue(mLines.HasMoved);
    Assert.IsTrue(mLines.SourceAt(5, mSource));
    Assert.AreEqual(2, mSource, 'Zeile 5 zeigt jetzt die Marke von Zeile 2');
    Assert.IsTrue(mLines.SourceAt(8, mSource));
    Assert.AreEqual(5, mSource);
    Assert.IsFalse(mLines.SourceAt(2, mSource), 'an der alten Stelle steht keine Marke mehr');
    Assert.IsTrue(mLines.CurrentOf(5, mCurrent));
    Assert.AreEqual(8, mCurrent);
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.UndoBringsMarkBack;
var
  mLines: TAtlasTrackedLines;
  mSource: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [2]);
    mLines.Moved(2, 5);
    mLines.Moved(2, 2);
    Assert.IsTrue(mLines.SourceAt(2, mSource));
    Assert.AreEqual(2, mSource);
    Assert.IsFalse(mLines.SourceAt(5, mSource));
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.DeletedLineHasNoMark;
var
  mLines: TAtlasTrackedLines;
  mSource, mCurrent: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [3, 6]);
    mLines.Moved(3, -1);
    mLines.Moved(6, 5);
    Assert.IsFalse(mLines.SourceAt(3, mSource), 'Folgezeile ohne Marke');
    Assert.IsTrue(mLines.SourceAt(5, mSource));
    Assert.AreEqual(6, mSource);
    Assert.IsFalse(mLines.CurrentOf(3, mCurrent));
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.MergedLinesPreferSmallerSource;
var
  mLines: TAtlasTrackedLines;
  mSource: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [7, 4]);
    mLines.Moved(7, 4);
    Assert.IsTrue(mLines.SourceAt(4, mSource));
    Assert.AreEqual(4, mSource);
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.RemapFollowsInsertedLines;
var
  mLines: TAtlasTrackedLines;
  mStart, mEnd: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [2, 3]);
    mLines.Moved(2, 5);
    mLines.Moved(3, 6);
    Assert.IsTrue(TAtlasTrackedLines.Remap(mLines, 2, 3, mStart, mEnd));
    Assert.AreEqual(5, mStart);
    Assert.AreEqual(6, mEnd);
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.RemapWithoutTrackingKeepsRange;
var
  mStart, mEnd: Integer;
begin
  Assert.IsTrue(TAtlasTrackedLines.Remap(nil, 4, 6, mStart, mEnd));
  Assert.AreEqual(4, mStart);
  Assert.AreEqual(6, mEnd);
end;

procedure TAtlasLineTrackingTests.RemapDeletedStartFails;
var
  mLines: TAtlasTrackedLines;
  mStart, mEnd: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [2]);
    mLines.Moved(2, -1);
    Assert.IsFalse(TAtlasTrackedLines.Remap(mLines, 2, 2, mStart, mEnd));
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.RemapDeletedEndEndsInStart;
var
  mLines: TAtlasTrackedLines;
  mStart, mEnd: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [2, 3]);
    mLines.Moved(2, 4);
    mLines.Moved(3, -1);
    Assert.IsTrue(TAtlasTrackedLines.Remap(mLines, 2, 3, mStart, mEnd));
    Assert.AreEqual(4, mStart);
    Assert.AreEqual(4, mEnd);
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.UnknownSourceIsIgnored;
var
  mLines: TAtlasTrackedLines;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [1]);
    mLines.Moved(9, 12);
    Assert.IsFalse(mLines.HasMoved);
    Assert.AreEqual(1, Integer(Length(mLines.Lines)));
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.ResetStartsOver;
var
  mLines: TAtlasTrackedLines;
  mSource: Integer;
begin
  mLines := TAtlasTrackedLines.Create;
  try
    mLines.Reset(1, [1]);
    mLines.Moved(1, 3);
    mLines.Reset(2, [3]);
    Assert.AreEqual(2, mLines.Stamp);
    Assert.IsFalse(mLines.HasMoved);
    Assert.IsTrue(mLines.SourceAt(3, mSource));
    Assert.AreEqual(3, mSource);
  finally
    mLines.Free;
  end;
end;

procedure TAtlasLineTrackingTests.EncodeDecodeRoundTrip;
var
  mChannel, mLine: Integer;
  mData: NativeInt;
begin
  mData := TAtlasLineTracking.Encode(TAtlasLineTracking.cProblems, 12345);
  Assert.IsTrue(mData > 0, 'auch unter Win32 positiv');
  Assert.IsTrue(TAtlasLineTracking.Decode(mData, mChannel, mLine));
  Assert.AreEqual(TAtlasLineTracking.cProblems, mChannel);
  Assert.AreEqual(12345, mLine);
  mData := TAtlasLineTracking.Encode(TAtlasLineTracking.cMaxChannel, TAtlasLineTracking.cMaxLine);
  Assert.IsTrue(TAtlasLineTracking.Decode(mData, mChannel, mLine));
  Assert.AreEqual(TAtlasLineTracking.cMaxChannel, mChannel);
  Assert.AreEqual(TAtlasLineTracking.cMaxLine, mLine);
  Assert.AreEqual(NativeInt(0), TAtlasLineTracking.Encode(0, 1), 'Kanal 0 gibt es nicht');
  Assert.AreEqual(NativeInt(0), TAtlasLineTracking.Encode(1, TAtlasLineTracking.cMaxLine + 1));
end;

procedure TAtlasLineTrackingTests.ForeignDataIsIgnored;
var
  mChannel, mLine: Integer;
begin
  Assert.IsFalse(TAtlasLineTracking.Decode(0, mChannel, mLine));
  Assert.IsFalse(TAtlasLineTracking.Decode(42, mChannel, mLine), 'Kennung eines anderen Experten');
  Assert.IsFalse(TAtlasLineTracking.Decode(-1, mChannel, mLine));
  Assert.IsFalse(TAtlasLineTracking.Decode(NativeInt($50000000), mChannel, mLine), 'ohne Kanal');
end;

procedure TAtlasLineTrackingTests.TrackableOnlyLinesOfTheBuffer;
var
  mLines: TArray<Integer>;
begin
  // Befund bis zum Dateiende: endet in Zeile 10 eines Puffers mit 10 Zeilen (0..9).
  mLines := TAtlasLineTracking.Trackable(TArray<Integer>.Create(8, 9, 10, 3, 3, -1, 9), 10);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual(3, mLines[0]);
  Assert.AreEqual(8, mLines[1]);
  Assert.AreEqual(9, mLines[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasLineTracking.Trackable(TArray<Integer>.Create(0, 1), 0))));
  Assert.AreEqual(0, Integer(Length(TAtlasLineTracking.Trackable(nil, 5))));
  mLines := nil;
end;

procedure TAtlasLineTrackingTests.ChangedReachesFileAndChannel;
var
  mTracking: TAtlasLineTracking;
  mSource: Integer;
begin
  mTracking := TAtlasLineTracking.Create;
  try
    mTracking.Ensure('C:\P\A.pas', TAtlasLineTracking.cProblems).Reset(1, [2]);
    mTracking.Ensure('C:\P\B.pas', TAtlasLineTracking.cProblems).Reset(1, [2]);
    mTracking.Changed('c:\p\a.pas', TAtlasLineTracking.Encode(TAtlasLineTracking.cProblems, 2), 4);
    mTracking.Changed('c:\p\a.pas', 42, 9);
    Assert.IsTrue(mTracking.Find('C:\P\A.pas', TAtlasLineTracking.cProblems).SourceAt(4, mSource));
    Assert.AreEqual(2, mSource);
    Assert.IsFalse(mTracking.Find('C:\P\B.pas', TAtlasLineTracking.cProblems).HasMoved, 'andere Datei unberührt');
    Assert.IsNull(mTracking.Find('C:\P\A.pas', 2), 'anderer Kanal nicht angelegt');
  finally
    mTracking.Free;
  end;
end;

procedure TAtlasLineTrackingTests.RemoveForgetsAllChannels;
var
  mTracking: TAtlasLineTracking;
begin
  mTracking := TAtlasLineTracking.Create;
  try
    mTracking.Ensure('C:\P\A.pas', 1);
    mTracking.Ensure('C:\P\A.pas', 3);
    mTracking.Remove('C:\P\A.PAS');
    Assert.IsNull(mTracking.Find('C:\P\A.pas', 1));
    Assert.IsNull(mTracking.Find('C:\P\A.pas', 3));
  finally
    mTracking.Free;
  end;
end;

procedure TAtlasLineTrackingTests.CurrentOnlyForItsStamp;
var
  mTracking: TAtlasLineTracking;
begin
  mTracking := TAtlasLineTracking.Create;
  try
    Assert.IsNull(mTracking.Current('C:\P\A.pas', 1, 5), 'nichts angemeldet');
    mTracking.Ensure('C:\P\A.pas', 1).Reset(5, [2]);
    Assert.IsNotNull(mTracking.Current('C:\P\A.PAS', 1, 5));
    Assert.IsNull(mTracking.Current('C:\P\A.pas', 1, 6), 'neuer Stand');
    Assert.IsNull(mTracking.Current('C:\P\A.pas', 2, 5), 'anderer Kanal');
  finally
    mTracking.Free;
  end;
end;

procedure TAtlasLineTrackingTests.UntrackedKeepsEveryLineUntilNextStamp;
var
  mTracking: TAtlasLineTracking;
  mLines: TAtlasTrackedLines;
  mLine, mSource: Integer;
begin
  mTracking := TAtlasLineTracking.Create;
  try
    mTracking.Ensure('C:\P\A.pas', 1).Reset(4, [3, 8]);
    mTracking.Changed('C:\P\A.pas', TAtlasLineTracking.Encode(1, 3), 5);
    mTracking.Untracked('C:\P\A.pas', 1, 5);
    mLines := mTracking.Current('C:\P\A.pas', 1, 5);
    Assert.IsNotNull(mLines, 'derselbe Stand gilt als angemeldet: kein neuer Versuch beim Zeichnen');
    Assert.AreEqual(0, Integer(Length(mLines.Lines)), 'nichts verfolgt');
    for mLine in TArray<Integer>.Create(0, 3, 5, 8, 100) do
    begin
      Assert.IsTrue(mLines.SourceAt(mLine, mSource));
      Assert.AreEqual(mLine, mSource, 'jede Zeile ist sie selbst');
    end;
    // Eine späte Meldung der IDE zu einer früher angemeldeten Zeile verschiebt nichts.
    mTracking.Changed('C:\P\A.pas', TAtlasLineTracking.Encode(1, 8), 2);
    Assert.IsFalse(mLines.HasMoved);
    Assert.IsNull(mTracking.Current('C:\P\A.pas', 1, 6), 'der nächste Stand meldet wieder an');
  finally
    mTracking.Free;
  end;
end;

procedure TAtlasLineTrackingTests.ForgetOnlyOwnRegistration;
var
  mBuffers: TFakeBuffers;
  mOld, mNew, mFound: TFakeEntry;
  mName: string;
begin
  mBuffers := TFakeBuffers.Create;
  try
    mOld := Registration(mBuffers, 'C:\P\A.pas');
    mBuffers.Put(mOld);
    mNew := Registration(mBuffers, 'C:\P\a.PAS');
    mBuffers.Put(mNew);
    Assert.AreNotEqual(mOld.Serial, mNew.Serial);
    // Der alte Beobachter meldet sein Ende erst, als der neue Puffer schon angemeldet ist.
    Assert.IsTrue(mBuffers.Forget(mOld.Serial, mName));
    Assert.AreEqual('', mName, 'die Zuordnung der Datei gehört der neuen Anmeldung');
    Assert.IsTrue(mBuffers.TryFind(mNew.Tracker, mFound), 'fremde Anmeldung bleibt');
    Assert.AreEqual(mNew.Serial, mFound.Serial);
    Assert.IsTrue(mBuffers.Forget(mNew.Serial, mName), 'eigene Anmeldung');
    Assert.AreEqual('C:\P\a.PAS', mName, False);
    Assert.IsFalse(mBuffers.Forget(mNew.Serial, mName), 'nur einmal');
    Assert.AreEqual(0, Integer(mBuffers.Count));
  finally
    mBuffers.Free;
  end;
end;

procedure TAtlasLineTrackingTests.SameNameKeepsEarlierRegistrationWithoutName;
var
  mBuffers: TFakeBuffers;
  mCopy, mOriginal, mFound: TFakeEntry;
begin
  mBuffers := TFakeBuffers.Create;
  try
    mCopy := Registration(mBuffers, 'C:\P\A.pas');
    mBuffers.Put(mCopy);
    mOriginal := Registration(mBuffers, 'c:\p\a.pas');
    mBuffers.Put(mOriginal);
    Assert.AreEqual(2, Integer(mBuffers.Count), 'beide Beobachter sind noch an der IDE angemeldet');
    Assert.AreEqual('', mBuffers.FileOf(mCopy.Serial), 'Meldungen aus der Kopie verschieben hier nichts mehr');
    Assert.AreEqual('c:\p\a.pas', mBuffers.FileOf(mOriginal.Serial), False);
    Assert.IsTrue(mBuffers.TryFind(mCopy.Tracker, mFound));
    Assert.AreEqual(mCopy.Serial, mFound.Serial);
  finally
    mBuffers.Free;
  end;
end;

procedure TAtlasLineTrackingTests.RenamedBufferKeepsItsRegistration;
var
  mBuffers: TFakeBuffers;
  mEntry, mFound: TFakeEntry;
begin
  mBuffers := TFakeBuffers.Create;
  try
    mEntry := Registration(mBuffers, 'C:\P\A.pas');
    mBuffers.Put(mEntry);
    Assert.AreEqual('C:\P\A.pas', mBuffers.Rename(mEntry.Serial, 'C:\P\B.pas'), False, 'bisheriger Name');
    Assert.IsTrue(mBuffers.TryFind(mEntry.Tracker, mFound));
    Assert.AreEqual(mEntry.Serial, mFound.Serial, 'kein zweiter Beobachter');
    Assert.AreEqual('C:\P\B.pas', mFound.FileName, False);
    Assert.AreEqual(1, Integer(mBuffers.Count));
    Assert.AreEqual('', mBuffers.Rename(99, 'C:\P\C.pas'), 'unbekannte Seriennummer');
    Assert.AreEqual(1, Integer(mBuffers.Count));
  finally
    mBuffers.Free;
  end;
end;

procedure TAtlasLineTrackingTests.RenameTakesNameFromOtherRegistration;
var
  mBuffers: TFakeBuffers;
  mFirst, mSecond: TFakeEntry;
begin
  mBuffers := TFakeBuffers.Create;
  try
    mFirst := Registration(mBuffers, 'C:\P\A.pas');
    mBuffers.Put(mFirst);
    mSecond := Registration(mBuffers, 'C:\P\B.pas');
    mBuffers.Put(mSecond);
    mBuffers.Rename(mFirst.Serial, 'C:\P\b.pas');
    Assert.AreEqual('C:\P\b.pas', mBuffers.FileOf(mFirst.Serial), False);
    Assert.AreEqual('', mBuffers.FileOf(mSecond.Serial));
  finally
    mBuffers.Free;
  end;
end;

procedure TAtlasLineTrackingTests.FreeReleasesTrackers;
var
  mBuffers: TFakeBuffers;
  mEntry: TFakeEntry;
begin
  mBuffers := TFakeBuffers.Create;
  try
    // Über die Variable: Delphi hält ein Funktionsergebnis mit Interface als versteckte Temporäre bis zum
    // Ende der Routine.
    mEntry := Registration(mBuffers, 'C:\P\A.pas');
    mBuffers.Put(mEntry);
    mEntry := Default(TFakeEntry);
    Assert.AreEqual(1, TFakeTracker.Alive);
  finally
    mBuffers.Free;
  end;
  Assert.AreEqual(0, TFakeTracker.Alive);
end;

procedure TAtlasLineTrackingTests.SplitFindsRegistrationsOfOpenTrackers;
var
  mBuffers: TFakeBuffers;
  mRenamed, mClosed: TFakeEntry;
  mUnknown: IInterface;
  mOpen: TArray<IInterface>;
  mReachable, mLost: TArray<TFakeEntry>;
begin
  mBuffers := TFakeBuffers.Create;
  try
    mRenamed := Registration(mBuffers, 'C:\P\A.pas');
    mBuffers.Put(mRenamed);
    mClosed := Registration(mBuffers, 'C:\P\C.pas');
    mBuffers.Put(mClosed);
    // Offen sind ein Puffer ohne Anmeldung und der umbenannte.
    mUnknown := TFakeTracker.Create;
    mOpen := TArray<IInterface>.Create(mUnknown, mRenamed.Tracker);
    mBuffers.Split(mOpen, mReachable, mLost);
    Assert.AreEqual(1, Integer(Length(mReachable)));
    Assert.AreEqual(mRenamed.Serial, mReachable[0].Serial);
    Assert.AreEqual(1, Integer(Length(mLost)));
    Assert.AreEqual(mClosed.Serial, mLost[0].Serial);
    mBuffers.Split(nil, mReachable, mLost);
    Assert.AreEqual(0, Integer(Length(mReachable)));
    Assert.AreEqual(2, Integer(Length(mLost)));
  finally
    mBuffers.Free;
  end;
  mOpen := nil;
  mReachable := nil;
  mLost := nil;
end;

procedure TAtlasLineTrackingTests.PaintingEndsWithOutermostCall;
begin
  Assert.IsFalse(TAtlasLinePainting.Active);
  TAtlasLinePainting.Started;
  TAtlasLinePainting.Started;
  Assert.IsTrue(TAtlasLinePainting.Active);
  TAtlasLinePainting.Finished;
  Assert.IsTrue(TAtlasLinePainting.Active, 'das äußere Zeichnen läuft noch');
  TAtlasLinePainting.Finished;
  Assert.IsFalse(TAtlasLinePainting.Active);
end;

procedure TAtlasLineTrackingTests.PaintingIgnoresExtraEnd;
begin
  TAtlasLinePainting.Finished;
  TAtlasLinePainting.Started;
  Assert.IsTrue(TAtlasLinePainting.Active);
  TAtlasLinePainting.Finished;
  Assert.IsFalse(TAtlasLinePainting.Active);
end;

procedure TAtlasLineTrackingTests.ManyLinesStayFast;
const
  cCount = 10000;
var
  mLines: TAtlasTrackedLines;
  mAll: TArray<Integer>;
  mIndex, mSource: Integer;
  mWatch: TStopwatch;
begin
  SetLength(mAll, cCount);
  for mIndex := 0 to cCount - 1 do
  begin
    mAll[mIndex] := mIndex * 3;
  end;
  mLines := TAtlasTrackedLines.Create;
  try
    mWatch := TStopwatch.StartNew;
    mLines.Reset(1, mAll);
    // Eine Zeile ganz oben: Die IDE meldet jede Marke einzeln, danach zeichnet der Editor 60 Zeilen.
    for mIndex := 0 to cCount - 1 do
    begin
      mLines.Moved(mIndex * 3, mIndex * 3 + 1);
    end;
    for mIndex := 0 to 59 do
    begin
      mLines.SourceAt(mIndex, mSource);
    end;
    mWatch.Stop;
    Assert.IsTrue(mLines.SourceAt(1, mSource));
    Assert.AreEqual(0, mSource);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 200, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mLines.Free;
  end;
end;

end.
