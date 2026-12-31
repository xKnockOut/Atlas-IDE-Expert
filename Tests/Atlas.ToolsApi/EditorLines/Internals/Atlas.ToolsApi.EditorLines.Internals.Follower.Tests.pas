unit Atlas.ToolsApi.EditorLines.Internals.Follower.Tests;

// Anmeldungen bei der Zeilenverfolgung der IDE an einem nachgestellten Editor:
// Eine Anmeldung gehört zum Tracker und übersteht das Umbenennen (#4379),
// Meldungen einer Kopie verschieben nichts in der ursprünglichen Datei, das
// Ende lässt keinen Beobachter zurück oder nennt ihn (dann bleibt das Package
// im Speicher), und beim Zeichnen meldet niemand an (#4380).

interface

uses
  DUnitX.TestFramework,
  Atlas.ToolsApi.EditorLines.Internals.Follower;

type
  [TestFixture]
  TAtlasLineFollowerTests = class
  private
    FFollower: TAtlasLineFollower;
    FLeft: Integer;
    /// <summary>Quellzeile 5 von AFileName zum Stand AStamp verfolgen; AMatches: Der Text passt zum Puffer.</summary>
    procedure Follow(const ATracker: IAtlasLineTable; const AFileName: string; AStamp: Integer;
      AMatches: Boolean = True);
    /// <summary>Steht für AFileName zum Stand AStamp die Quellzeile 5 in Zeile AExpected?</summary>
    procedure CheckLine(const AFileName: string; AStamp, AExpected: Integer);
    /// <summary>Verfolgung beenden, während AOpen geöffnet sind; FLeft zählt die übrigen Beobachter.</summary>
    procedure Stop(const AOpen: TArray<IAtlasLineTable>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Angemeldet werden nur Zeilen, die der Puffer hat, mit der Zählung der IDE ab 1.</summary>
    [Test]
    procedure RegistersOnlyLinesOfTheBuffer;
    /// <summary>Ein neuer Stand ersetzt die Zeilen des Kanals und lässt fremde stehen.</summary>
    [Test]
    procedure NextStampReplacesOwnLines;
    /// <summary>Passt der Text nicht zum Puffer, bleibt die IDE unberührt, und der Stand gilt ohne Verfolgung.
    /// </summary>
    [Test]
    procedure OtherTextIsNotRegistered;
    /// <summary>Ohne Tracker der IDE gilt der Stand ohne Verfolgung.</summary>
    [Test]
    procedure WithoutTrackerIsUntracked;
    /// <summary>Beim Zeichnen bleibt die Zeilentabelle unverändert; danach geht das Anmelden.</summary>
    [Test]
    procedure RefusesWhilePainting;
    /// <summary>Umbenannt: ein Beobachter, die Marken folgen unter dem neuen Namen.</summary>
    [Test]
    procedure RenamedBufferKeepsOneObserver;
    /// <summary>Umbenannt, Text passt noch nicht: Die Zuordnung des alten Namens entfällt trotzdem.</summary>
    [Test]
    procedure RenamedBufferWithOtherTextDropsOldName;
    /// <summary>Bearbeitet, bevor der Zeichner den neuen Namen kennt: Die Meldung gilt nicht mehr dem alten.
    /// </summary>
    [Test]
    procedure EditBeforeNextFollowNoticesNewName;
    /// <summary>Ursprüngliche Datei wieder geöffnet und zuerst angemeldet: Die Kopie verschiebt dort nichts.
    /// </summary>
    [Test]
    procedure CopyNeverMovesReopenedOriginal;
    /// <summary>Zwei Tracker mit demselben Namen: Der ältere nimmt ihn dem jüngeren nicht wieder weg.</summary>
    [Test]
    procedure OlderTrackerOfSameNameIsIgnored;
    /// <summary>Das Ende eines früheren Puffers lässt die Zuordnung des jüngeren gleichen Namens stehen.</summary>
    [Test]
    procedure EndOfOlderTrackerKeepsYoungerMapping;
    /// <summary>Puffer geschlossen: Zuordnung und Anmeldung entfallen, kein Beobachter bleibt.</summary>
    [Test]
    procedure ClosedBufferIsForgotten;
    /// <summary>Ende nach dem Umbenennen, ohne neues Anmelden: kein Beobachter, keine Zeile bleibt.</summary>
    [Test]
    procedure StopAfterRenameLeavesNothing;
    /// <summary>Hält nur noch Atlas den Tracker, meldet er sein Ende beim Loslassen.</summary>
    [Test]
    procedure StopReleasesTrackerHeldOnlyByAtlas;
    /// <summary>Lebt ein Tracker weiter, ohne dass ein offener Puffer ihn liefert, bleibt ein Beobachter.</summary>
    [Test]
    procedure StopCountsTrackerLivingElsewhere;
    /// <summary>Lässt sich ein Beobachter nicht abmelden, zählt er als übrig.</summary>
    [Test]
    procedure StopCountsObserverThatStays;
    /// <summary>Scheitert das Loslassen eines Trackers, meldet Stop die übrigen trotzdem ab und zählt ihn mit.
    /// </summary>
    [Test]
    procedure StopSurvivesFailingRelease;
    /// <summary>Umbenannt auf den Namen einer noch lebenden Anmeldung: Deren Marken verschiebt niemand mit
    /// Quellzeilen der umbenannten Datei.</summary>
    [Test]
    procedure RenameOntoLiveNameDropsItsMapping;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineTracking;

type
  /// <summary>Puffer und Tracker der IDE im Speicher. Beobachter sind Seriennummern; mit dem
  /// Freigeben meldet der Tracker sein Ende, wie die IDE.</summary>
  TFakeTracker = class(TInterfacedObject, IAtlasLineTable)
  private
    FFollower: TAtlasLineFollower;
    FFileName: string;
    FObservers: TArray<Integer>;
    FLines: TArray<Integer>;
    FData: TArray<NativeInt>;
    FKeepsObservers: Boolean;
  public
    constructor Create(AFollower: TAtlasLineFollower; const AFileName: string);
    destructor Destroy; override;
    function Key: Pointer;
    function FileName: string;
    procedure AddObserver(ASerial: Integer);
    procedure RemoveObserver;
    procedure AddLine(ALine: Integer; AData: NativeInt);
    procedure DeleteLine(AIndex: Integer);
    function Count: Integer;
    function Data(AIndex: Integer): NativeInt;
    /// <summary>Angemeldete Beobachter.</summary>
    function Observers: Integer;
    /// <summary>Wie die IDE nach einer Bearbeitung: Quellzeile 5 steht jetzt in Zeile ANewLine.</summary>
    procedure Edit(ANewLine: Integer);
    /// <summary>Der Puffer wird geschlossen: Jeder Beobachter erfährt sein Ende.</summary>
    procedure Close;
    /// <summary>„Speichern unter“.</summary>
    property Name: string read FFileName write FFileName;
    /// <summary>Abmelden scheitert mit einer Ausnahme.</summary>
    property KeepsObservers: Boolean read FKeepsObservers write FKeepsObservers;
    /// <summary>Zeilen der Tabelle (ab 1).</summary>
    property Lines: TArray<Integer> read FLines;
  end;

  /// <summary>Tracker, den die IDE trotz Referenz schon abgebaut hat: kein Ende gemeldet, das letzte Loslassen
  /// scheitert.</summary>
  TBrokenTracker = class(TFakeTracker, IInterface, IAtlasLineTable)
  public
    destructor Destroy; override;
    /// <summary>Wie geerbt, die letzte Freigabe endet mit einer Ausnahme.</summary>
    function _Release: Integer; {$IFDEF MSWINDOWS}stdcall{$ELSE}cdecl{$ENDIF};
  end;

const
  cChannel = TAtlasLineTracking.cProblems;
  cSource = 5;
  cLineCount = 20;
  cA = 'C:\P\A.pas';
  cB = 'C:\P\B.pas';

{ TFakeTracker }

constructor TFakeTracker.Create(AFollower: TAtlasLineFollower; const AFileName: string);
begin
  inherited Create;
  FFollower := AFollower;
  FFileName := AFileName;
end;

destructor TFakeTracker.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TFakeTracker.Key: Pointer;
begin
  Result := Self;
end;

function TFakeTracker.FileName: string;
begin
  Result := FFileName;
end;

procedure TFakeTracker.AddObserver(ASerial: Integer);
begin
  FObservers := FObservers + [ASerial];
end;

procedure TFakeTracker.RemoveObserver;
begin
  if FKeepsObservers then
  begin
    raise EInvalidOpException.Create('RemoveNotifier');
  end;
  FObservers := nil;
end;

procedure TFakeTracker.AddLine(ALine: Integer; AData: NativeInt);
begin
  FLines := FLines + [ALine];
  FData := FData + [AData];
end;

procedure TFakeTracker.DeleteLine(AIndex: Integer);
begin
  Delete(FLines, AIndex, 1);
  Delete(FData, AIndex, 1);
end;

function TFakeTracker.Count: Integer;
begin
  Result := Length(FData);
end;

function TFakeTracker.Data(AIndex: Integer): NativeInt;
begin
  Result := FData[AIndex];
end;

function TFakeTracker.Observers: Integer;
begin
  Result := Length(FObservers);
end;

procedure TFakeTracker.Edit(ANewLine: Integer);
var
  mSerial: Integer;
begin
  for mSerial in FObservers do
  begin
    FFollower.Changed(mSerial, TAtlasLineTracking.Encode(cChannel, cSource), ANewLine);
  end;
end;

procedure TFakeTracker.Close;
var
  mObservers: TArray<Integer>;
  mSerial: Integer;
begin
  mObservers := FObservers;
  FObservers := nil;
  for mSerial in mObservers do
  begin
    FFollower.Ended(mSerial);
  end;
end;

{ TBrokenTracker }

destructor TBrokenTracker.Destroy;
begin
  FObservers := nil;
  inherited Destroy;
end;

function TBrokenTracker._Release: Integer;
begin
  Result := inherited _Release;
  if Result = 0 then
  begin
    raise EInvalidOpException.Create('Release');
  end;
end;

{ TAtlasLineFollowerTests }

procedure TAtlasLineFollowerTests.Setup;
begin
  FFollower := TAtlasLineFollower.Create;
  FLeft := 0;
end;

procedure TAtlasLineFollowerTests.TearDown;
begin
  FreeAndNil(FFollower);
end;

procedure TAtlasLineFollowerTests.Follow(const ATracker: IAtlasLineTable; const AFileName: string;
  AStamp: Integer; AMatches: Boolean);
var
  mRequest: TAtlasFollowRequest;
begin
  mRequest := Default(TAtlasFollowRequest);
  mRequest.FileName := AFileName;
  mRequest.LineCount := cLineCount;
  mRequest.Channel := cChannel;
  mRequest.Stamp := AStamp;
  mRequest.Matches := AMatches;
  mRequest.Lines := TArray<Integer>.Create(cSource, cLineCount);
  FFollower.Follow(ATracker, mRequest);
end;

procedure TAtlasLineFollowerTests.CheckLine(const AFileName: string; AStamp, AExpected: Integer);
var
  mLines: TAtlasTrackedLines;
  mLine: Integer;
begin
  mLines := FFollower.Tracking.Current(AFileName, cChannel, AStamp);
  Assert.IsNotNull(mLines, AFileName);
  Assert.IsTrue(mLines.CurrentOf(cSource, mLine));
  Assert.AreEqual(AExpected, mLine, AFileName);
end;

procedure TAtlasLineFollowerTests.Stop(const AOpen: TArray<IAtlasLineTable>);
begin
  FLeft := FFollower.Stop(AOpen);
end;

procedure TAtlasLineFollowerTests.RegistersOnlyLinesOfTheBuffer;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1);
  Assert.AreEqual(1, mTracker.Count, 'Zeile 20 gibt es bei 20 Zeilen (0..19) nicht');
  Assert.AreEqual(cSource + 1, mTracker.Lines[0]);
  Assert.AreEqual(1, mTracker.Observers);
  mTracker.Edit(8);
  CheckLine(cA, 1, 8);
end;

procedure TAtlasLineFollowerTests.NextStampReplacesOwnLines;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  mTracker.AddLine(3, 42);
  Follow(mTable, cA, 1);
  Follow(mTable, cA, 2);
  Assert.AreEqual(2, mTracker.Count, 'die fremde Zeile und eine eigene');
  Assert.AreEqual(3, mTracker.Lines[0]);
  Assert.AreEqual(1, mTracker.Observers);
end;

procedure TAtlasLineFollowerTests.OtherTextIsNotRegistered;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1, False);
  Assert.AreEqual(0, mTracker.Count);
  Assert.AreEqual(0, mTracker.Observers);
  CheckLine(cA, 1, cSource);
end;

procedure TAtlasLineFollowerTests.WithoutTrackerIsUntracked;
begin
  Follow(nil, cA, 1);
  CheckLine(cA, 1, cSource);
end;

procedure TAtlasLineFollowerTests.RefusesWhilePainting;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  TAtlasLinePainting.Started;
  try
    Follow(mTable, cA, 1);
  finally
    TAtlasLinePainting.Finished;
  end;
  Assert.AreEqual(0, mTracker.Count);
  Assert.AreEqual(0, mTracker.Observers);
  Assert.IsNull(FFollower.Tracking.Current(cA, cChannel, 1), 'der Stand bleibt offen und wird nachgeholt');
  Follow(mTable, cA, 1);
  Assert.AreEqual(1, mTracker.Count);
end;

procedure TAtlasLineFollowerTests.RenamedBufferKeepsOneObserver;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1);
  mTracker.Name := cB;
  Follow(mTable, cB, 2);
  Assert.AreEqual(1, mTracker.Observers);
  Assert.IsNull(FFollower.Tracking.Find(cA, cChannel));
  mTracker.Edit(8);
  CheckLine(cB, 2, 8);
end;

procedure TAtlasLineFollowerTests.RenamedBufferWithOtherTextDropsOldName;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1);
  mTracker.Name := cB;
  Follow(mTable, cB, 2, False);
  Assert.IsNull(FFollower.Tracking.Find(cA, cChannel));
  mTracker.Edit(8);
  CheckLine(cB, 2, cSource);
end;

procedure TAtlasLineFollowerTests.EditBeforeNextFollowNoticesNewName;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1);
  mTracker.Name := cB;
  mTracker.Edit(8);
  Assert.IsNull(FFollower.Tracking.Find(cA, cChannel), 'wieder geöffnet stünde A sonst mit verschobenen Marken da');
end;

procedure TAtlasLineFollowerTests.CopyNeverMovesReopenedOriginal;
var
  mCopy, mOriginal: TFakeTracker;
  mCopyTable, mOriginalTable: IAtlasLineTable;
begin
  mCopy := TFakeTracker.Create(FFollower, cA);
  mCopyTable := mCopy;
  Follow(mCopyTable, cA, 1);
  mCopy.Name := cB;
  mOriginal := TFakeTracker.Create(FFollower, cA);
  mOriginalTable := mOriginal;
  Follow(mOriginalTable, cA, 2);
  mCopy.Edit(8);
  CheckLine(cA, 2, cSource);
  Follow(mCopyTable, cB, 3);
  Assert.AreEqual(1, mCopy.Observers);
  mCopy.Edit(9);
  mOriginal.Edit(6);
  CheckLine(cB, 3, 9);
  CheckLine(cA, 2, 6);
end;

procedure TAtlasLineFollowerTests.OlderTrackerOfSameNameIsIgnored;
var
  mOld, mNew: TFakeTracker;
  mOldTable, mNewTable: IAtlasLineTable;
begin
  mOld := TFakeTracker.Create(FFollower, cA);
  mOldTable := mOld;
  Follow(mOldTable, cA, 1);
  mNew := TFakeTracker.Create(FFollower, cA);
  mNewTable := mNew;
  Follow(mNewTable, cA, 2);
  mOld.Edit(8);
  CheckLine(cA, 2, cSource);
  mNew.Edit(7);
  CheckLine(cA, 2, 7);
end;

procedure TAtlasLineFollowerTests.EndOfOlderTrackerKeepsYoungerMapping;
var
  mOld, mNew: TFakeTracker;
  mOldTable, mNewTable: IAtlasLineTable;
begin
  mOld := TFakeTracker.Create(FFollower, cA);
  mOldTable := mOld;
  Follow(mOldTable, cA, 1);
  mNew := TFakeTracker.Create(FFollower, cA);
  mNewTable := mNew;
  Follow(mNewTable, cA, 2);
  mOld.Close;
  mNew.Edit(7);
  CheckLine(cA, 2, 7);
end;

procedure TAtlasLineFollowerTests.ClosedBufferIsForgotten;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1);
  mTracker.Close;
  Assert.IsNull(FFollower.Tracking.Find(cA, cChannel));
  Stop(nil);
  Assert.AreEqual(0, FLeft);
end;

procedure TAtlasLineFollowerTests.StopAfterRenameLeavesNothing;
var
  mTracker, mOther: TFakeTracker;
  mTable, mOtherTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  mOther := TFakeTracker.Create(FFollower, 'C:\P\C.pas');
  mOtherTable := mOther;
  Follow(mTable, cA, 1);
  mTracker.Name := cB;
  Stop(TArray<IAtlasLineTable>.Create(mOtherTable, mTable));
  Assert.AreEqual(0, mTracker.Observers);
  Assert.AreEqual(0, mTracker.Count);
  Assert.AreEqual(0, FLeft);
end;

procedure TAtlasLineFollowerTests.StopReleasesTrackerHeldOnlyByAtlas;
var
  mTable: IAtlasLineTable;
begin
  mTable := TFakeTracker.Create(FFollower, cA);
  Follow(mTable, cA, 1);
  mTable := nil;
  Stop(nil);
  Assert.AreEqual(0, FLeft);
end;

procedure TAtlasLineFollowerTests.StopCountsTrackerLivingElsewhere;
var
  mTable: IAtlasLineTable;
begin
  mTable := TFakeTracker.Create(FFollower, cA);
  Follow(mTable, cA, 1);
  Stop(nil);
  Assert.AreEqual(1, FLeft);
end;

procedure TAtlasLineFollowerTests.StopCountsObserverThatStays;
var
  mTracker: TFakeTracker;
  mTable: IAtlasLineTable;
begin
  mTracker := TFakeTracker.Create(FFollower, cA);
  mTable := mTracker;
  Follow(mTable, cA, 1);
  mTracker.KeepsObservers := True;
  Stop(TArray<IAtlasLineTable>.Create(mTable));
  Assert.AreEqual(1, FLeft);
end;

procedure TAtlasLineFollowerTests.StopSurvivesFailingRelease;
var
  mOpen: TFakeTracker;
  mBroken, mTable: IAtlasLineTable;
begin
  mBroken := TBrokenTracker.Create(FFollower, cB);
  Follow(mBroken, cB, 1);
  mBroken := nil;
  mOpen := TFakeTracker.Create(FFollower, cA);
  mTable := mOpen;
  Follow(mTable, cA, 1);
  Stop(TArray<IAtlasLineTable>.Create(mTable));
  Assert.AreEqual(0, mOpen.Observers);
  Assert.AreEqual(1, FLeft);
end;

procedure TAtlasLineFollowerTests.RenameOntoLiveNameDropsItsMapping;
var
  mRenamed, mOther: TFakeTracker;
  mRenamedTable, mOtherTable: IAtlasLineTable;
begin
  mOther := TFakeTracker.Create(FFollower, cB);
  mOtherTable := mOther;
  Follow(mOtherTable, cB, 1);
  mRenamed := TFakeTracker.Create(FFollower, cA);
  mRenamedTable := mRenamed;
  Follow(mRenamedTable, cA, 1);
  mRenamed.Name := cB;
  mRenamed.Edit(8);
  mRenamed.Edit(9);
  Assert.IsNull(FFollower.Tracking.Find(cB, cChannel), 'der nächste Stand meldet neu an');
end;

end.
