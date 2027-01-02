/// <summary>Laufzeit zwischen Haltepunkten ohne IDE: Messungen je Halt und Text am Zeilenende.</summary>
/// <remarks>
/// Laufzeit zwischen Haltepunkten (#579) ohne IDE: Die Phasen der Debug-Sitzung messen, wie lange der Prozess vor
/// einem Halt lief (TAtlasDebugPhases.RunTimeBeforeStop, angehaltene Zeit zählt nicht). TAtlasElapsed nimmt je
/// gemeldeten Halt diese Zeit mit dem Ort des Halts an, merkt die letzten Messungen mit Start- und Zielzeile und
/// entscheidet, ob am Zeilenende „+124 ms“ steht: an einem Haltepunkt immer, bei Schritten und Pausen erst ab der
/// Schwelle (1 ms). Zeilen ab 0. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Elapsed;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Elapsed;

type
  TAtlasElapsed = class(TInterfacedObject, IAtlasElapsed)
  public const
    /// <summary>So viele Messungen bleiben im Verlauf.</summary>
    cMaxEntries = 20;
    /// <summary>Schwelle für Schritte und Pausen in Mikrosekunden (1 ms).</summary>
    cStepThresholdMicros = 1000;
  private
    FEntries: TArray<TAtlasElapsedEntry>;
    /// <summary>Gab es in dieser Sitzung schon einen Halt? FLastFile ist auch nach einem Halt ohne Quelltext
    /// leer.</summary>
    FStopped: Boolean;
    FLastFile: string;
    FLastLine: Integer;
    FShown: Boolean;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Add(AMicros: Int64; const AFile: string; ALine: Integer; AAtBreakpoint: Boolean): Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    function LineText(const AFile: string; ALine: Integer): string;
    /// <inheritdoc/>
    function Entries: TArray<TAtlasElapsedEntry>;
    /// <inheritdoc/>
    function Count: Integer;
    /// <summary>Wird die Messung angezeigt? Am Haltepunkt immer, sonst ab cStepThresholdMicros.</summary>
    class function Shown(AMicros: Int64; AAtBreakpoint: Boolean): Boolean; static;
    /// <summary>„+124 ms“, „+&lt;1 ms“, „+12 s“, „+2 min 5 s“.</summary>
    class function Format(AMicros: Int64): string; static;
    /// <summary>Zeile im Verlauf: „+124 ms  Unit1.pas 117 → 123“, über Dateien „Unit1.pas 117 → Unit2.pas 40“,
    /// ohne Start „→ Unit1.pas 12“ (Zeilen ab 1); ANoSource steht für einen Halt ohne Quelltext.</summary>
    class function HistoryLine(const AEntry: TAtlasElapsedEntry; const ANoSource: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

const
  cMicrosPerMs = 1000;
  cMsPerSecond = 1000;
  cSecondsPerMinute = 60;
  /// <summary>Ab dieser Laufzeit in Millisekunden ganze Sekunden statt Millisekunden.</summary>
  cSecondsFromMs = 10000;

{ TAtlasElapsed }

constructor TAtlasElapsed.Create;
begin
  inherited Create;
  Clear;
end;

procedure TAtlasElapsed.Clear;
begin
  FEntries := nil;
  FStopped := False;
  FLastFile := '';
  FLastLine := -1;
  FShown := False;
end;

function TAtlasElapsed.Add(AMicros: Int64; const AFile: string; ALine: Integer; AAtBreakpoint: Boolean): Boolean;
var
  mEntry: TAtlasElapsedEntry;
begin
  mEntry := Default(TAtlasElapsedEntry);
  if AMicros > 0 then
  begin
    mEntry.Micros := AMicros;
  end;
  mEntry.FromStop := FStopped;
  mEntry.FromFile := FLastFile;
  mEntry.FromLine := FLastLine;
  mEntry.ToFile := AFile;
  mEntry.ToLine := ALine;
  mEntry.AtBreakpoint := AAtBreakpoint;
  // Jüngste zuerst; höchstens cMaxEntries.
  Insert(mEntry, FEntries, 0);
  if Length(FEntries) > cMaxEntries then
  begin
    SetLength(FEntries, cMaxEntries);
  end;
  FStopped := True;
  FLastFile := AFile;
  FLastLine := ALine;
  FShown := (AFile <> '') and (ALine >= 0) and Shown(mEntry.Micros, AAtBreakpoint);
  Result := FShown;
end;

procedure TAtlasElapsed.Hide;
begin
  FShown := False;
end;

function TAtlasElapsed.LineText(const AFile: string; ALine: Integer): string;
begin
  Result := '';
  if FShown and (Length(FEntries) > 0) and (FEntries[0].ToLine = ALine) and
    TPathKeys.Same(FEntries[0].ToFile, AFile) then
  begin
    Result := Format(FEntries[0].Micros);
  end;
end;

function TAtlasElapsed.Entries: TArray<TAtlasElapsedEntry>;
begin
  Result := Copy(FEntries);
end;

function TAtlasElapsed.Count: Integer;
begin
  Result := Length(FEntries);
end;

class function TAtlasElapsed.Shown(AMicros: Int64; AAtBreakpoint: Boolean): Boolean;
begin
  Result := AAtBreakpoint or (AMicros >= cStepThresholdMicros);
end;

class function TAtlasElapsed.Format(AMicros: Int64): string;
var
  mMs, mSeconds: Int64;
begin
  mMs := AMicros div cMicrosPerMs;
  if mMs < 1 then
  begin
    Exit('+<1 ms');
  end;
  if mMs < cSecondsFromMs then
  begin
    Exit('+' + IntToStr(mMs) + ' ms');
  end;
  mSeconds := mMs div cMsPerSecond;
  if mSeconds < cSecondsPerMinute then
  begin
    Exit('+' + IntToStr(mSeconds) + ' s');
  end;
  Result := '+' + IntToStr(mSeconds div cSecondsPerMinute) + ' min ' + IntToStr(mSeconds mod cSecondsPerMinute) +
    ' s';
end;

class function TAtlasElapsed.HistoryLine(const AEntry: TAtlasElapsedEntry; const ANoSource: string): string;
var
  mFrom, mTarget: string;
begin
  mTarget := ANoSource;
  if AEntry.ToFile <> '' then
  begin
    mTarget := IntToStr(AEntry.ToLine + 1);
    if (AEntry.FromFile = '') or not TPathKeys.Same(AEntry.FromFile, AEntry.ToFile) then
    begin
      mTarget := ExtractFileName(AEntry.ToFile) + ' ' + mTarget;
    end;
  end;
  mFrom := '';
  if AEntry.FromFile <> '' then
  begin
    mFrom := ExtractFileName(AEntry.FromFile) + ' ' + IntToStr(AEntry.FromLine + 1) + ' ';
  end
  else if AEntry.FromStop then
  begin
    mFrom := ANoSource + ' ';
  end;
  Result := Format(AEntry.Micros) + '  ' + mFrom + '→ ' + mTarget;
end;

end.
