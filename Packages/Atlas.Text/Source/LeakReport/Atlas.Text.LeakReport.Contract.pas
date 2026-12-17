/// <summary>Leckbericht beim Programmende (#1875, #74) als Werttypen für Verträge (#3093): Art, Stapelzeile, Zählung,
/// Block, Gruppe und Bericht führen Contracts des Debuggers in ihren Records. Lesen der Texte bleibt in
/// Atlas.Text.LeakReport (dort auch als Alias).</summary>
unit Atlas.Text.LeakReport.Contract;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Art eines Lecks: Objekt einer Klasse, String oder unbekannter Block (Arrays, GetMem).</summary>
  TLeakKind = (Instance, Text, Unknown);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile des Aufrufstapels; ohne Debug-Informationen nur die Adresse.</summary>
  TLeakFrame = record
    Address: UInt64;
    FileName: string;
    UnitName: string;
    Routine: string;
    /// <summary>Zeile ab 1; 0 ohne Zeilennummer.</summary>
    Line: Integer;
  end;

  /// <summary>Zahl der Lecks eines Namens über alle Größenklassen.</summary>
  TLeakCount = record
    Name: string;
    Kind: TLeakKind;
    Count: Integer;
    MinSize: Integer;
    MaxSize: Integer;
  end;

  /// <summary>Ein geleakter Block aus der Logdatei (nur FastMM).</summary>
  TLeakBlock = record
    Size: Integer;
    Name: string;
    Kind: TLeakKind;
    Frames: TArray<TLeakFrame>;
  end;

  /// <summary>Gleichartige Blöcke: gleicher Name und gleicher Aufrufstapel.</summary>
  TLeakGroup = record
    Name: string;
    Kind: TLeakKind;
    Count: Integer;
    TotalSize: Int64;
    Frames: TArray<TLeakFrame>;
    /// <summary>Index der Erzeugungsstelle in Frames (erste Zeile außerhalb von RTL und FastMM); -1 ohne.</summary>
    Site: Integer;
    /// <summary>Erste Zeile mit Unit außerhalb von System, SysInit und FastMM; -1 ohne.</summary>
    class function SiteOf(const AFrames: TArray<TLeakFrame>): Integer; static;
  end;

  TLeakReport = record
    /// <summary>Je Name zusammengefasst, nach Anzahl absteigend.</summary>
    Counts: TArray<TLeakCount>;
    /// <summary>Größen der mittleren und großen Blöcke in Byte.</summary>
    LargeSizes: TArray<Int64>;
    Blocks: TArray<TLeakBlock>;
    /// <summary>Hat der Bericht weder Zählungen noch große Blöcke noch einzelne Blöcke, also nichts
    /// Erkanntes?</summary>
    function IsEmpty: Boolean;
    /// <summary>Hat mindestens ein Block einen Aufrufstapel (FullDebugMode)?</summary>
    function HasStacks: Boolean;
    /// <summary>Anzahl der Lecks mit dem Namen AName; 0 ohne.</summary>
    function CountOf(const AName: string): Integer;
    /// <summary>Blöcke nach Name und Stapel zusammengefasst, nach Anzahl absteigend.</summary>
    function Groups: TArray<TLeakGroup>;
  end;

implementation

uses
  System.SysUtils;

const
  cSystemPrefix = 'system.';
  cFastMMPrefix = 'fastmm';

{ TLeakReport }

function TLeakReport.IsEmpty: Boolean;
begin
  Result := (Counts = nil) and (LargeSizes = nil) and (Blocks = nil);
end;

function TLeakReport.HasStacks: Boolean;
var
  mBlock: TLeakBlock;
begin
  for mBlock in Blocks do
  begin
    if mBlock.Frames <> nil then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TLeakReport.CountOf(const AName: string): Integer;
var
  mCount: TLeakCount;
begin
  Result := 0;
  for mCount in Counts do
  begin
    if SameText(mCount.Name, AName) then
    begin
      Inc(Result, mCount.Count);
    end;
  end;
end;

function SameFrames(const A, B: TArray<TLeakFrame>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex < Length(A)) do
  begin
    Result := A[mIndex].Address = B[mIndex].Address;
    Inc(mIndex);
  end;
end;

/// <summary>Kommt AGroup vor AOther? Anzahl absteigend, dann Name, dann erste Adresse.</summary>
function GroupBefore(const AGroup, AOther: TLeakGroup): Boolean;
begin
  if AGroup.Count <> AOther.Count then
  begin
    Exit(AGroup.Count > AOther.Count);
  end;
  if not SameText(AGroup.Name, AOther.Name) then
  begin
    Exit(CompareText(AGroup.Name, AOther.Name) < 0);
  end;
  Result := (AGroup.Frames <> nil) and ((AOther.Frames = nil) or (AGroup.Frames[0].Address < AOther.Frames[0].Address));
end;

/// <summary>Index der Gruppe mit Name und Stapel von ABlock unter den ersten ACount; -1 ohne.</summary>
function IndexOfGroup(const AGroups: TArray<TLeakGroup>; ACount: Integer; const ABlock: TLeakBlock): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ACount - 1 do
  begin
    if SameText(AGroups[mIndex].Name, ABlock.Name) and SameFrames(AGroups[mIndex].Frames, ABlock.Frames) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function NewGroup(const ABlock: TLeakBlock): TLeakGroup;
begin
  Result := Default(TLeakGroup);
  Result.Name := ABlock.Name;
  Result.Kind := ABlock.Kind;
  Result.Frames := ABlock.Frames;
  Result.Site := TLeakGroup.SiteOf(ABlock.Frames);
end;

/// <summary>Einfügen sortiert stabil und braucht keinen Vergleicher.</summary>
procedure SortGroups(var AGroups: TArray<TLeakGroup>);
var
  mIndex, mAt: Integer;
  mGroup: TLeakGroup;
begin
  for mIndex := 1 to High(AGroups) do
  begin
    mGroup := AGroups[mIndex];
    mAt := mIndex - 1;
    while (mAt >= 0) and GroupBefore(mGroup, AGroups[mAt]) do
    begin
      AGroups[mAt + 1] := AGroups[mAt];
      Dec(mAt);
    end;
    AGroups[mAt + 1] := mGroup;
  end;
end;

function TLeakReport.Groups: TArray<TLeakGroup>;
var
  mBlock: TLeakBlock;
  mCount, mFound: Integer;
begin
  // Höchstens eine Gruppe je Block; am Ende auf die Zahl der Gruppen kürzen.
  SetLength(Result, Length(Blocks));
  mCount := 0;
  for mBlock in Blocks do
  begin
    mFound := IndexOfGroup(Result, mCount, mBlock);
    if mFound < 0 then
    begin
      mFound := mCount;
      Result[mFound] := NewGroup(mBlock);
      Inc(mCount);
    end;
    Inc(Result[mFound].Count);
    Inc(Result[mFound].TotalSize, mBlock.Size);
  end;
  SetLength(Result, mCount);
  SortGroups(Result);
end;

{ TLeakGroup }

/// <summary>Unit der RTL oder von FastMM (dort entsteht jeder Block, die Stelle liegt dahinter)?</summary>
function IsMemoryUnit(const AUnitName: string): Boolean;
var
  mLower: string;
begin
  mLower := LowerCase(AUnitName);
  Result := (mLower = 'system') or (mLower = 'sysinit') or
    (Copy(mLower, 1, Length(cSystemPrefix)) = cSystemPrefix) or
    (Copy(mLower, 1, Length(cFastMMPrefix)) = cFastMMPrefix);
end;

class function TLeakGroup.SiteOf(const AFrames: TArray<TLeakFrame>): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AFrames) do
  begin
    if (AFrames[mIndex].UnitName <> '') and not IsMemoryUnit(AFrames[mIndex].UnitName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

end.
