unit Atlas.IDE.Debugger.Debug.Contract.CallStack;

// Rahmen des Aufrufstapels eines angehaltenen Threads (#517) als Datentyp für Logik und Hosting (#3093). Die
// IDE-Schicht liest sie über IOTAThread (GetCallHeader, GetCallPos); was Atlas aus ihnen ableitet (oberster Rahmen
// mit Quelltext, Routine aus der Kopfzeile), rechnet Atlas.IDE.Debugger.Debug.CallStack. Das Hosting erreicht diese
// Logik über TAtlasDebugCallStackLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

const
  /// <summary>Höchstens so viele Rahmen liest die IDE-Schicht.</summary>
  cAtlasDebugMaxFrames = 64;

type
  TAtlasDebugFrame = record
    /// <summary>Kopfzeile wie im Fenster Aufrufstack der IDE.</summary>
    Header: string;
    /// <summary>Datei ('' = ohne Quelltext).</summary>
    FileName: string;
    /// <summary>Zeile, 1-basiert; 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Eigener Code (#578): Datei im Projekt oder in debug.ownCodeFolders; setzt die IDE-Schicht.
    /// </summary>
    Own: Boolean;
    class function Create(const AHeader, AFileName: string; ALine: Integer): TAtlasDebugFrame; static;
    /// <summary>Datei und Zeile bekannt?</summary>
    function HasSource: Boolean;
  end;

  TAtlasDebugFrames = TArray<TAtlasDebugFrame>;

  /// <summary>Routine ohne Parameterliste und Adresse aus einer Kopfzeile der IDE.</summary>
  TAtlasDebugRoutineOf = reference to function(const AHeader: string): string;
  /// <summary>Index eines Rahmens; -1 ohne.</summary>
  TAtlasDebugFrameIndex = reference to function(const AFrames: TAtlasDebugFrames): Integer;

  /// <summary>Logik des Aufrufstapels für das Hosting.</summary>
  TAtlasDebugCallStackLogic = record
    /// <summary>Routine aus der Kopfzeile („Unit1.TForm1.Button1Click(Self=$02A3F2C0)“ →
    /// „Unit1.TForm1.Button1Click“).</summary>
    RoutineOf: TAtlasDebugRoutineOf;
    /// <summary>Index des obersten Rahmens mit Quelltext; -1 ohne.</summary>
    FirstWithSource: TAtlasDebugFrameIndex;
  end;

implementation

{ TAtlasDebugFrame }

class function TAtlasDebugFrame.Create(const AHeader, AFileName: string; ALine: Integer): TAtlasDebugFrame;
begin
  Result.Header := AHeader;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Own := False;
end;

function TAtlasDebugFrame.HasSource: Boolean;
begin
  Result := (FileName <> '') and (Line > 0);
end;

end.
