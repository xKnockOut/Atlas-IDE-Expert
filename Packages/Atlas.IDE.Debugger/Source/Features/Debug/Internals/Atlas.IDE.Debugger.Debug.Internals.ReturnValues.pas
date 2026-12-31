/// <summary>Rückgabewerte nach dem Verlassen eigener Funktionen ohne IDE: betroffene Funktionen und Verlauf.</summary>
/// <remarks>
/// Rückgabewerte nach dem Verlassen eigener Funktionen (#844) ohne IDE:
/// - Betroffene Funktionen einer Zeile: aus der Antwort von atlas.server.stepTargets (Aufrufe mit den begin-Zeilen
///   ihrer Rümpfe). Je Ziel in eigenem Code (Rückruf) die Routine, deren Anweisungsteil die begin-Zeile enthält, auch
///   lokale Routinen (TAtlasMethodToggle zählt sie zur umgebenden; einzeln nennt sie TAtlasCodeBlocks.Routines).
///   Nur Funktionen und Operatoren (Kopf mit function bzw. operator), keine Prozeduren, Konstruktoren und
///   Destruktoren. Beobachtet wird das abschließende end des Anweisungsteils, je Datei und Zeile einmal, in
///   Aufrufreihenfolge.
/// - Anzeige: die Ergebnisse eines Schritts am Ende der Aufrufzeile, „→ BerechneNetto = 109,16“, mehrere in der
///   Reihenfolge, in der die Funktionen zurückkehrten.
/// - Verlauf „Zuletzt zurückgegeben“: die letzten 20 mit Funktion, Ergebnis, verlassener end-Zeile und Zeitpunkt.
/// Zeilen ab 0. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ReturnValues;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues;

type
  /// <summary>Verlauf und Anzeige der Rückgabewerte; die Klassenfunktionen ermitteln die beobachteten
  /// Funktionen.</summary>
  TAtlasReturnValues = class(TInterfacedObject, IAtlasReturnValues)
  public const
    /// <summary>So viele Ergebnisse bleiben im Verlauf.</summary>
    cMaxEntries = 20;
    /// <summary>Trenner zwischen mehreren Ergebnissen am Zeilenende.</summary>
    cSeparator = '   ';
  private
    FEntries: TArray<TAtlasReturnEntry>;
    FShown: TArray<TAtlasReturnEntry>;
    FFileName: string;
    FLine: Integer;
    FVisible: Boolean;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    procedure BeginStep;
    /// <inheritdoc/>
    procedure Add(const AWatch: TAtlasReturnWatch; const AValue: string; ATime: TDateTime);
    /// <inheritdoc/>
    function Show(const AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    function LineText(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function Shown(out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Entries: TArray<TAtlasReturnEntry>;
    /// <summary>„→ BerechneNetto = 109,16“.</summary>
    class function Note(const AEntry: TAtlasReturnEntry): string; static;
    /// <summary>Zeile im Verlauf: „BerechneNetto = 109,16   Preise.pas 42   14:03:12“ (Zeile ab 1).</summary>
    class function HistoryLine(const AEntry: TAtlasReturnEntry): string; static;
    /// <summary>Funktion, deren Anweisungsteil (begin bis end) ALine (ab 0) in AText enthält, auch eine lokale;
    /// False außerhalb jeder Funktion und in Prozeduren.</summary>
    class function FunctionAt(const AText, AFileName: string; ALine: Integer; out AWatch: TAtlasReturnWatch): Boolean;
      static;
    /// <summary>Beobachtete Funktionen der Aufrufe in AAnswer: Ziele im eigenen Code (AOwnFile), deren Rumpf eine
    /// Funktion ist; Text über ASource. Je Datei und end-Zeile einmal, in Aufrufreihenfolge.</summary>
    class function Watches(const AAnswer: TAtlasStepAnswer; const ASource: TAtlasReturnSource;
      const AOwnFile: TAtlasReturnOwnFile): TArray<TAtlasReturnWatch>; static;
  end;

implementation

uses
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.CodeBlocks;

{ TAtlasReturnValues }

constructor TAtlasReturnValues.Create;
begin
  inherited Create;
  Clear;
end;

procedure TAtlasReturnValues.Clear;
begin
  FEntries := nil;
  BeginStep;
end;

procedure TAtlasReturnValues.BeginStep;
begin
  FShown := nil;
  FFileName := '';
  FLine := -1;
  FVisible := False;
end;

procedure TAtlasReturnValues.Add(const AWatch: TAtlasReturnWatch; const AValue: string; ATime: TDateTime);
var
  mEntry: TAtlasReturnEntry;
begin
  mEntry := Default(TAtlasReturnEntry);
  mEntry.Name := AWatch.Name;
  mEntry.Value := AValue;
  mEntry.FileName := AWatch.FileName;
  mEntry.EndLine := AWatch.EndLine;
  mEntry.Time := ATime;
  SetLength(FShown, Length(FShown) + 1);
  FShown[High(FShown)] := mEntry;
  // Jüngstes zuerst; höchstens cMaxEntries.
  Insert(mEntry, FEntries, 0);
  if Length(FEntries) > cMaxEntries then
  begin
    SetLength(FEntries, cMaxEntries);
  end;
end;

function TAtlasReturnValues.Show(const AFileName: string; ALine: Integer): Boolean;
begin
  FFileName := AFileName;
  FLine := ALine;
  FVisible := (Length(FShown) > 0) and (AFileName <> '') and (ALine >= 0);
  Result := FVisible;
end;

procedure TAtlasReturnValues.Hide;
begin
  FVisible := False;
end;

function TAtlasReturnValues.LineText(const AFileName: string; ALine: Integer): string;
var
  mEntry: TAtlasReturnEntry;
begin
  Result := '';
  if not FVisible or (ALine <> FLine) or not TPathKeys.Same(AFileName, FFileName) then
  begin
    Exit;
  end;
  for mEntry in FShown do
  begin
    if Result <> '' then
    begin
      Result := Result + cSeparator;
    end;
    Result := Result + Note(mEntry);
  end;
end;

function TAtlasReturnValues.Shown(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := FFileName;
  ALine := FLine;
  Result := FVisible;
end;

function TAtlasReturnValues.Entries: TArray<TAtlasReturnEntry>;
begin
  Result := Copy(FEntries);
end;

class function TAtlasReturnValues.Note(const AEntry: TAtlasReturnEntry): string;
begin
  Result := '→ ' + AEntry.Name + ' = ' + AEntry.Value;
end;

class function TAtlasReturnValues.HistoryLine(const AEntry: TAtlasReturnEntry): string;
begin
  Result := AEntry.Name + ' = ' + AEntry.Value + cSeparator + ExtractFileName(AEntry.FileName) + ' ' +
    IntToStr(AEntry.EndLine + 1) + cSeparator + FormatDateTime('hh:nn:ss', AEntry.Time,
    TFormatSettings.Invariant);
end;

class function TAtlasReturnValues.FunctionAt(const AText, AFileName: string; ALine: Integer;
  out AWatch: TAtlasReturnWatch): Boolean;
var
  mPlace: TAtlasMethodPlace;
  mRoutine: TAtlasCodeRoutine;
begin
  AWatch := Default(TAtlasReturnWatch);
  AWatch.EndLine := -1;
  Result := False;
  if not TAtlasMethodToggle.BodyAt(TAtlasMethodToggle.Places(AText), ALine, mPlace) then
  begin
    Exit;
  end;
  for mRoutine in TAtlasCodeBlocks.Routines(AText.Split([#13#10, #10]), mPlace) do
  begin
    if (ALine >= mRoutine.BeginLine) and (ALine <= mRoutine.EndLine) then
    begin
      Result := mRoutine.IsFunction;
      if Result then
      begin
        AWatch.Name := mRoutine.Name;
        AWatch.FileName := AFileName;
        AWatch.EndLine := mRoutine.EndLine;
      end;
      Exit;
    end;
  end;
end;

/// <summary>Steht AWatch unter den ersten ACount von AWatches (gleiche Datei und end-Zeile)?</summary>
function Contains(const AWatches: TArray<TAtlasReturnWatch>; ACount: Integer; const AWatch: TAtlasReturnWatch): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to ACount - 1 do
  begin
    if (AWatches[mIndex].EndLine = AWatch.EndLine) and TPathKeys.Same(AWatches[mIndex].FileName, AWatch.FileName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Beobachtete Funktion zum Ziel ATarget; False außerhalb des eigenen Codes, ohne Text oder ohne Funktion.
/// </summary>
function WatchOf(const ATarget: TAtlasStepTarget; const ASource: TAtlasReturnSource;
  const AOwnFile: TAtlasReturnOwnFile; out AWatch: TAtlasReturnWatch): Boolean;
var
  mText: string;
begin
  AWatch := Default(TAtlasReturnWatch);
  Result := Assigned(AOwnFile) and AOwnFile(ATarget.FileName) and Assigned(ASource) and
    ASource(ATarget.FileName, mText) and TAtlasReturnValues.FunctionAt(mText, ATarget.FileName, ATarget.Line, AWatch);
end;

class function TAtlasReturnValues.Watches(const AAnswer: TAtlasStepAnswer; const ASource: TAtlasReturnSource;
  const AOwnFile: TAtlasReturnOwnFile): TArray<TAtlasReturnWatch>;
var
  mCall: TAtlasStepCall;
  mTarget: TAtlasStepTarget;
  mWatch: TAtlasReturnWatch;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mCall in AAnswer.Calls do
  begin
    Inc(mCount, Length(mCall.Targets));
  end;
  SetLength(Result, mCount);
  mCount := 0;
  for mCall in AAnswer.Calls do
  begin
    for mTarget in mCall.Targets do
    begin
      if WatchOf(mTarget, ASource, AOwnFile, mWatch) and not Contains(Result, mCount, mWatch) then
      begin
        Result[mCount] := mWatch;
        Inc(mCount);
      end;
    end;
  end;
  SetLength(Result, mCount);
end;

end.
