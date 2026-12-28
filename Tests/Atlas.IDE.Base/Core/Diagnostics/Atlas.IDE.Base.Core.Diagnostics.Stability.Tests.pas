/// <summary>Tests für Atlas.IDE.Base.Core.Diagnostics.Stability (#4016): Ereignisse aller fünf Quellen landen im Buch,
/// ohne Unit- und Projektnamen; abgeschaltet entsteht nichts; Aufräumen beim Start; Schreibfehler stören
/// nicht.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.Stability.Tests;

interface

uses
  System.SysUtils,
  System.Classes,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Core.Diagnostics.Stability;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasStabilityRecorderTests = class
  private
    FFolder: string;
    FLog: string;
    FThreadFails: Integer;
    function FileName: string;
    /// <summary>Thread für AWork; wirft EThread, solange FThreadFails größer als 0 ist.</summary>
    function NewThread(const AWork: TProc): TThread;
    /// <summary>Rekorder für FileName mit fester Uhr (15.12.2026 12:00 UTC).</summary>
    function NewRecorder: TAtlasStabilityRecorder;
    /// <summary>Beendet den Rekorder und gibt ihn frei; danach steht alles in der Datei.</summary>
    procedure Finish(ARecorder: TAtlasStabilityRecorder);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HangCarriesVersionsFunctionAndThreshold;
    [Test]
    procedure TripCarriesFunctionAndReason;
    /// <summary>Bremsungen der Hänger-Sicherung (#4009) zählen nicht als Abschaltung.</summary>
    [Test]
    procedure BrakeIsNoTrip;
    [Test]
    procedure ServerCrashCountsOnce;
    [Test]
    procedure CrashCarriesTheVersionsOfTheCrashedSession;
    [Test]
    procedure CrashOfAnUnknownFeatureLeavesItOut;
    /// <summary>Freitag abgestürzt, am Montag wieder gestartet: Der Absturz zählt am Freitag.</summary>
    [Test]
    procedure CrashCountsWhenTheSessionWasLastSeen;
    /// <summary>Ohne brauchbare letzte Zeit gilt der Start der Sitzung; nie eine Zeit in der Zukunft.</summary>
    [Test]
    procedure CrashWithoutLastSignFallsBack;
    [Test]
    procedure CompilerErrorKeepsCodesAndAddressSpace;
    [Test]
    procedure OrdinaryCompilerErrorIsNoEvent;
    [Test]
    procedure EventsKeepTheirOrder;
    [Test]
    procedure SwitchedOffRecordsNothing;
    [Test]
    procedure CompactDropsEventsOlderThanTheSetting;
    [Test]
    procedure SwitchedOffLeavesTheBookAlone;
    [Test]
    procedure WriteErrorGoesToTheLogOnce;
    /// <summary>Bekommt Windows keinen Thread mehr (Adressraum voll), merkt der Aufrufer nichts, und der nächste
    /// Auftrag schreibt beide.</summary>
    [Test]
    procedure FailedThreadStartIsMadeUpByTheNextEvent;
    [Test]
    procedure EventsFromManyThreadsAllLand;
    [Test]
    procedure AfterStopNothingIsRecorded;
    [Test]
    procedure ReadDeliversEverythingRecordedBefore;
    [Test]
    procedure ReadNamesDamagedLinesSizeAndTime;
    [Test]
    procedure ReadWorksWhileSwitchedOff;
    [Test]
    procedure ReadReportsWhyTheBookIsUnreadable;
    [Test]
    procedure ClearEmptiesTheBookBeforeItAnswers;
    [Test]
    procedure FailedClearNamesTheReason;
  end;

implementation

uses
  System.Math,
  System.DateUtils,
  System.IOUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.IDE.Base.Core.SafeMode,
  Atlas.Text.Stability.Contract,
  Atlas.Text.Stability.Book;

const
  // Ortszeit des Tests: UTC + 1 Stunde.
  cOffset = 1 / 24;

/// <summary>Fehlermeldung des Compilers mit einer Datei des Benutzers.</summary>
function CompilerError(const ACode, AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.FileName := 'C:\Kunde\Lohnabrechnung.pas';
  Result.Severity := TAtlasCompilerSeverity.Fatal;
  Result.Code := ACode;
  Result.Text := AText;
end;

/// <summary>Meldet 25 Hänger aus einem eigenen Thread; die Freigabe übernimmt der Aufrufer.</summary>
function HangThread(ARecorder: TAtlasStabilityRecorder): TThread;
const
  cEvents = 25;
begin
  Result := TThread.CreateAnonymousThread(
    procedure
    var
      mIndex: Integer;
    begin
      for mIndex := 1 to cEvents do
      begin
        ARecorder.Hang(1000 + mIndex, 500, 'Gliederung', '');
      end;
    end);
  Result.FreeOnTerminate := False;
end;

{ TAtlasStabilityRecorderTests }

function TAtlasStabilityRecorderTests.FileName: string;
begin
  Result := TPath.Combine(FFolder, TStabilityBook.cFileName);
end;

function TAtlasStabilityRecorderTests.NewThread(const AWork: TProc): TThread;
begin
  if FThreadFails > 0 then
  begin
    Dec(FThreadFails);
    raise EThread.CreateFmt('kein Platz für den Stapel', []);
  end;
  Result := TThread.CreateAnonymousThread(AWork);
end;

function TAtlasStabilityRecorderTests.NewRecorder: TAtlasStabilityRecorder;
var
  mHost: TAtlasStabilityHost;
begin
  mHost := Default(TAtlasStabilityHost);
  mHost.FileName := FileName;
  mHost.AtlasVersion := '2.6.0';
  mHost.DelphiVersion := 'Delphi 13';
  mHost.NowUtc :=
    function: TDateTime
    begin
      Result := EncodeDateTime(2026, 12, 15, 12, 0, 0, 0);
    end;
  mHost.UtcOffset :=
    function: TDateTime
    begin
      Result := cOffset;
    end;
  mHost.NewThread :=
    function(AWork: TProc): TThread
    begin
      Result := NewThread(AWork);
    end;
  mHost.Log :=
    procedure(AText: string)
    begin
      FLog := FLog + AText + #10;
    end;
  Result := TAtlasStabilityRecorder.Create(mHost);
  Result.Enabled := True;
end;

procedure TAtlasStabilityRecorderTests.Finish(ARecorder: TAtlasStabilityRecorder);
const
  cWaitMs = 20000;
begin
  try
    Assert.IsTrue(ARecorder.Stop(cWaitMs), 'der Schreiber endet');
  finally
    ARecorder.Free;
  end;
end;

procedure TAtlasStabilityRecorderTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasStability' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FLog := '';
  FThreadFails := 0;
end;

procedure TAtlasStabilityRecorderTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  FLog := '';
end;

procedure TAtlasStabilityRecorderTests.HangCarriesVersionsFunctionAndThreshold;
var
  mRecorder: TAtlasStabilityRecorder;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mRecorder.Hang(2100, 500, 'Gliederung', 'Atlas.IDE.Base.bpl+1A2B');
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Hang, mRead.Events[0].Kind);
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 12, 15, 12, 0, 0, 0), mRead.Events[0].TimeUtc), 'Uhr des Hosts');
  Assert.AreEqual('2.6.0', mRead.Events[0].AtlasVersion);
  Assert.AreEqual('Delphi 13', mRead.Events[0].DelphiVersion);
  Assert.AreEqual('Gliederung', mRead.Events[0].Feature);
  Assert.AreEqual('Atlas.IDE.Base.bpl+1A2B', mRead.Events[0].Detail);
  Assert.AreEqual(Int64(2100), mRead.Events[0].DurationMs);
  Assert.AreEqual(500, mRead.Events[0].ThresholdMs);
end;

procedure TAtlasStabilityRecorderTests.BrakeIsNoTrip;
var
  mRecorder: TAtlasStabilityRecorder;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mRecorder.Brake('Designer-Leiste', 'gebremst');
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Brake, mRead.Events[0].Kind);
  Assert.AreEqual('Designer-Leiste', mRead.Events[0].Feature);
  Assert.AreEqual('gebremst', mRead.Events[0].Detail);
end;

procedure TAtlasStabilityRecorderTests.TripCarriesFunctionAndReason;
var
  mRecorder: TAtlasStabilityRecorder;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mRecorder.Trip('Minimap', 'EAccessViolation');
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Trip, mRead.Events[0].Kind);
  Assert.AreEqual('Minimap', mRead.Events[0].Feature);
  Assert.AreEqual('EAccessViolation', mRead.Events[0].Detail);
end;

procedure TAtlasStabilityRecorderTests.ServerCrashCountsOnce;
var
  mRecorder: TAtlasStabilityRecorder;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mRecorder.ServerCrash('Stapelüberlauf (0xC00000FD)');
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.ServerCrash, mRead.Events[0].Kind);
  Assert.AreEqual(1, mRead.Events[0].Count);
  Assert.AreEqual('Stapelüberlauf (0xC00000FD)', mRead.Events[0].Detail);
end;

procedure TAtlasStabilityRecorderTests.CrashCarriesTheVersionsOfTheCrashedSession;
var
  mRecorder: TAtlasStabilityRecorder;
  mSession: TAtlasSessionMarker;
  mRead: TStabilityRead;
begin
  mSession := TAtlasSessionMarker.Create(4711, '2.5.0', EncodeDateTime(2026, 12, 15, 7, 30, 0, 0));
  mSession.Delphi := 'Delphi 12';
  mSession.AddFailure('Outline');
  mSession.AddFailure('Minimap');
  mRecorder := NewRecorder;
  mRecorder.Crash(mSession);
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Crash, mRead.Events[0].Kind);
  Assert.AreEqual('2.5.0', mRead.Events[0].AtlasVersion, 'nicht die laufende Version');
  Assert.AreEqual('Delphi 12', mRead.Events[0].DelphiVersion);
  Assert.AreEqual(TAtlasGuard.FeatureName(TAtlasFeature.Minimap), mRead.Events[0].Feature,
    'zuletzt fehlerhafte Funktion, benannt wie bei Hängern und Abschaltungen');
  Assert.AreEqual('2026-12-15T07:30:00.000Z', mRead.Events[0].Detail, 'Start der abgestürzten Sitzung');
end;

procedure TAtlasStabilityRecorderTests.CrashOfAnUnknownFeatureLeavesItOut;
var
  mRecorder: TAtlasStabilityRecorder;
  mSession: TAtlasSessionMarker;
  mRead: TStabilityRead;
begin
  mSession := TAtlasSessionMarker.Create(4711, '2.5.0', EncodeDateTime(2026, 12, 15, 7, 30, 0, 0));
  // Marke einer anderen Fassung von Atlas: Diese Funktion gibt es hier nicht.
  mSession.AddFailure('GibtEsNicht');
  mRecorder := NewRecorder;
  mRecorder.Crash(mSession);
  mRecorder.Crash(TAtlasSessionMarker.Create(4712, '2.5.0', EncodeDateTime(2026, 12, 15, 8, 0, 0, 0)));
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(2, Integer(Length(mRead.Events)));
  Assert.AreEqual('', mRead.Events[0].Feature);
  Assert.AreEqual('', mRead.Events[1].Feature, 'ohne Fehler keine Funktion');
end;

procedure TAtlasStabilityRecorderTests.CrashCountsWhenTheSessionWasLastSeen;
var
  mRecorder: TAtlasStabilityRecorder;
  mSession: TAtlasSessionMarker;
  mRead: TStabilityRead;
begin
  mSession := TAtlasSessionMarker.Create(4711, '2.6.0', EncodeDateTime(2026, 12, 11, 7, 30, 0, 0));
  mSession.SeenAt := EncodeDateTime(2026, 12, 11, 16, 58, 0, 0);
  mRecorder := NewRecorder;
  mRecorder.Crash(mSession);
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 12, 11, 16, 58, 0, 0), mRead.Events[0].TimeUtc),
    DateTimeToStr(mRead.Events[0].TimeUtc));
  Assert.AreEqual('2026-12-11T07:30:00.000Z', mRead.Events[0].Detail, 'Start der abgestürzten Sitzung');
end;

procedure TAtlasStabilityRecorderTests.CrashWithoutLastSignFallsBack;
var
  mRecorder: TAtlasStabilityRecorder;
  mSession: TAtlasSessionMarker;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mSession := TAtlasSessionMarker.Create(4711, '2.6.0', EncodeDateTime(2026, 12, 11, 7, 30, 0, 0));
  mRecorder.Crash(mSession);
  mRecorder.Crash(TAtlasSessionMarker.Create(4712, '2.6.0', 0));
  mSession.SeenAt := EncodeDateTime(2027, 1, 1, 0, 0, 0, 0);
  mRecorder.Crash(mSession);
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(3, Integer(Length(mRead.Events)));
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 12, 11, 7, 30, 0, 0), mRead.Events[0].TimeUtc), 'Start');
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 12, 15, 12, 0, 0, 0), mRead.Events[1].TimeUtc), 'ohne jede Zeit');
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 12, 15, 12, 0, 0, 0), mRead.Events[2].TimeUtc), 'Uhr verstellt');
end;

procedure TAtlasStabilityRecorderTests.CompilerErrorKeepsCodesAndAddressSpace;
var
  mRecorder: TAtlasStabilityRecorder;
  mText: string;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mRecorder.Compiled([CompilerError('F2084', 'Interner Fehler: URW1147 in Lohnabrechnung')],
    function: Integer
    begin
      Result := 3600;
    end);
  Finish(mRecorder);
  mText := TFile.ReadAllText(FileName, TEncoding.UTF8);
  Assert.IsFalse(mText.Contains('Lohnabrechnung'), 'kein Unitname: ' + mText);
  Assert.IsFalse(mText.Contains('Kunde'), 'kein Pfad: ' + mText);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(1, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.CompilerInternal, mRead.Events[0].Kind);
  Assert.AreEqual('F2084 URW1147', mRead.Events[0].Detail);
  Assert.AreEqual(3600, mRead.Events[0].AddressSpaceMb);
end;

procedure TAtlasStabilityRecorderTests.OrdinaryCompilerErrorIsNoEvent;
var
  mRecorder: TAtlasStabilityRecorder;
  mMeasured: Boolean;
begin
  mMeasured := False;
  mRecorder := NewRecorder;
  mRecorder.Compiled([CompilerError('E2003', 'Undeklarierter Bezeichner: Foo')],
    function: Integer
    begin
      mMeasured := True;
      Result := 1;
    end);
  Finish(mRecorder);
  Assert.IsFalse(TFile.Exists(FileName), 'kein Ereignis');
  Assert.IsFalse(mMeasured, 'Adressraum nur bei einem internen Fehler messen');
end;

procedure TAtlasStabilityRecorderTests.EventsKeepTheirOrder;
var
  mRecorder: TAtlasStabilityRecorder;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  mRecorder.Hang(600, 500, '', '');
  mRecorder.Trip('Minimap', '');
  mRecorder.ServerCrash('');
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(3, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Hang, mRead.Events[0].Kind);
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Trip, mRead.Events[1].Kind);
  Assert.AreEqual<TStabilityKind>(TStabilityKind.ServerCrash, mRead.Events[2].Kind);
end;

procedure TAtlasStabilityRecorderTests.SwitchedOffRecordsNothing;
var
  mRecorder: TAtlasStabilityRecorder;
begin
  mRecorder := NewRecorder;
  mRecorder.Enabled := False;
  mRecorder.Hang(2100, 500, 'Gliederung', '');
  mRecorder.Trip('Minimap', '');
  mRecorder.ServerCrash('');
  mRecorder.Crash(Default(TAtlasSessionMarker));
  mRecorder.Compiled([CompilerError('F2084', 'Internal Error: AV')], nil);
  Finish(mRecorder);
  Assert.IsFalse(TFile.Exists(FileName));
end;

procedure TAtlasStabilityRecorderTests.CompactDropsEventsOlderThanTheSetting;
var
  mRecorder: TAtlasStabilityRecorder;
  mEvent: TStabilityEvent;
  mError: string;
begin
  mEvent := Default(TStabilityEvent);
  mEvent.Kind := TStabilityKind.Hang;
  mEvent.TimeUtc := EncodeDateTime(2026, 12, 1, 0, 0, 0, 0);
  Assert.IsTrue(TStabilityBook.Append(FileName, mEvent, mError), mError);
  mEvent.TimeUtc := EncodeDateTime(2026, 12, 14, 0, 0, 0, 0);
  Assert.IsTrue(TStabilityBook.Append(FileName, mEvent, mError), mError);
  mRecorder := NewRecorder;
  mRecorder.Days := 7;
  mRecorder.Compact;
  Finish(mRecorder);
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Load(FileName).Events)));
end;

procedure TAtlasStabilityRecorderTests.SwitchedOffLeavesTheBookAlone;
var
  mRecorder: TAtlasStabilityRecorder;
  mEvent: TStabilityEvent;
  mError: string;
begin
  mEvent := Default(TStabilityEvent);
  mEvent.TimeUtc := EncodeDateTime(2020, 1, 1, 0, 0, 0, 0);
  Assert.IsTrue(TStabilityBook.Append(FileName, mEvent, mError), mError);
  mRecorder := NewRecorder;
  mRecorder.Enabled := False;
  mRecorder.Days := 7;
  mRecorder.Compact;
  Finish(mRecorder);
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Load(FileName).Events)));
end;

procedure TAtlasStabilityRecorderTests.WriteErrorGoesToTheLogOnce;
var
  mRecorder: TAtlasStabilityRecorder;
begin
  // Ein Ordner mit dem Namen der Datei: Das Buch lässt sich nicht öffnen.
  TDirectory.CreateDirectory(FileName);
  mRecorder := NewRecorder;
  mRecorder.Hang(2100, 500, 'Gliederung', '');
  mRecorder.Hang(2200, 500, 'Gliederung', '');
  Finish(mRecorder);
  Assert.AreEqual(1, Integer(Length(FLog.Split([#10], TStringSplitOptions.ExcludeEmpty))), FLog);
end;

procedure TAtlasStabilityRecorderTests.FailedThreadStartIsMadeUpByTheNextEvent;
var
  mRecorder: TAtlasStabilityRecorder;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  FThreadFails := 2;
  mRecorder.Hang(2100, 500, 'Gliederung', '');
  mRecorder.Trip('Minimap', '');
  Assert.IsFalse(TFile.Exists(FileName));
  mRecorder.ServerCrash('');
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(3, Integer(Length(mRead.Events)));
  Assert.AreEqual<TStabilityKind>(TStabilityKind.Hang, mRead.Events[0].Kind);
  Assert.AreEqual<TStabilityKind>(TStabilityKind.ServerCrash, mRead.Events[2].Kind);
  Assert.AreEqual(1, Integer(Length(FLog.Split([#10], TStringSplitOptions.ExcludeEmpty))), FLog);
  Assert.IsTrue(FLog.Contains('EThread'), FLog);
end;

procedure TAtlasStabilityRecorderTests.EventsFromManyThreadsAllLand;
const
  cExpected = 100;
var
  mRecorder: TAtlasStabilityRecorder;
  mThreads: array[0..3] of TThread;
  mIndex: Integer;
  mRead: TStabilityRead;
begin
  mRecorder := NewRecorder;
  for mIndex := Low(mThreads) to High(mThreads) do
  begin
    mThreads[mIndex] := HangThread(mRecorder);
    mThreads[mIndex].Start;
  end;
  for mIndex := Low(mThreads) to High(mThreads) do
  begin
    mThreads[mIndex].WaitFor;
    mThreads[mIndex].Free;
  end;
  Finish(mRecorder);
  mRead := TStabilityBook.Load(FileName);
  Assert.AreEqual(cExpected, Integer(Length(mRead.Events)));
  Assert.AreEqual(0, mRead.Skipped);
end;

procedure TAtlasStabilityRecorderTests.AfterStopNothingIsRecorded;
const
  cWaitMs = 20000;
var
  mRecorder: TAtlasStabilityRecorder;
begin
  mRecorder := NewRecorder;
  mRecorder.Hang(2100, 500, 'Gliederung', '');
  Assert.IsTrue(mRecorder.Stop(cWaitMs));
  mRecorder.Hang(2200, 500, 'Gliederung', '');
  Finish(mRecorder);
  Assert.AreEqual(1, Integer(Length(TStabilityBook.Load(FileName).Events)));
end;

procedure TAtlasStabilityRecorderTests.ReadDeliversEverythingRecordedBefore;
var
  mRecorder: TAtlasStabilityRecorder;
  mContent: TAtlasStabilityContent;
begin
  mRecorder := NewRecorder;
  mRecorder.Hang(2100, 500, 'Gliederung', '');
  mRecorder.Trip('Struktur', 'EAccessViolation');
  mRecorder.Read(
    procedure(const AContent: TAtlasStabilityContent)
    begin
      mContent := AContent;
    end);
  Finish(mRecorder);
  Assert.AreEqual(2, Integer(Length(mContent.Read.Events)));
  Assert.AreEqual('Struktur', mContent.Read.Events[1].Feature);
  Assert.AreEqual('', mContent.Error);
end;

procedure TAtlasStabilityRecorderTests.ReadNamesDamagedLinesSizeAndTime;
var
  mRecorder: TAtlasStabilityRecorder;
  mContent: TAtlasStabilityContent;
begin
  TFile.WriteAllText(FileName, 'kaputt'#10);
  mRecorder := NewRecorder;
  mRecorder.Read(
    procedure(const AContent: TAtlasStabilityContent)
    begin
      mContent := AContent;
    end);
  Finish(mRecorder);
  Assert.AreEqual(1, mContent.Read.Skipped);
  Assert.AreEqual(Int64(7), mContent.SizeBytes);
  Assert.IsTrue(SameDateTime(EncodeDateTime(2026, 12, 15, 13, 0, 0, 0), mContent.ReadAt), 'Ortszeit');
  Assert.IsTrue(SameValue(cOffset, mContent.UtcOffset), 'Abstand zu UTC');
end;

procedure TAtlasStabilityRecorderTests.ReadWorksWhileSwitchedOff;
var
  mRecorder: TAtlasStabilityRecorder;
  mAnswers: Integer;
begin
  mAnswers := 0;
  mRecorder := NewRecorder;
  mRecorder.Enabled := False;
  mRecorder.Read(
    procedure(const AContent: TAtlasStabilityContent)
    begin
      Inc(mAnswers);
    end);
  Finish(mRecorder);
  Assert.AreEqual(1, mAnswers);
end;

procedure TAtlasStabilityRecorderTests.ReadReportsWhyTheBookIsUnreadable;
var
  mRecorder: TAtlasStabilityRecorder;
  mContent: TAtlasStabilityContent;
  mBlocker: TFileStream;
begin
  // Eine andere Anwendung hält die Datei fest.
  mBlocker := TFileStream.Create(FileName, fmCreate or fmShareExclusive);
  try
    mRecorder := NewRecorder;
    mRecorder.Read(
      procedure(const AContent: TAtlasStabilityContent)
      begin
        mContent := AContent;
      end);
    Finish(mRecorder);
  finally
    mBlocker.Free;
  end;
  Assert.AreEqual(0, Integer(Length(mContent.Read.Events)));
  Assert.AreNotEqual('', mContent.Error);
end;

procedure TAtlasStabilityRecorderTests.ClearEmptiesTheBookBeforeItAnswers;
var
  mRecorder: TAtlasStabilityRecorder;
  mContent: TAtlasStabilityContent;
begin
  mContent := Default(TAtlasStabilityContent);
  mContent.SizeBytes := -1;
  mRecorder := NewRecorder;
  mRecorder.Hang(2100, 500, 'Gliederung', '');
  mRecorder.Clear(
    procedure(const AContent: TAtlasStabilityContent)
    begin
      mContent := AContent;
    end);
  Finish(mRecorder);
  Assert.AreEqual(Int64(0), mContent.SizeBytes);
  Assert.AreEqual(0, Integer(Length(mContent.Read.Events)));
  Assert.AreEqual(Int64(0), TFile.GetSize(FileName));
end;

procedure TAtlasStabilityRecorderTests.FailedClearNamesTheReason;
var
  mRecorder: TAtlasStabilityRecorder;
  mContent: TAtlasStabilityContent;
  mBlocker: TFileStream;
begin
  // Eine andere Anwendung hält die Datei fest.
  mBlocker := TFileStream.Create(FileName, fmCreate or fmShareExclusive);
  try
    mRecorder := NewRecorder;
    mRecorder.Clear(
      procedure(const AContent: TAtlasStabilityContent)
      begin
        mContent := AContent;
      end);
    Finish(mRecorder);
  finally
    mBlocker.Free;
  end;
  Assert.IsTrue(mContent.ClearFailed);
  Assert.AreNotEqual('', mContent.Error);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityRecorderTests);

end.
