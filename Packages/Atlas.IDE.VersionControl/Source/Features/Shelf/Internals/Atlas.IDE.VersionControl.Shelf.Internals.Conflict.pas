/// <summary>Vergleich zu einem beiseitegelegten Block, der nicht mehr passt.</summary>
/// <remarks>
/// Block beiseitelegen (#898): Stellt die Zeilen, die jetzt an der Stelle des Blocks stehen, dem Block mit seiner
/// Umgebung gegenüber. Seine Stelle ist die, an der die meisten Zeilen von Umgebung und altem Stand noch
/// stehen.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Internals.Conflict;

interface

uses
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf;

type
  /// <summary>Beide Seiten eines Vergleichs.</summary>
  TAtlasShelfSides = record
    /// <summary>Zeilen, die jetzt im Quelltext stehen.</summary>
    Current: TArray<string>;
    /// <summary>Beiseitegelegter Block mit seiner Umgebung.</summary>
    Shelved: TArray<string>;
  end;

  /// <summary>Sucht die Stelle eines Blocks, der nicht mehr passt; ohne Zustand.</summary>
  TAtlasShelfConflict = class
  public
    /// <summary>Beide Seiten für die Übernahme von AHunk von Hand; ALines: Zeilen der Datei jetzt.</summary>
    class function Sides(const AHunk: TAtlasShelvedHunk; const ALines: TArray<string>): TAtlasShelfSides; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

/// <summary>Zeile von ALines, ab der die meisten Zeilen von APattern stehen, bei gleich vielen die nächste zu AFirst;
/// AFirst, wenn keine passt. Leere Zeilen zählen nicht, sie stehen überall.</summary>
function BestPlace(const ALines, APattern: TArray<string>; AFirst: Integer): Integer;
var
  mStart, mIndex, mSame, mBest: Integer;
begin
  Result := AFirst;
  mBest := 0;
  for mStart := 0 to Length(ALines) - Length(APattern) do
  begin
    mSame := 0;
    for mIndex := 0 to High(APattern) do
    begin
      if (Trim(APattern[mIndex]) <> '') and (ALines[mStart + mIndex] = APattern[mIndex]) then
      begin
        Inc(mSame);
      end;
    end;
    if (mSame > mBest) or ((mSame = mBest) and (mSame > 0) and (Abs(mStart - AFirst) < Abs(Result - AFirst))) then
    begin
      mBest := mSame;
      Result := mStart;
    end;
  end;
end;

{ TAtlasShelfConflict }

class function TAtlasShelfConflict.Sides(const AHunk: TAtlasShelvedHunk;
  const ALines: TArray<string>): TAtlasShelfSides;
var
  mPattern: TArray<string>;
  mFirst: Integer;
begin
  mPattern := AHunk.Before + AHunk.OldLines + AHunk.After;
  mFirst := EnsureRange(AHunk.Line - Length(AHunk.Before), 0, Max(Length(ALines) - Length(mPattern), 0));
  mFirst := BestPlace(ALines, mPattern, mFirst);
  Result.Current := Copy(ALines, mFirst, Length(mPattern));
  Result.Shelved := AHunk.Before + AHunk.NewLines + AHunk.After;
end;

end.
