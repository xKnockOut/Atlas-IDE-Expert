/// <summary>Thread, der eine Logdatei während einer Debug-Sitzung mitliest und die neuen Zeilen bereithält.</summary>
/// <remarks>
/// Lesender Thread zum Mitlesen einer Logdatei (#4002): fragt sie alle cPollMs nach neuen Zeilen (IAtlasLogTail) und
/// legt sie in eine gesperrte Liste, die der Hauptthread mit TakeLines leert. So hält ein langsames Netzlaufwerk weder
/// die IDE noch die anderen Logdateien an, und ein Lesefehler beendet nur das Mitlesen dieser Datei. Finish liest nach
/// dem Ende des Programms noch, was da ist, und beendet den Thread. StopAll bricht das Mitlesen ab und wartet auch auf
/// einen hängenden Dateizugriff nur bis zur gemeinsamen Zeitgrenze aller Threads.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogReader;

interface

uses
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.LogTail;

type
  /// <summary>Thread, der eine Logdatei abfragt und neue Zeilen sammelt.</summary>
  TAtlasIdeLogReader = class(TThread)
  public const
    /// <summary>Abstand, in dem die Datei gelesen wird.</summary>
    cPollMs = 500;
    /// <summary>So viele Zeilen warten höchstens auf den Hauptthread; die ältesten fallen weg.</summary>
    cMaxWaiting = 20000;
  private
    /// <summary>Die Datei mit ihrer Leseposition; nur im Thread benutzt.</summary>
    FTail: IAtlasLogTail;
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
    class procedure StopAll(const AReaders: TArray<TAtlasIdeLogReader>; AModule: HMODULE); static;
    /// <summary>Neue Zeilen seit dem letzten Aufruf.</summary>
    function TakeLines: TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.WorkerSlot;

{ TAtlasIdeLogReader }

constructor TAtlasIdeLogReader.Create(const ATail: IAtlasLogTail);
begin
  FTail := ATail;
  FLock := TCriticalSection.Create;
  FLines := TList<string>.Create;
  FWake := TEvent.Create(nil, False, False, '');
  inherited Create(False);
end;

destructor TAtlasIdeLogReader.Destroy;
begin
  Terminate;
  // Wartet auf das Ende des Threads; erst danach sind Liste und Sperre frei.
  inherited Destroy;
  FreeAndNil(FWake);
  FreeAndNil(FLines);
  FreeAndNil(FLock);
end;

procedure TAtlasIdeLogReader.TerminatedSet;
begin
  inherited;
  if FWake <> nil then
  begin
    FWake.SetEvent;
  end;
end;

procedure TAtlasIdeLogReader.Finish;
begin
  FFinishing := True;
  FWake.SetEvent;
end;

class procedure TAtlasIdeLogReader.StopAll(const AReaders: TArray<TAtlasIdeLogReader>; AModule: HMODULE);
var
  mSlot: TAtlasWorkerSlot;
  mReader: TAtlasIdeLogReader;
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

procedure TAtlasIdeLogReader.Append(const ALines: TArray<string>);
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

function TAtlasIdeLogReader.TakeLines: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FLines.ToArray;
    FLines.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasIdeLogReader.Read;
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

procedure TAtlasIdeLogReader.Execute;
begin
  // Ein Fehler beim Lesen wird protokolliert; das Fenster zeigt diese Datei dann nur bis dahin.
  try
    Read;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

end.
