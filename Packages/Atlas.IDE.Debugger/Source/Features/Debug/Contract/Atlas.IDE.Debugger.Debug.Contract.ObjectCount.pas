/// <summary>Objektzählung beim Debuggen als Vertrag: Ergebnis einer Zählung, Zeilen des Vergleichs und Logik.</summary>
/// <remarks>
/// Objektzählung beim Debuggen (#858) als Vertrag zwischen Logik und Hosting (#3093): Ergebnis einer Zählung und
/// Zeilen des Vergleichs. Gezählt und verglichen wird in Atlas.IDE.Debugger.Debug.Internals.ObjectCount; das Hosting
/// erreicht diese Logik über IAtlasDebugObjectCountLogic (Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ObjectCount;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract;

type
  TAtlasClassCount = record
    Name: string;
    Count: Integer;
    InstanceSize: Integer;
  end;

  /// <summary>Ergebnis einer Zählung; Klassen nach Namen sortiert, jeder Name einmal.</summary>
  TAtlasObjectCount = record
    Classes: TArray<TAtlasClassCount>;
    ScannedBytes: UInt64;
    /// <summary>Summe der Objekte aller Klassen.</summary>
    function Total: Integer;
    /// <summary>Index der Klasse AName in der Zählung; -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
  end;

  TAtlasObjectCountRow = record
    Name: string;
    Count: Integer;
    /// <summary>Zuwachs gegenüber der Basis; ohne Basis 0.</summary>
    Delta: Integer;
    /// <summary>Anzahl mal Instanzgröße (ohne Strings, Arrays und andere Blöcke, auf die das Objekt zeigt).
    /// </summary>
    Bytes: Int64;
  end;

  /// <summary>Logik der Objektzählung für das Hosting.</summary>
  IAtlasDebugObjectCountLogic = interface
    ['{E372AD19-E957-4A0E-A47A-5CDF236822B4}']
    /// <summary>Lebende Objekte im Speicher AMemory je Klasse zählen.</summary>
    function Count(const AMemory: IAtlasProcessMemory): TAtlasObjectCount;
    /// <summary>Zeilen der Zählung ACurrent; mit AHasBase der Zuwachs gegenüber ABase, AFilter: Teil des
    /// Klassennamens ('' = alle).</summary>
    function Rows(const ABase, ACurrent: TAtlasObjectCount; AHasBase: Boolean;
      const AFilter: string): TArray<TAtlasObjectCountRow>;
    /// <summary>Speicher des Prozesses APid zum Lesen öffnen; False mit AError (Text von Windows), wenn es nicht geht.
    /// </summary>
    function OpenMemory(APid: Cardinal; out AMemory: IAtlasProcessMemory; out AError: string): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasObjectCount }

function TAtlasObjectCount.Total: Integer;
var
  mClass: TAtlasClassCount;
begin
  Result := 0;
  for mClass in Classes do
  begin
    Inc(Result, mClass.Count);
  end;
end;

function TAtlasObjectCount.IndexOf(const AName: string): Integer;
var
  mLow: Integer;
  mHigh: Integer;
  mMiddle: Integer;
  mCompare: Integer;
begin
  mLow := 0;
  mHigh := High(Classes);
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    mCompare := CompareStr(Classes[mMiddle].Name, AName);
    if mCompare = 0 then
    begin
      Exit(mMiddle);
    end;
    if mCompare < 0 then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle - 1;
    end;
  end;
  Result := -1;
end;

end.
