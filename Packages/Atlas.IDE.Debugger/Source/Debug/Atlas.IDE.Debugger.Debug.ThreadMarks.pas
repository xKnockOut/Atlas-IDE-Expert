/// <summary>Threads im Quelltext ohne VCL und Open Tools API: Mengen von Threads und Marken je Zeile.</summary>
/// <remarks>
/// Threads im Quelltext (#852), ohne VCL und Open Tools API:
///   - TAtlasDebugThreadSet: Menge von Thread-Kennungen für die Sitzung, je für markierte und eingefrorene Threads.
///     Die Einträge folgen der Kennung, nicht der Stelle in der Liste der IDE.
///   - TAtlasDebugThreadMarks: je Zeile im Quelltext die Threads, deren oberster eigener Rahmen dort steht (ohne den
///     aktuellen Thread, dessen Zeile die IDE selbst zeigt). Markierte Threads stehen in jeder Liste oben, sonst gilt
///     die Reihenfolge der IDE.
/// Dateien vergleicht Atlas ohne Groß-/Kleinschreibung und mit \ und / gleich.</remarks>
unit Atlas.IDE.Debugger.Debug.ThreadMarks;

interface

uses
  Atlas.IDE.Debugger.Debug.Threads,
  Atlas.IDE.Debugger.Debug.Contract.Threads;

type
  TAtlasDebugThreadSet = Atlas.IDE.Debugger.Debug.Contract.Threads.TAtlasDebugThreadSet;

  TAtlasDebugThreadMark = Atlas.IDE.Debugger.Debug.Contract.Threads.TAtlasDebugThreadMark;

  TAtlasDebugThreadMarks = Atlas.IDE.Debugger.Debug.Contract.Threads.TAtlasDebugThreadMarks;

  /// <summary>Logik zu TAtlasDebugThreadMarks (der Record steht im Vertrag).</summary>
  TAtlasDebugThreadMarksHelper = record helper for TAtlasDebugThreadMarks
    /// <summary>Zeilen der Threads aus AStacks; ACurrent: Index des aktuellen Threads (-1 ohne).</summary>
    class function Build(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks; static;
    /// <summary>Indizes AThreads, markierte zuerst, sonst in der gegebenen Reihenfolge.</summary>
    class function Ordered(const AStacks: TAtlasDebugThreadStacks; const AThreads: TArray<Integer>;
      const AFlagged: TAtlasDebugThreadSet): TArray<Integer>; static;
    /// <summary>Gleiche Datei (siehe Kopf)?</summary>
    class function SameFile(const A, B: string): Boolean; static;
    /// <summary>Index der Markierung an ALine (1-basiert) in AFileName; -1 ohne.</summary>
    function IndexAt(const AFileName: string; ALine: Integer): Integer;
    /// <summary>Gibt es Marken in der Datei AFileName?</summary>
    function HasFile(const AFileName: string): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasDebugThreadMarksHelper }

class function TAtlasDebugThreadMarksHelper.Build(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
  const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks;
var
  mThread, mOwn, mMark: Integer;
  mNew: TAtlasDebugThreadMark;
begin
  Result := Default(TAtlasDebugThreadMarks);
  for mThread := 0 to High(AStacks) do
  begin
    if (mThread = ACurrent) or not AStacks[mThread].Readable then
    begin
      Continue;
    end;
    mOwn := AStacks[mThread].FirstOwn;
    if mOwn < 0 then
    begin
      Continue;
    end;
    mMark := Result.IndexAt(AStacks[mThread].Frames[mOwn].FileName, AStacks[mThread].Frames[mOwn].Line);
    if mMark < 0 then
    begin
      mNew := Default(TAtlasDebugThreadMark);
      mNew.FileName := AStacks[mThread].Frames[mOwn].FileName;
      mNew.Line := AStacks[mThread].Frames[mOwn].Line;
      Result.Marks := Result.Marks + [mNew];
      mMark := High(Result.Marks);
    end;
    Result.Marks[mMark].Threads := Result.Marks[mMark].Threads + [mThread];
  end;
  for mMark := 0 to High(Result.Marks) do
  begin
    Result.Marks[mMark].Threads := Ordered(AStacks, Result.Marks[mMark].Threads, AFlagged);
  end;
end;

class function TAtlasDebugThreadMarksHelper.Ordered(const AStacks: TAtlasDebugThreadStacks;
  const AThreads: TArray<Integer>; const AFlagged: TAtlasDebugThreadSet): TArray<Integer>;
var
  mFlagged, mOthers: TArray<Integer>;
  mThread: Integer;
begin
  mFlagged := nil;
  mOthers := nil;
  for mThread in AThreads do
  begin
    if (mThread >= 0) and (mThread <= High(AStacks)) and AFlagged.Contains(AStacks[mThread].ThreadId) then
    begin
      mFlagged := mFlagged + [mThread];
    end
    else
    begin
      mOthers := mOthers + [mThread];
    end;
  end;
  Result := mFlagged + mOthers;
end;

class function TAtlasDebugThreadMarksHelper.SameFile(const A, B: string): Boolean;
begin
  Result := SameText(A.Replace('/', '\'), B.Replace('/', '\'));
end;

function TAtlasDebugThreadMarksHelper.IndexAt(const AFileName: string; ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Marks) do
  begin
    if (Marks[mIndex].Line = ALine) and SameFile(Marks[mIndex].FileName, AFileName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasDebugThreadMarksHelper.HasFile(const AFileName: string): Boolean;
var
  mMark: TAtlasDebugThreadMark;
begin
  for mMark in Marks do
  begin
    if SameFile(mMark.FileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
