/// <summary>Die Routine, in der getippt wird, aus der Gliederung der Datei, umgerechnet auf den aktuellen
/// Text.</summary>
/// <remarks>
/// Die Routine, in der getippt wird (#2573), aus der Gliederung der Datei: Die Knoten der Gliederung gehören zu dem
/// Text, den der Server zuletzt ausgewertet hat (Snapshot); getippt wird seither weiter. Locate rechnet die Zeile im
/// aktuellen Text auf den Snapshot um, nimmt den Rumpf der innersten Routine dort (mit Kopfzeile, lokalen
/// Deklarationen und Anweisungsteil) und rechnet ihn zurück auf den aktuellen Text.
/// </remarks>
unit Atlas.Plugin.Outline.HoldRoutine;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Contract,
  Atlas.Plugin.Problems.Contract;

type
  TAtlasHoldRoutine = class
  public
    /// <summary>Zeilen (0-basiert, einschließlich) des Rumpfs der innersten Routine um ALine (0-basiert, im Text
    /// ACurrent); ANodes gehören zum Text ASnapshot. Unbekannt außerhalb von Routinen.</summary>
    class function Locate(const ANodes: TAtlasOutlineNodes; const ASnapshot, ACurrent: string; ALine: Integer):
      TAtlasLineRange; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Diff,
  Atlas.Plugin.Outline.Breadcrumbs;

type
  /// <summary>Wo sich zwei Texte unterscheiden: gleiche Zeilen vorn, hinten und wie viele Zeilen jeder hat.</summary>
  TTextSpan = record
    Prefix: Integer;
    OldEnd: Integer;
    NewEnd: Integer;
    Delta: Integer;
    class function Between(const AOld, ANew: string): TTextSpan; static;
    /// <summary>Zeile des alten Texts im neuen; in der geänderten Stelle die nächste, die es noch gibt.</summary>
    function ToNew(ALine: Integer): Integer;
    /// <summary>Zeile des neuen Texts im alten, wie oben.</summary>
    function ToOld(ALine: Integer): Integer;
  end;

class function TTextSpan.Between(const AOld, ANew: string): TTextSpan;
var
  mSuffix, mOldCount, mNewCount: Integer;
begin
  TTextDiff.CommonPrefixSuffix(AOld, ANew, Result.Prefix, mSuffix, mOldCount, mNewCount);
  Result.OldEnd := mOldCount - mSuffix;
  Result.NewEnd := mNewCount - mSuffix;
  Result.Delta := mNewCount - mOldCount;
end;

function TTextSpan.ToNew(ALine: Integer): Integer;
begin
  if ALine < Prefix then
  begin
    Result := ALine;
  end
  else if ALine >= OldEnd then
  begin
    Result := ALine + Delta;
  end
  else
  begin
    Result := Min(ALine, Max(Prefix, NewEnd - 1));
  end;
end;

function TTextSpan.ToOld(ALine: Integer): Integer;
begin
  if ALine < Prefix then
  begin
    Result := ALine;
  end
  else if ALine >= NewEnd then
  begin
    Result := ALine - Delta;
  end
  else
  begin
    Result := Min(ALine, Max(Prefix, OldEnd - 1));
  end;
end;

{ TAtlasHoldRoutine }

class function TAtlasHoldRoutine.Locate(const ANodes: TAtlasOutlineNodes; const ASnapshot, ACurrent: string;
  ALine: Integer): TAtlasLineRange;
var
  mSpan: TTextSpan;
  mRoutine, mBody: Integer;
begin
  Result := TAtlasLineRange.Unknown;
  if Length(ANodes) = 0 then
  begin
    Exit;
  end;
  mSpan := TTextSpan.Between(ASnapshot, ACurrent);
  mRoutine := TAtlasBreadcrumbs.RoutineAt(ANodes, TAtlasBreadcrumbs.Routines(ANodes), mSpan.ToOld(ALine));
  if mRoutine < 0 then
  begin
    Exit;
  end;
  mBody := TAtlasBreadcrumbs.Target(ANodes, mRoutine, True);
  if mBody < 0 then
  begin
    Exit;
  end;
  // Die Zeile selbst gehört immer dazu, auch wenn die Gliederung die geänderte Stelle noch nicht kennt.
  Result := TAtlasLineRange.Create(Min(ALine, mSpan.ToNew(ANodes[mBody].StartLine)),
    Max(ALine, mSpan.ToNew(ANodes[mBody].EndLine)));
end;

end.
