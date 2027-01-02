unit Atlas.IDE.VersionControl.LocalHistory.Providers.Recorder.Tests;

// Aufzeichner des lokalen Verlaufs (#4005): ein Verlauf je Ordner, Ereignisse in fester Reihenfolge, Ausgangsstand,
// Marken mit Puffern und Projektdateien, Marke vor einem Befehl der Versionsverwaltung mit kurzer Grenze, Ergebnisse im
// Hauptthread. Ablage, Uhr und Editor sind Attrappen; ein Test läuft gegen die echte Ablage.

interface

uses
  System.SysUtils,
  System.Classes,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Tests.LocalHistoryDouble,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Recorder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryRecorderTests = class
  private const
    cRoot = 'C:\Projekt';
    cOther = 'C:\Anderes';
    /// <summary>So lange wartet ein Test höchstens auf den Hintergrund.</summary>
    cPatienceMs = 5000;
  private
    FCalls: TLocalHistoryCalls;
    /// <summary>Im Editor offene Dateien.</summary>
    FOpen: TArray<string>;
    /// <summary>So oft wurde die Datei A.pas, B.pas … geschrieben; 0 = es gibt sie nicht. Der Hintergrund liest nur.
    /// </summary>
    FWritten: array['A'..'C'] of Integer;
    FRecorder: IAtlasLocalHistoryRecorder;
    /// <summary>Ungespeicherte Puffer als „Datei=Text“.</summary>
    FBuffers: TArray<string>;
    /// <summary>Geöffnete Ordner, mit Komma getrennt.</summary>
    FOpened: string;
    FLog: string;
    /// <summary>Fehler der nächsten geöffneten Ablage.</summary>
    FError: string;
    /// <summary>Zahl der Meldungen an den Zuhörer von Listen.</summary>
    FTold: Integer;
    /// <summary>Dienste mit den Attrappen des Tests.</summary>
    function Services: TAtlasLocalHistoryServices;
    /// <summary>Puffer des Tests als Dienst.</summary>
    function Buffers(const ARoot: string): TArray<TAtlasLocalHistoryBuffer>;
    /// <summary>Öffnet den Verlauf des Ordners ARoot; '' = kein Projekt.</summary>
    procedure Use(const ARoot: string; ADays: Integer = 7; AEnabled: Boolean = True);
    /// <summary>Öffnet cRoot und vergisst, was dabei aufgezeichnet wurde.</summary>
    procedure Start;
    /// <summary>Wartet, bis die Warteschlange alles bis hier erledigt hat.</summary>
    procedure Settle;
    /// <summary>Wie Settle; liefert, was bis dahin an den Ablagen ankam.</summary>
    function Recorded: string;
    /// <summary>Öffnet die Dateien ANames („AB“ = A.pas und B.pas) im Editor.</summary>
    procedure Open(const ANames: string);
    /// <summary>Schreibt die Dateien ANames, ohne dass ein Takt folgt.</summary>
    procedure Write(const ANames: string);
    /// <summary>Ein Takt mit den offenen Dateien; wartet, bis der Hintergrund fertig ist.</summary>
    procedure Look;
    /// <summary>Speichert die offenen Dateien ANames und lässt den Aufzeichner es bemerken.</summary>
    procedure Save(const ANames: string);
    /// <summary>Marke der Art AKind mit AText.</summary>
    function MarkOf(AKind: TAtlasLocalHistoryKind; const AText: string): TAtlasLocalHistoryMark;
    /// <summary>Meldet FTold als Zuhörer an.</summary>
    function Listen: Integer;
    /// <summary>Ruft BeforeVcs in einem eigenen Thread auf; der Aufrufer gibt ihn frei.</summary>
    function VcsThread(const AFolder: string): TThread;
    /// <summary>Wartet auf AThread und arbeitet dabei den Hauptthread ab, wenn APump.</summary>
    procedure Await(AThread: TThread; APump: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Projekt gibt es keinen Verlauf, und kein Ereignis geht verloren an einen falschen.</summary>
    [Test]
    procedure WithoutProjectThereIsNoHistory;
    /// <summary>Abgeschaltet: kein Verlauf, keine Aufzeichnung.</summary>
    [Test]
    procedure SwitchedOffRecordsNothing;
    /// <summary>Beim Öffnen gelten zuerst die Regeln; dieselben kommen nicht noch einmal, geänderte schon.</summary>
    [Test]
    procedure RulesReachTheHistory;
    /// <summary>„Alle speichern“ ergibt einen Stand.</summary>
    [Test]
    procedure SavedFilesBecomeOneEntry;
    /// <summary>Eine geöffnete Datei merkt sich der Verlauf einmal, eine noch nie gespeicherte nicht.</summary>
    [Test]
    procedure OpenedFileIsRemembered;
    /// <summary>Wer gleich nach dem Speichern weitertippt, verliert den gespeicherten Stand nicht.</summary>
    [Test]
    procedure SaveIsRecordedWhileTyping;
    /// <summary>Gespeichert und sofort das Projekt gewechselt: Der Stand gehört noch in den alten Ordner.</summary>
    [Test]
    procedure SaveIsRecordedBeforeTheFolderChanges;
    /// <summary>Der Ausgangsstand kommt beim ersten Ändern, nach dem Speichern wieder.</summary>
    [Test]
    procedure FirstChangeSecuresTheFile;
    /// <summary>Im neuen Ordner sind schon geänderte Puffer noch nicht gesichert.</summary>
    [Test]
    procedure OtherFolderSecuresAgain;
    /// <summary>Jeder Ordner behält seinen Verlauf, auch nach einem Wechsel hin und zurück.</summary>
    [Test]
    procedure HistoryIsKeptPerFolder;
    /// <summary>Eine Marke bekommt ungespeicherte Puffer und Projektdateien; eigene Texte gehen vor.</summary>
    [Test]
    procedure MarkCarriesBuffersAndProjectFiles;
    /// <summary>Die Marke trägt die Zeit des Ereignisses, nicht die des Schreibens.</summary>
    [Test]
    procedure MarkKeepsTheTimeOfTheEvent;
    /// <summary>Eine Marke mit Bedingung entsteht nur, wenn sie zutrifft.</summary>
    [Test]
    procedure UnwantedMarkIsNotSet;
    /// <summary>SetMark liefert Kennung und Fehler im Hauptthread.</summary>
    [Test]
    procedure SetMarkReturnsTheOutcome;
    /// <summary>Run läuft hinter den gemeldeten Ereignissen, danach ADone im Hauptthread.</summary>
    [Test]
    procedure RunWorksBehindTheEvents;
    /// <summary>Nach einem Wechsel des Ordners kommt kein Ergebnis mehr.</summary>
    [Test]
    procedure ResultIsDroppedAfterAnotherFolder;
    /// <summary>Zuhörer erfahren neue Stände, Wechsel und Abschalten.</summary>
    [Test]
    procedure ListenersHearEveryChange;
    /// <summary>Eine volle Ablage steht einmal im Protokoll und stört nicht.</summary>
    [Test]
    procedure ErrorIsLoggedOnce;
    /// <summary>Was die Ablage nicht festhalten konnte, kommt mit dem nächsten Takt wieder (#4346).</summary>
    [Test]
    procedure FailedSaveIsRecordedAgain;
    /// <summary>Während WithoutEditMark setzt ein Umbau keine Marke, auch nicht nach einem Fehler darin zu viel.
    /// </summary>
    [Test]
    procedure WithoutEditMarkIsLimitedToTheCall;
    /// <summary>Vor dem Befehl ist die Marke gesetzt, mit den Puffern des Editors.</summary>
    [Test]
    procedure VcsMarkIsSetBeforeTheCommand;
    /// <summary>Antwortet der Hauptthread nicht, gibt es die Marke ohne Puffer.</summary>
    [Test]
    procedure VcsMarkWithoutTheMainThread;
    /// <summary>Ein Befehl in einem anderen Ordner berührt den Verlauf nicht, einer darüber oder darunter schon.
    /// </summary>
    [Test]
    [TestCase('derselbe', 'C:\Projekt,True')]
    [TestCase('andere Schreibweise', 'c:/projekt/,True')]
    [TestCase('darunter', 'C:\Projekt\Src,True')]
    [TestCase('darüber', 'C:\,True')]
    [TestCase('daneben', 'C:\Projekt2,False')]
    [TestCase('leer', ',False')]
    procedure VcsMarkOnlyForTheFolder(const AFolder: string; AMarked: Boolean);
    /// <summary>Hängt die Ablage, wartet der Befehl nur kurz.</summary>
    [Test]
    procedure VcsCommandWaitsOnlyShortly;
    /// <summary>Im Hauptthread hält nichts auf: keine Marke.</summary>
    [Test]
    procedure VcsMarkNeverBlocksTheMainThread;
    /// <summary>Anhalten zeichnet Gemeldetes noch auf; danach passiert nichts mehr.</summary>
    [Test]
    procedure StopKeepsWhatWasReported;
    /// <summary>Viele offene Dateien und eine Marke kosten den Hauptthread kaum Zeit, auch bei hängender
    /// Ablage.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ReportingCostsTheMainThreadNothing;
    /// <summary>Speichern und Marke landen in der echten Ablage.</summary>
    [Test]
    procedure RecordsIntoTheRealStore;
  end;

implementation

uses
  System.SyncObjs,
  Atlas.Tests.Benchmark,
  Atlas.Tests.Wait,
  Atlas.Tests.LocalHistory,
  Atlas.Tests.LocalHistoryFolder,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasLocalHistoryRecorderTests }

procedure TAtlasLocalHistoryRecorderTests.Setup;
begin
  FTold := 0;
  FillChar(FWritten, SizeOf(FWritten), 0);
  FCalls := TLocalHistoryCalls.Create;
  FRecorder := TAtlasLocalHistoryRecorder.Create(Services);
end;

procedure TAtlasLocalHistoryRecorderTests.TearDown;
begin
  FCalls.Open;
  FRecorder.Stop;
  // Was noch im Hauptthread wartet, liefe sonst in einem späteren Test.
  CheckSynchronize;
  FRecorder := nil;
  FreeAndNil(FCalls);
  FBuffers := nil;
  FOpen := nil;
  FOpened := '';
  FLog := '';
  FError := '';
  TAtlasGuard.Fuse.ResetAll;
end;

function TAtlasLocalHistoryRecorderTests.Buffers(const ARoot: string): TArray<TAtlasLocalHistoryBuffer>;
var
  mIndex: Integer;
  mParts: TArray<string>;
begin
  Result := nil;
  SetLength(Result, Length(FBuffers));
  for mIndex := 0 to High(FBuffers) do
  begin
    mParts := FBuffers[mIndex].Split(['=']);
    Result[mIndex].FileName := ARoot + '\' + mParts[0];
    Result[mIndex].Text := mParts[1];
  end;
end;

function TAtlasLocalHistoryRecorderTests.Services: TAtlasLocalHistoryServices;
begin
  Result := TAtlasLocalHistoryRecorder.StandardServices;
  Result.Module := 0;
  Result.Stamp :=
    function(AFileName: string): string
    begin
      Result := '';
      if AFileName.EndsWith('.pas') and (FWritten[ExtractFileName(AFileName)[1]] > 0) then
      begin
        Result := IntToStr(FWritten[ExtractFileName(AFileName)[1]]);
      end;
    end;
  Result.BuffersWaitMs := 200;
  Result.MarkWaitMs := 400;
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := TLocalHistorySample.At(3);
    end;
  Result.Open :=
    function(ARoot: string): IAtlasLocalHistory
    var
      mDouble: TLocalHistoryDouble;
    begin
      FOpened := FOpened + ARoot + ',';
      mDouble := TLocalHistoryDouble.Create(ARoot, FCalls);
      mDouble.Error := FError;
      Result := mDouble;
    end;
  Result.Buffers :=
    function(ARoot: string): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := Buffers(ARoot);
    end;
  Result.ProjectFiles :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create(cRoot + '\Kasse.dproj', cRoot + '\Kasse.dpr');
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      FLog := FLog + AText + '|';
    end;
end;

procedure TAtlasLocalHistoryRecorderTests.Use(const ARoot: string; ADays: Integer; AEnabled: Boolean);
var
  mPlace: TAtlasLocalHistoryPlace;
begin
  mPlace := Default(TAtlasLocalHistoryPlace);
  mPlace.Enabled := AEnabled;
  mPlace.Root := ARoot;
  mPlace.Rules.Days := ADays;
  FRecorder.Use(mPlace);
end;

procedure TAtlasLocalHistoryRecorderTests.Start;
begin
  Use(cRoot);
  Settle;
  FCalls.Clear;
end;

procedure TAtlasLocalHistoryRecorderTests.Settle;
var
  mDone: Boolean;
begin
  mDone := False;
  Assert.IsTrue(FRecorder.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
    end,
    procedure
    begin
      mDone := True;
    end), 'Verlauf offen');
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := mDone;
    end, cPatienceMs), 'Warteschlange fertig');
end;

function TAtlasLocalHistoryRecorderTests.Recorded: string;
begin
  Settle;
  Result := FCalls.Text;
end;

procedure TAtlasLocalHistoryRecorderTests.Open(const ANames: string);
var
  mName: Char;
begin
  for mName in ANames do
  begin
    FOpen := FOpen + [cRoot + '\' + mName + '.pas'];
  end;
  Write(ANames);
  Look;
  FCalls.Clear;
end;

procedure TAtlasLocalHistoryRecorderTests.Write(const ANames: string);
var
  mName: Char;
begin
  for mName in ANames do
  begin
    Inc(FWritten[mName]);
  end;
end;

procedure TAtlasLocalHistoryRecorderTests.Look;
begin
  FRecorder.Opened(FOpen);
  Settle;
end;

procedure TAtlasLocalHistoryRecorderTests.Save(const ANames: string);
begin
  Write(ANames);
  Look;
  Look;
end;

function TAtlasLocalHistoryRecorderTests.MarkOf(AKind: TAtlasLocalHistoryKind;
  const AText: string): TAtlasLocalHistoryMark;
begin
  Result := Default(TAtlasLocalHistoryMark);
  Result.Kind := AKind;
  Result.Text := AText;
end;

function TAtlasLocalHistoryRecorderTests.Listen: Integer;
begin
  Result := FRecorder.AddListener(
    procedure
    begin
      Inc(FTold);
    end);
end;

function TAtlasLocalHistoryRecorderTests.VcsThread(const AFolder: string): TThread;
var
  mFolder: string;
begin
  mFolder := AFolder;
  Result := TThread.CreateAnonymousThread(
    procedure
    begin
      FRecorder.BeforeVcs('git pull', mFolder);
      FCalls.Add('Befehl');
    end);
  Result.FreeOnTerminate := False;
  Result.Start;
end;

procedure TAtlasLocalHistoryRecorderTests.Await(AThread: TThread; APump: Boolean);
var
  mFinished: TFunc<Boolean>;
begin
  mFinished :=
    function: Boolean
    begin
      Result := AThread.Finished;
    end;
  if APump then
  begin
    Assert.IsTrue(TTestWait.Synchronized(mFinished, cPatienceMs), 'Befehl fertig');
  end
  else
  begin
    Assert.IsTrue(TTestWait.Reached(mFinished, cPatienceMs), 'Befehl fertig');
  end;
end;

procedure TAtlasLocalHistoryRecorderTests.WithoutProjectThereIsNoHistory;
begin
  Assert.AreEqual<TAtlasLocalHistoryAvailability>(TAtlasLocalHistoryAvailability.NoFolder, FRecorder.Availability);
  FRecorder.Opened(['C:\Projekt\A.pas']);
  FRecorder.Modified(['C:\Projekt\A.pas']);
  FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BuildOk, 'x'), nil);
  Assert.IsFalse(FRecorder.SetMark(MarkOf(TAtlasLocalHistoryKind.Own, 'x'), nil));
  Assert.IsFalse(FRecorder.Run(nil, nil));
  Use('');
  Assert.AreEqual<TAtlasLocalHistoryAvailability>(TAtlasLocalHistoryAvailability.NoFolder, FRecorder.Availability);
  Assert.AreEqual('', FRecorder.Root);
  Assert.AreEqual('', FOpened);
end;

procedure TAtlasLocalHistoryRecorderTests.SwitchedOffRecordsNothing;
begin
  Start;
  Use(cRoot, 7, False);
  Assert.AreEqual<TAtlasLocalHistoryAvailability>(TAtlasLocalHistoryAvailability.Off, FRecorder.Availability);
  Assert.AreEqual('', FRecorder.Root);
  Write('A');
  FRecorder.Opened([cRoot + '\A.pas']);
  FRecorder.Modified([cRoot + '\B.pas']);
  FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BuildOk, 'x'), nil);
  Assert.IsFalse(FRecorder.SetMark(MarkOf(TAtlasLocalHistoryKind.Own, 'x'), nil));
  Use(cRoot);
  Assert.AreEqual('Regeln 7', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.RulesReachTheHistory;
begin
  Use(cRoot);
  Assert.AreEqual<TAtlasLocalHistoryAvailability>(TAtlasLocalHistoryAvailability.Ready, FRecorder.Availability);
  Assert.AreEqual(cRoot, FRecorder.Root);
  Assert.AreEqual('Regeln 7', Recorded);
  Use(cRoot);
  Assert.AreEqual('Regeln 7', Recorded);
  Use(cRoot, 14);
  Assert.AreEqual('Regeln 7; Regeln 14', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.SavedFilesBecomeOneEntry;
begin
  Start;
  Open('AB');
  Save('AB');
  Assert.AreEqual('gespeichert A.pas+B.pas', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.OpenedFileIsRemembered;
begin
  Start;
  Write('A');
  FOpen := TArray<string>.Create(cRoot + '\A.pas', cRoot + '\B.pas');
  Look;
  Look;
  Assert.AreEqual('geöffnet A.pas', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.SaveIsRecordedWhileTyping;
begin
  Start;
  Open('A');
  // Gespeichert und sofort weitergetippt: Der Takt sieht den Puffer nur ungespeichert.
  FRecorder.Modified([cRoot + '\A.pas']);
  Write('A');
  Look;
  FRecorder.Modified([cRoot + '\A.pas']);
  Look;
  Assert.AreEqual('Ausgangsstand A.pas; gespeichert A.pas', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.SaveIsRecordedBeforeTheFolderChanges;
begin
  Start;
  Open('A');
  Write('A');
  Use(cOther);
  Assert.AreEqual('gespeichert A.pas; Regeln 7', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.FirstChangeSecuresTheFile;
begin
  Start;
  FRecorder.Modified([cRoot + '\A.pas']);
  FRecorder.Modified([cRoot + '\a.pas', cRoot + '\B.pas']);
  FRecorder.Modified([cRoot + '\B.pas']);
  FRecorder.Modified([cRoot + '\A.pas', cRoot + '\B.pas']);
  Assert.AreEqual('Ausgangsstand A.pas; Ausgangsstand B.pas; Ausgangsstand A.pas', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.OtherFolderSecuresAgain;
begin
  Start;
  FRecorder.Modified([cOther + '\A.pas']);
  Use(cOther);
  FRecorder.Modified([cOther + '\A.pas']);
  Assert.AreEqual('Ausgangsstand A.pas; Regeln 7; Ausgangsstand A.pas', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.HistoryIsKeptPerFolder;
begin
  Use(cRoot);
  Use(cOther);
  Use(cRoot + '\');
  Settle;
  Assert.AreEqual(cRoot + ',' + cOther + ',', FOpened);
  Assert.AreEqual(cRoot, FRecorder.Root);
end;

procedure TAtlasLocalHistoryRecorderTests.MarkCarriesBuffersAndProjectFiles;
var
  mMark: TAtlasLocalHistoryMark;
begin
  Start;
  FBuffers := TArray<string>.Create('A.pas=Puffer A', 'B.pas=Puffer B');
  mMark := MarkOf(TAtlasLocalHistoryKind.BeforeEdit, 'Umbau');
  SetLength(mMark.Buffers, 1);
  mMark.Buffers[0].FileName := cRoot + '\a.pas';
  mMark.Buffers[0].Text := 'vorher';
  FRecorder.Mark(mMark, nil);
  Assert.AreEqual('BeforeEdit Umbau a.pas=vorher B.pas=Puffer B mit Kasse.dproj+Kasse.dpr', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.MarkKeepsTheTimeOfTheEvent;
var
  mMark: TAtlasLocalHistoryMark;
begin
  Start;
  FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.TestsGreen, 'x'), nil);
  mMark := MarkOf(TAtlasLocalHistoryKind.BuildOk, 'y');
  mMark.TimeUtc := TLocalHistorySample.At(1);
  FRecorder.Mark(mMark, nil);
  Settle;
  Assert.AreEqual<Integer>(2, Length(FCalls.Times));
  Assert.AreEqual<TDateTime>(TLocalHistorySample.At(3), FCalls.Times[0]);
  Assert.AreEqual<TDateTime>(TLocalHistorySample.At(1), FCalls.Times[1]);
end;

procedure TAtlasLocalHistoryRecorderTests.UnwantedMarkIsNotSet;
begin
  Start;
  FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BeforeEdit, 'nein'),
    function: Boolean
    begin
      Result := False;
    end);
  FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BeforeEdit, 'ja'),
    function: Boolean
    begin
      Result := True;
    end);
  Assert.AreEqual('BeforeEdit ja mit Kasse.dproj+Kasse.dpr', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.SetMarkReturnsTheOutcome;
var
  mOutcome: TAtlasLocalHistoryOutcome;
  mMain: Boolean;
begin
  FError := 'voll';
  Use(cRoot);
  mMain := False;
  mOutcome := Default(TAtlasLocalHistoryOutcome);
  Assert.IsTrue(FRecorder.SetMark(MarkOf(TAtlasLocalHistoryKind.Own, 'vor dem Umbau'),
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    begin
      mOutcome := AOutcome;
      mMain := TThread.CurrentThread.ThreadID = MainThreadID;
    end));
  Settle;
  Assert.AreEqual('voll', mOutcome.Error);
  Assert.IsTrue(mMain);
end;

procedure TAtlasLocalHistoryRecorderTests.RunWorksBehindTheEvents;
var
  mRoot: string;
begin
  Start;
  FRecorder.Modified([cRoot + '\A.pas']);
  FRecorder.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      mRoot := AHistory.Root;
      FCalls.Add('Fenster');
    end, nil);
  Assert.AreEqual('Ausgangsstand A.pas; Fenster', Recorded);
  Assert.AreEqual(cRoot, mRoot);
end;

procedure TAtlasLocalHistoryRecorderTests.ResultIsDroppedAfterAnotherFolder;
var
  mDone: Integer;
begin
  Start;
  mDone := 0;
  FCalls.Close;
  FRecorder.SetMark(MarkOf(TAtlasLocalHistoryKind.Own, 'x'),
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    begin
      Inc(mDone);
    end);
  FRecorder.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      FCalls.Add('Arbeit in ' + AHistory.Root);
    end,
    procedure
    begin
      Inc(mDone);
    end);
  Use(cOther);
  FCalls.Open;
  Assert.AreEqual('Own x mit Kasse.dproj+Kasse.dpr; Arbeit in ' + cRoot + '; Regeln 7', Recorded);
  Assert.AreEqual(0, mDone);
end;

procedure TAtlasLocalHistoryRecorderTests.ListenersHearEveryChange;
var
  mListener: Integer;
begin
  mListener := Listen;
  Use(cRoot);
  Assert.AreEqual(1, FTold, 'geöffnet');
  FRecorder.Modified([cRoot + '\A.pas']);
  Settle;
  Assert.AreEqual(2, FTold, 'neuer Stand');
  Use(cRoot);
  Assert.AreEqual(2, FTold, 'nichts geändert');
  Use(cOther);
  Assert.AreEqual(3, FTold, 'anderer Ordner');
  Use(cOther, 7, False);
  Assert.AreEqual(4, FTold, 'abgeschaltet');
  FRecorder.RemoveListener(mListener);
  Use(cRoot);
  Assert.AreEqual(4, FTold, 'abgemeldet');
end;

procedure TAtlasLocalHistoryRecorderTests.ErrorIsLoggedOnce;
begin
  FError := 'voll';
  Use(cRoot);
  FRecorder.Modified([cRoot + '\A.pas']);
  FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BuildOk, 'x'), nil);
  Settle;
  Assert.AreEqual('Lokaler Verlauf: voll|', FLog);
end;

procedure TAtlasLocalHistoryRecorderTests.FailedSaveIsRecordedAgain;
begin
  FError := 'voll';
  Start;
  Open('A');
  Save('A');
  Look;
  Assert.AreEqual('gespeichert A.pas; gespeichert A.pas', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.WithoutEditMarkIsLimitedToTheCall;
var
  mInside: Boolean;
begin
  mInside := True;
  Assert.IsTrue(FRecorder.EditsAreMarked);
  Assert.WillRaise(
    procedure
    begin
      FRecorder.WithoutEditMark(
        procedure
        begin
          mInside := FRecorder.EditsAreMarked;
          raise EInvalidOpException.Create('Test');
        end);
    end, EInvalidOpException);
  Assert.IsFalse(mInside);
  Assert.IsTrue(FRecorder.EditsAreMarked);
end;

procedure TAtlasLocalHistoryRecorderTests.VcsMarkIsSetBeforeTheCommand;
var
  mThread: TThread;
begin
  Start;
  FBuffers := TArray<string>.Create('A.pas=neu');
  FRecorder.Modified([cRoot + '\B.pas']);
  mThread := VcsThread(cRoot);
  try
    Await(mThread, True);
    Assert.AreEqual('Ausgangsstand B.pas; BeforeVcs git pull A.pas=neu mit Kasse.dproj+Kasse.dpr; Befehl', FCalls.Text);
  finally
    mThread.Free;
  end;
end;

procedure TAtlasLocalHistoryRecorderTests.VcsMarkWithoutTheMainThread;
var
  mThread: TThread;
begin
  Start;
  FBuffers := TArray<string>.Create('A.pas=neu');
  mThread := VcsThread(cRoot);
  try
    Await(mThread, False);
    Assert.AreEqual('BeforeVcs git pull; Befehl', FCalls.Text);
    // Was der Hauptthread danach noch abarbeitet, setzt keine zweite Marke.
    Assert.AreEqual('BeforeVcs git pull; Befehl', Recorded);
  finally
    mThread.Free;
  end;
end;

procedure TAtlasLocalHistoryRecorderTests.VcsMarkOnlyForTheFolder(const AFolder: string; AMarked: Boolean);
var
  mThread: TThread;
begin
  Start;
  mThread := VcsThread(AFolder);
  try
    Await(mThread, True);
    Assert.AreEqual(AMarked, FCalls.Text.StartsWith('BeforeVcs'));
  finally
    mThread.Free;
  end;
end;

procedure TAtlasLocalHistoryRecorderTests.VcsCommandWaitsOnlyShortly;
var
  mThread: TThread;
begin
  Start;
  FCalls.Close;
  mThread := VcsThread(cRoot);
  try
    Await(mThread, True);
    Assert.AreEqual('Befehl', FCalls.Text, 'der Befehl läuft ohne die Marke weiter');
    FCalls.Open;
    Assert.AreEqual('Befehl; BeforeVcs git pull mit Kasse.dproj+Kasse.dpr', Recorded);
  finally
    mThread.Free;
  end;
end;

procedure TAtlasLocalHistoryRecorderTests.VcsMarkNeverBlocksTheMainThread;
begin
  Start;
  FRecorder.BeforeVcs('git pull', cRoot);
  Assert.AreEqual('', Recorded);
end;

procedure TAtlasLocalHistoryRecorderTests.StopKeepsWhatWasReported;
var
  mDone: Boolean;
begin
  Start;
  mDone := False;
  Open('A');
  CheckSynchronize;
  Listen;
  FRecorder.Modified([cRoot + '\B.pas']);
  // Gespeichert und gleich beendet: Dem letzten Takt folgt kein zweiter.
  Write('A');
  FRecorder.SetMark(MarkOf(TAtlasLocalHistoryKind.Own, 'x'),
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    begin
      mDone := True;
    end);
  FRecorder.Stop;
  Assert.AreEqual('Ausgangsstand B.pas; Own x mit Kasse.dproj+Kasse.dpr; gespeichert A.pas', FCalls.Text);
  CheckSynchronize;
  Assert.IsFalse(mDone, 'kein Ergebnis nach dem Ende');
  Assert.AreEqual(0, FTold, 'keine Meldung nach dem Ende');
  Assert.AreEqual<TAtlasLocalHistoryAvailability>(TAtlasLocalHistoryAvailability.NoFolder, FRecorder.Availability);
  Use(cRoot);
  FRecorder.Opened([cRoot + '\B.pas']);
  Assert.IsFalse(FRecorder.Run(nil, nil));
  Assert.AreEqual('Ausgangsstand B.pas; Own x mit Kasse.dproj+Kasse.dpr; gespeichert A.pas', FCalls.Text);
end;

procedure TAtlasLocalHistoryRecorderTests.ReportingCostsTheMainThreadNothing;
const
  cFiles = 300;
  cBudgetMs = 50;
  cRuns = 5;
var
  mResult: TTestBenchmark;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  Start;
  mFiles := nil;
  SetLength(mFiles, cFiles);
  for mIndex := 0 to High(mFiles) do
  begin
    mFiles[mIndex] := Format('%s\A%d.pas', [cRoot, mIndex]);
  end;
  Write('A');
  FCalls.Close;
  mResult := TTestBenchmark.Measure(cBudgetMs, cRuns,
    procedure
    begin
      FRecorder.Opened(mFiles);
      FRecorder.Modified(mFiles);
      FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BuildOk, 'Win64 Debug'), nil);
    end);
  Assert.IsTrue(mResult.Within(cBudgetMs), mResult.Describe('300 offene Dateien und eine Marke melden', cBudgetMs));
  Assert.IsTrue(FCalls.AwaitEntered(cPatienceMs), 'die Marke hängt in der Ablage');
  Assert.DoesNotContain(FCalls.Text, 'BuildOk');
  FCalls.Open;
  Assert.Contains(Recorded, 'BuildOk');
  Assert.Contains(FCalls.Text, 'A299.pas');
end;

procedure TAtlasLocalHistoryRecorderTests.RecordsIntoTheRealStore;
var
  mFolder: TLocalHistoryFolder;
  mServices: TAtlasLocalHistoryServices;
begin
  mFolder := TLocalHistoryFolder.Create;
  try
    mFolder.Write('A.pas', 'eins', 1);
    mFolder.Minute := 1;
    mServices := Services;
    mServices.Open :=
      function(ARoot: string): IAtlasLocalHistory
      begin
        Result := mFolder.History;
      end;
    mServices.ProjectFiles := nil;
    mServices.Buffers := nil;
    mServices.Stamp := TAtlasLocalHistoryRecorder.StandardServices.Stamp;
    FRecorder := TAtlasLocalHistoryRecorder.Create(mServices);
    Use(mFolder.Root);
    FOpen := TArray<string>.Create(mFolder.PathOf('A.pas'));
    Look;
    Assert.AreEqual('', mFolder.Entries, 'nur geöffnet');
    FRecorder.Modified(FOpen);
    Settle;
    mFolder.Write('A.pas', 'zwei', 2);
    mFolder.Minute := 2;
    Look;
    Look;
    mFolder.Minute := 3;
    FRecorder.Mark(MarkOf(TAtlasLocalHistoryKind.BuildOk, 'Win64 Debug'), nil);
    FRecorder.Stop;
    Assert.AreEqual('Baseline:1(A.pas=eins) Saved:2(A.pas=zwei) BuildOk:3(A.pas=zwei)', mFolder.Entries);
  finally
    mFolder.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryRecorderTests);

end.
