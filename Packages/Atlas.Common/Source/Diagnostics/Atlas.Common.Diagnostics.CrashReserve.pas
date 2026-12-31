/// <summary>Vorab reservierter Puffer, damit nach einem Stapelüberlauf noch ein Absturzfall geschrieben werden kann
/// (#1355).</summary>
/// <remarks>
/// Vorher reservierter Puffer für Absturzfälle nach einem Stapelüberlauf
/// (#1355). Nach EStackOverflow ist der Stapel des abgestürzten Threads bis zur
/// Wiederherstellung der Schutzseite (TStackGuard) ungeschützt, und knapper
/// Speicher ist oft die Folge desselben Fehlers. Deshalb schreibt der Server
/// einen solchen Fall nicht auf dem erschöpften Stapel, sondern
/// - in einem Thread, der beim Start mit eigenem Stapel (cStackBytes) angelegt
///   wurde und nur darauf wartet, und
/// - nachdem er eine beim Start belegte Speicherreserve (cReserveBytes)
///   freigegeben hat; danach wird sie neu belegt.
/// Run wartet höchstens cTimeoutMs; hängt das Schreiben, kehrt der Aufrufer
/// trotzdem zurück (False). Eine Arbeit zur Zeit; weitere warten auf die
/// laufende.</remarks>
unit Atlas.Common.Diagnostics.CrashReserve;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs;

type
  TCrashReserve = class
  public const
    cStackBytes = 1024 * 1024;
    cReserveBytes = 4 * 1024 * 1024;
    cTimeoutMs = 10000;
  private type
    TWorker = class(TThread)
    private
      FOwner: TCrashReserve;
    protected
      procedure Execute; override;
    public
      /// <summary>Angehaltener Thread mit eigenem Stapel von cStackBytes für AOwner; gibt sich nicht selbst
      /// frei.</summary>
      constructor Create(AOwner: TCrashReserve);
    end;
  private
    FWorker: TWorker;
    FStart: TEvent;
    FDone: TEvent;
    FLock: TObject;
    FWork: TProc;
    FFailure: string;
    FStopping: Boolean;
    /// <summary>Übergebene und erledigte Arbeiten; weniger erledigte: Die Arbeit eines vergeblich wartenden Run
    /// läuft noch.</summary>
    FPosted: Integer;
    FFinished: Integer;
    FReserve: TBytes;
  public
    /// <summary>Belegt die Speicherreserve und startet den reservierten Thread.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Führt AWork im reservierten Thread aus und wartet höchstens cTimeoutMs. False, wenn die Zeit
    /// ablief oder AWork mit einer Ausnahme endete (AFailure: Klasse und Meldung).</summary>
    function Run(const AWork: TProc; out AFailure: string): Boolean;
  end;

implementation

uses
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCrashReserveText = (ThePreviousCaseIsStill, TimeLimitOfMsExceeded);

const
  cTexts: array[TCrashReserveText] of TAtlasText = (
    (De: 'Der vorige Fall wird noch geschrieben'; En: 'The previous case is still being written'),
    (De: 'Zeitlimit von %d ms beim Schreiben überschritten'; En: 'Time limit of %d ms exceeded while writing'));

{$SCOPEDENUMS OFF}

const
  cForever = Cardinal($FFFFFFFF);

{ TCrashReserve.TWorker }

constructor TCrashReserve.TWorker.Create(AOwner: TCrashReserve);
begin
  inherited Create(True, cStackBytes);
  FreeOnTerminate := False;
  FOwner := AOwner;
end;

procedure TCrashReserve.TWorker.Execute;
var
  mWork: TProc;
begin
  try
    while True do
    begin
      FOwner.FStart.WaitFor(cForever);
      if FOwner.FStopping then
      begin
        Exit;
      end;
      mWork := FOwner.FWork;
      FOwner.FFailure := '';
      // Erst die Reserve abgeben, damit das Schreiben auch bei knappem Speicher Platz findet.
      FOwner.FReserve := nil;
      try
        if Assigned(mWork) then
        begin
          mWork();
        end;
      except
        on E: Exception do
          FOwner.FFailure := E.ClassName + ': ' + E.Message;
      end;
      mWork := nil;
      try
        SetLength(FOwner.FReserve, cReserveBytes);
      except
        // Kein Speicher für die neue Reserve: Der nächste Fall schreibt ohne.
        on EOutOfMemory do
          FOwner.FReserve := nil;
      end;
      FOwner.FDone.SetEvent;
      // Erst nach dem Signal: Ein Run nach einem abgelaufenen Warten setzt das alte Signal zurück (Run).
      AtomicIncrement(FOwner.FFinished);
    end;
  except
    on E: Exception do
    begin
      // Absturzvorsorge darf nie werfen; der Fehler steht wie bei der Arbeit in FFailure.
      FOwner.FFailure := E.ClassName + ': ' + E.Message;
    end;
  end;
end;

{ TCrashReserve }

constructor TCrashReserve.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FStart := TEvent.Create(nil, False, False, '');
  FDone := TEvent.Create(nil, False, False, '');
  SetLength(FReserve, cReserveBytes);
  FWorker := TWorker.Create(Self);
  FWorker.Start;
end;

destructor TCrashReserve.Destroy;
begin
  // Wirft der Konstruktor (SetLength der Reserve, Thread anlegen), fehlt der Arbeiter.
  if FWorker <> nil then
  begin
    System.TMonitor.Enter(FLock);
    try
      FStopping := True;
      FStart.SetEvent;
    finally
      System.TMonitor.Exit(FLock);
    end;
    FWorker.WaitFor;
    FWorker.Free;
  end;
  FDone.Free;
  FStart.Free;
  FLock.Free;
  FWork := nil;
  inherited;
end;

function TCrashReserve.Run(const AWork: TProc; out AFailure: string): Boolean;
begin
  AFailure := '';
  System.TMonitor.Enter(FLock);
  try
    if FStopping then
    begin
      Exit(False);
    end;
    if FFinished < FPosted then
    begin
      AFailure := cTexts[TCrashReserveText.ThePreviousCaseIsStill].Text;
      Exit(False);
    end;
    FWork := AWork;
    Inc(FPosted);
    FDone.ResetEvent;
    FStart.SetEvent;
    Result := FDone.WaitFor(cTimeoutMs) = wrSignaled;
    if Result then
    begin
      // Der Arbeiter zählt FFinished erst nach dem Signal hoch; sonst hielte ein sofort folgender Run den Fall
      // noch für laufend.
      while AtomicCmpExchange(FFinished, 0, 0) < FPosted do
      begin
        TThread.Yield;
      end;
      AFailure := FFailure;
      Result := AFailure = '';
      FWork := nil;
    end
    else
    begin
      AFailure := cTexts[TCrashReserveText.TimeLimitOfMsExceeded].Fmt([cTimeoutMs]);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Diagnostics.CrashReserve', cTexts);

end.
