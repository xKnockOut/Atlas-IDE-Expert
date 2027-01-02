/// <summary>Threads, die Logdateien während einer Debug-Sitzung mitlesen und die neuen Zeilen bereithalten.</summary>
/// <remarks>
/// TAtlasLogReader ist der lesende Thread zum Mitlesen einer Logdatei (#4002): fragt sie alle cPollMs nach neuen Zeilen
/// (IAtlasLogTail) und legt sie in eine gesperrte Liste, die der Hauptthread mit TakeLines leert. So hält ein langsames
/// Netzlaufwerk weder die IDE noch die anderen Logdateien an, und ein Lesefehler beendet nur das Mitlesen dieser Datei.
/// Finish liest nach dem Ende des Programms noch, was da ist, und beendet den Thread. StopAll bricht das Mitlesen ab
/// und wartet auch auf einen hängenden Dateizugriff nur bis zur gemeinsamen Zeitgrenze aller Threads. TAtlasLogReaders
/// hält alle lesenden Threads für das Hosting (IAtlasLogReaders).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LogReader;

interface

uses
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.LogTail;

type
  /// <summary>Thread, der eine Logdatei abfragt und neue Zeilen sammelt.</summary>
  TAtlasLogReader = class(TThread)
  public const
    /// <summary>Abstand, in dem die Datei gelesen wird.</summary>
    cPollMs = 500;
    /// <summary>So viele Zeilen warten höchstens auf den Hauptthread; die ältesten fallen weg.</summary>
    cMaxWaiting = 20000;
  private
    /// <summary>Die Datei mit ihrer Leseposition; nur im Thread benutzt.</summary>
    FTail: IAtlasLogTail;
    /// <summary>Voller Pfad der Datei, für den Hauptthread.</summary>
    FFileName: string;
    /// <summary>Schützt FLines.</summary>
    FLock: TCriticalSection;
    /// <summary>Gelesene Zeilen, noch nicht abgeholt.</summary>
    FLines: TList<string>;
    /// <summary>Weckt den Thread vor dem nächsten Abfragen.</summary>
    FWake: TEvent;
    /// <summary>Noch einmal bis zum Ende lesen, dann aufhören.</summary>
    FFinishing: Boolean;
    /// <summary>Legt ALines für den Hauptthread bereit; leere Zeilen zählen nicht.</summary>
    procedure Append(const ALines: TArray<string>);
    /// <summary>Liest bis zum Finish bzw. Terminate.</summary>
    procedure Read;
  protected
    /// <summary>Fragt die Datei ab, bis Finish oder Terminate kommt oder das Lesen scheitert.</summary>
    procedure Execute; override;
    /// <summary>Weckt den Thread, damit er sofort endet.</summary>
    procedure TerminatedSet; override;
  public
    /// <summary>Liest ATail ab ihrem jetzigen Ende mit.</summary>
    constructor Create(const ATail: IAtlasLogTail);
    /// <summary>Bricht das Lesen ab und wartet auf den Thread, solange sein Dateizugriff dauert. Laufende Threads
    /// deshalb über StopAll freigeben.</summary>
    destructor Destroy; override;
    /// <summary>Das Programm ist beendet: den Rest lesen, dann endet der Thread (Finished).</summary>
    procedure Finish;
    /// <summary>Bricht das Lesen aller AReaders ab und gibt sie frei, zusammen höchstens TAtlasShutdown.cStopMs. Hängt
    /// ein Dateizugriff länger (Netzlaufwerk ohne Verbindung), geht sein Thread an TAtlasOverdueThreads, zum Package
    /// AModule seines Codes.</summary>
    class procedure StopAll(const AReaders: TArray<TAtlasLogReader>; AModule: HMODULE); static;
    /// <summary>Neue Zeilen seit dem letzten Aufruf.</summary>
    function TakeLines: TArray<string>;
    /// <summary>Liest der Thread AFileName noch mit? Nach Finish und nach einem Lesefehler nicht mehr.</summary>
    function Follows(const AFileName: string): Boolean;
    /// <summary>Voller Pfad der Datei.</summary>
    property FileName: string read FFileName;
  end;

  /// <summary>Lesende Threads: je Datei einer, auch solche, die nur noch ihren Rest lesen. Die Freigabe ohne StopAll
  /// wartet auf jeden Thread.</summary>
  TAtlasLogReaders = class(TInterfacedObject, IAtlasLogReaders)
  private
    FReaders: TObjectList<TAtlasLogReader>;
  public
    /// <summary>Legt die leere Liste an.</summary>
    constructor Create;
    /// <summary>Beendet die Threads, die noch lesen, und wartet auf sie.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Add(const ATail: IAtlasLogTail);
    /// <inheritdoc/>
    function Follows(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure KeepOnly(const AFileNames: TArray<string>);
    /// <inheritdoc/>
    procedure Finish;
    /// <inheritdoc/>
    function TakeLines: TArray<string>;
    /// <inheritdoc/>
    function Busy: Boolean;
    /// <inheritdoc/>
    procedure StopAll(AModule: HMODULE);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.WorkerSlot;

{ TAtlasLogReader }

constructor TAtlasLogReader.Create(const ATail: IAtlasLogTail);
begin
  FTail := ATail;
  FFileName := ATail.FileName;
  FLock := TCriticalSection.Create;
  FLines := TList<string>.Create;
  FWake := TEvent.Create(nil, False, False, '');
  inherited Create(False);
end;

destructor TAtlasLogReader.Destroy;
begin
  Terminate;
  // Wartet auf das Ende des Threads; erst danach sind Liste und Sperre frei.
  inherited Destroy;
  FreeAndNil(FWake);
  FreeAndNil(FLines);
  FreeAndNil(FLock);
end;

procedure TAtlasLogReader.TerminatedSet;
begin
  inherited;
  if FWake <> nil then
  begin
    FWake.SetEvent;
  end;
end;

function TAtlasLogReader.Follows(const AFileName: string): Boolean;
begin
  Result := not FFinishing and not Finished and TPathKeys.Same(FFileName, AFileName);
end;

procedure TAtlasLogReader.Finish;
begin
  FFinishing := True;
  FWake.SetEvent;
end;

class procedure TAtlasLogReader.StopAll(const AReaders: TArray<TAtlasLogReader>; AModule: HMODULE);
var
  mSlot: TAtlasWorkerSlot;
  mReader: TAtlasLogReader;
begin
  mSlot := TAtlasWorkerSlot.Create(AModule);
  try
    for mReader in AReaders do
    begin
      mReader.Terminate;
      mSlot.Keep(mReader);
    end;
    // Terminate unterbricht keinen laufenden Dateizugriff: Wer nach der Zeitgrenze noch liest, wird später frei.
    mSlot.Stop(TAtlasShutdown.cStopMs);
  finally
    mSlot.Free;
  end;
end;

procedure TAtlasLogReader.Append(const ALines: TArray<string>);
var
  mLine: string;
begin
  FLock.Enter;
  try
    for mLine in ALines do
    begin
      if Trim(mLine) <> '' then
      begin
        FLines.Add(mLine);
      end;
    end;
    if FLines.Count > cMaxWaiting then
    begin
      FLines.DeleteRange(0, FLines.Count - cMaxWaiting);
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasLogReader.TakeLines: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FLines.ToArray;
    FLines.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasLogReader.Read;
var
  mLines: TArray<string>;
  mLast, mMore: Boolean;
begin
  FTail.Start;
  mLast := False;
  while not Terminated and not mLast do
  begin
    // Vor dem Lesen gemerkt: Was bis zum Ende des Programms geschrieben wurde, kommt so noch mit.
    mLast := FFinishing;
    if mLast then
    begin
      FTail.ReadAnyway;
    end;
    // Bis die Datei zu Ende gelesen ist.
    repeat
      mMore := FTail.Poll(mLines);
      Append(mLines);
    until Terminated or not mMore;
    if not mLast then
    begin
      FWake.WaitFor(cPollMs);
    end;
  end;
  Append(FTail.Flush);
end;

procedure TAtlasLogReader.Execute;
begin
  // Ein Fehler beim Lesen wird protokolliert; das Fenster zeigt diese Datei dann nur bis dahin.
  try
    Read;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

{ TAtlasLogReaders }

constructor TAtlasLogReaders.Create;
begin
  inherited Create;
  FReaders := TObjectList<TAtlasLogReader>.Create(True);
end;

destructor TAtlasLogReaders.Destroy;
begin
  FReaders.Free;
  inherited Destroy;
end;

procedure TAtlasLogReaders.Add(const ATail: IAtlasLogTail);
begin
  FReaders.Add(TAtlasLogReader.Create(ATail));
end;

function TAtlasLogReaders.Follows(const AFileName: string): Boolean;
var
  mReader: TAtlasLogReader;
begin
  Result := False;
  for mReader in FReaders do
  begin
    Result := Result or mReader.Follows(AFileName);
  end;
end;

procedure TAtlasLogReaders.KeepOnly(const AFileNames: TArray<string>);
var
  mReader: TAtlasLogReader;
begin
  for mReader in FReaders do
  begin
    if not MatchText(mReader.FileName, AFileNames) then
    begin
      mReader.Finish;
    end;
  end;
end;

procedure TAtlasLogReaders.Finish;
var
  mReader: TAtlasLogReader;
begin
  for mReader in FReaders do
  begin
    mReader.Finish;
  end;
end;

function TAtlasLogReaders.TakeLines: TArray<string>;
var
  mIndex: Integer;
  mEnded: Boolean;
begin
  Result := nil;
  mIndex := 0;
  while mIndex < FReaders.Count do
  begin
    // Vor dem Abholen gefragt: Ist der Thread zu Ende, kommt nach diesen Zeilen nichts mehr.
    mEnded := FReaders[mIndex].Finished;
    Result := Result + FReaders[mIndex].TakeLines;
    if mEnded then
    begin
      FReaders.Delete(mIndex);
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

function TAtlasLogReaders.Busy: Boolean;
begin
  Result := FReaders.Count > 0;
end;

procedure TAtlasLogReaders.StopAll(AModule: HMODULE);
var
  mReaders: TArray<TAtlasLogReader>;
begin
  // Ab hier gibt StopAll die Threads frei, auch einen, dessen Dateizugriff noch hängt.
  mReaders := FReaders.ToArray;
  FReaders.OwnsObjects := False;
  FReaders.Clear;
  FReaders.OwnsObjects := True;
  TAtlasLogReader.StopAll(mReaders, AModule);
end;

end.
