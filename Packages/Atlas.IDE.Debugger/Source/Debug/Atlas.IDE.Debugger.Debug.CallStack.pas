/// <summary>Was Atlas aus dem Aufrufstapel eines angehaltenen Threads ableitet, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Was Atlas aus dem Aufrufstapel eines angehaltenen Threads ableitet (#517), ohne VCL und Open Tools API. Die Rahmen
/// (TAtlasDebugFrame) liegen in Atlas.IDE.Debugger.Debug.Contract.CallStack:
///   - FirstWithSource: der oberste Rahmen mit Datei und Zeile (Ort einer Exception im Verlauf).
///   - RoutineOf: Name der Routine aus der Kopfzeile der IDE
///     („Unit1.TForm1.Button1Click(Self=$02A3F2C0)“ → „Unit1.TForm1.Button1Click“).</remarks>
unit Atlas.IDE.Debugger.Debug.CallStack;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  TAtlasDebugCallStack = record
  public const
    /// <summary>Höchstens so viele Rahmen liest die IDE-Schicht.</summary>
    cMaxFrames = cAtlasDebugMaxFrames;
  public
    /// <summary>Index des obersten Rahmens mit Quelltext; -1 ohne.</summary>
    class function FirstWithSource(const AFrames: TAtlasDebugFrames): Integer; static;
    /// <summary>Routine aus einer Kopfzeile der IDE (siehe Kopf).</summary>
    class function RoutineOf(const AHeader: string): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasDebugCallStack }

class function TAtlasDebugCallStack.FirstWithSource(const AFrames: TAtlasDebugFrames): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AFrames) do
  begin
    if AFrames[mIndex].HasSource then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TAtlasDebugCallStack.RoutineOf(const AHeader: string): string;
var
  mStop: Integer;
begin
  Result := Trim(AHeader);
  // Rahmen ohne Symbole zeigen nur die Adresse („:7714C3E2 KERNELBASE.RaiseException + 0x62“).
  if (Result <> '') and (Result[1] = ':') then
  begin
    mStop := Pos(' ', Result);
    if mStop > 0 then
    begin
      Result := Trim(Copy(Result, mStop + 1, MaxInt));
    end;
  end;
  mStop := Pos('(', Result);
  if mStop > 0 then
  begin
    Result := Trim(Copy(Result, 1, mStop - 1));
  end;
  mStop := Pos(' + ', Result);
  if mStop > 0 then
  begin
    Result := Trim(Copy(Result, 1, mStop - 1));
  end;
end;

end.
