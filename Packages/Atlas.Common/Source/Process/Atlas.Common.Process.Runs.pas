/// <summary>Gemeinsame Teile der Prozessläufer für den Compiler unter Windows und Linux: laufende Prozesse für Cancel,
/// Ausgabe zeilenweise.</summary>
/// <remarks>
/// Gemeinsame Teile der Prozessläufer unter Windows und Linux (IProcessRunner):
/// laufende Prozesse für Cancel verfolgen und die Ausgabe zeilenweise weiterreichen.
/// Was einen Prozess startet, liest und beendet, bleibt beim Läufer der Plattform.</remarks>
unit Atlas.Common.Process.Runs;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Process.Contract;

type
  /// <summary>Beendet einen laufenden Prozess (Handle bzw. Objekt der Plattform).</summary>
  TProcessStop<T> = reference to procedure(const AProcess: T);

  /// <summary>Laufende Prozesse eines Läufers; threadsicher. Cancel beendet alle (mehrere Run gleichzeitig, z. B.
  /// Compilerlauf und git status).</summary>
  TProcessList<T> = class
  private
    FLock: TObject;
    FRunning: TList<T>;
    FCancelled: Boolean;
  public
    /// <summary>Leere Liste laufender Prozesse, nicht abgebrochen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Merkt sich AProcess für Cancel; False, wenn Cancel schon lief (der Aufrufer beendet den Prozess
    /// dann selbst).</summary>
    function Track(const AProcess: T): Boolean;
    /// <summary>Nimmt einen beendeten Prozess aus der Liste (threadsicher); ein unbekannter Prozess ist kein
    /// Fehler.</summary>
    procedure Untrack(const AProcess: T);
    /// <summary>True, wenn seit dem Anlegen abgebrochen wurde (threadsicher).</summary>
    function WasCancelled: Boolean;
    /// <summary>Merkt den Abbruch und ruft AStop für jeden laufenden Prozess, unter der Sperre: Run entfernt einen
    /// Prozess erst (Untrack), bevor es ihn freigibt.</summary>
    procedure Cancel(const AStop: TProcessStop<T>);
  end;

  TProcessOutputLines = record
  public
    /// <summary>Zeile ABytes[AFrom .. AFrom + ACount - 1] in AEncoding, ohne #13 am Ende, an AOnLine. AFallback: gilt
    /// statt AEncoding, wenn die Zeile kein gültiges UTF-8 ist (Codepage der Konsole); nil = keine.</summary>
    class procedure Emit(const ABytes: TBytes; AFrom, ACount: Integer; AEncoding: TEncoding;
      const AOnLine: TProcessLineEvent; AFallback: TEncoding = nil); static;
    /// <summary>Alle vollständigen Zeilen aus APending ausgeben; der angefangene Rest bleibt in APending. AFallback wie
    /// bei Emit.</summary>
    class procedure EmitComplete(var APending: TBytes; AEncoding: TEncoding;
      const AOnLine: TProcessLineEvent; AFallback: TEncoding = nil); static;
  end;

implementation

uses
  Atlas.Text.Encoding;

{ TProcessList<T> }

constructor TProcessList<T>.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FRunning := TList<T>.Create;
end;

destructor TProcessList<T>.Destroy;
begin
  FRunning.Free;
  FLock.Free;
  inherited;
end;

function TProcessList<T>.Track(const AProcess: T): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := not FCancelled;
    if Result then
    begin
      FRunning.Add(AProcess);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProcessList<T>.Untrack(const AProcess: T);
begin
  TMonitor.Enter(FLock);
  try
    FRunning.Remove(AProcess);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TProcessList<T>.WasCancelled: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FCancelled;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProcessList<T>.Cancel(const AStop: TProcessStop<T>);
var
  mProcess: T;
begin
  TMonitor.Enter(FLock);
  try
    FCancelled := True;
    for mProcess in FRunning do
    begin
      AStop(mProcess);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

{ TProcessOutputLines }

/// <summary>Text der ACount Bytes ab AFrom in AEncoding; passen sie nicht dazu, im ANSI-Zeichensatz des Systems. So
/// schreibt die RTL ihre Meldung beim Absturz auch in einem Programm, dessen Ausgabe sonst UTF-8 ist. AFallback wie bei
/// TProcessOutputLines.Emit.</summary>
function TextOf(const ABytes: TBytes; AFrom, ACount: Integer; AEncoding, AFallback: TEncoding): string;
var
  mEncoding: TEncoding;
begin
  mEncoding := AEncoding;
  if (AFallback <> nil) and not TTextEncodingProbe.IsValidUtf8(Copy(ABytes, AFrom, ACount), 0) then
  begin
    mEncoding := AFallback;
  end;
  try
    Result := mEncoding.GetString(ABytes, AFrom, ACount);
  except
    on EEncodingError do
      Result := TEncoding.ANSI.GetString(ABytes, AFrom, ACount);
  end;
end;

class procedure TProcessOutputLines.Emit(const ABytes: TBytes; AFrom, ACount: Integer; AEncoding: TEncoding;
  const AOnLine: TProcessLineEvent; AFallback: TEncoding);
var
  mLine: string;
begin
  mLine := TextOf(ABytes, AFrom, ACount, AEncoding, AFallback);
  if (mLine <> '') and (mLine[Length(mLine)] = #13) then
  begin
    SetLength(mLine, Length(mLine) - 1);
  end;
  if Assigned(AOnLine) then
  begin
    AOnLine(mLine);
  end;
end;

class procedure TProcessOutputLines.EmitComplete(var APending: TBytes; AEncoding: TEncoding;
  const AOnLine: TProcessLineEvent; AFallback: TEncoding);
var
  mStart, mLineEnd: Integer;
begin
  mStart := 0;
  for mLineEnd := 0 to High(APending) do
  begin
    if APending[mLineEnd] = 10 then
    begin
      Emit(APending, mStart, mLineEnd - mStart, AEncoding, AOnLine, AFallback);
      mStart := mLineEnd + 1;
    end;
  end;
  APending := Copy(APending, mStart, MaxInt);
end;

end.
