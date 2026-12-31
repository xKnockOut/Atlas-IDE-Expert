/// <summary>Marken an den Editor-Reitern ohne VCL und Open Tools API: Fehler und Warnungen einer Datei
/// zählen.</summary>
/// <remarks>
/// Marken an den Editor-Reitern (#563), ohne VCL und Open Tools API: Aus den Befunden einer Datei zählt Atlas Fehler
/// und Warnungen, je nach Einstellung build.tabMarkers (all, compiler, off), und leitet daraus die Marke des Reiters ab
/// (rot bei Fehlern, gelb bei Warnungen ohne Fehler). Gezählt werden nur Meldungen des Compilers und Befunde von Atlas
/// (Syntax, Regeln); Fehler der Error Insight der IDE, fehlgeschlagene Tests und Befunde von Projektaufgaben nicht,
/// ebenso keine inaktiven Bereiche. Befunde, die der Compiler bestätigt (Confirmed), stehen für seine Meldung und
/// zählen auch im Modus compiler. Die Werte stehen in Atlas.IDE.Build.TabMarkers.Contract.Marks, das Zeichnen in
/// Atlas.IDE.Build.TabMarkers.Hosting.*.
/// </remarks>
unit Atlas.IDE.Build.TabMarkers.Hosting.Marks;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Build.TabMarkers.Contract.Marks;

type
  TAtlasTabMarks = class
  public const
    /// <summary>Werte von build.tabMarkers in der Reihenfolge von TAtlasTabMarkMode.</summary>
    cModeNames: array[TAtlasTabMarkMode] of string = ('all', 'compiler', 'off');
    /// <summary>Quelle der Befunde von Atlas (nicht des Compilers).</summary>
    cAtlasSource = 'Atlas';
  public
    /// <summary>Modus zum Wert von build.tabMarkers; Unbekanntes gilt als all (Vorgabe).</summary>
    class function ModeOf(const AValue: string): TAtlasTabMarkMode; static;
    /// <summary>Fehler und Warnungen aus AProblems nach AMode.</summary>
    class function Count(const AProblems: TArray<TAtlasProblem>; AMode: TAtlasTabMarkMode): TAtlasTabCounts; static;
    /// <summary>Summe zweier Zählungen (mehrere Dateien unter einem Reiter).</summary>
    class function Add(const ALeft, ARight: TAtlasTabCounts): TAtlasTabCounts; static;
    /// <summary>Marke zur Zählung: Fehler vor Warnungen, sonst keine.</summary>
    class function MarkOf(const ACounts: TAtlasTabCounts): TAtlasTabMark; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Zählt der Befund im Modus AMode?</summary>
function Counts(const AProblem: TAtlasProblem; AMode: TAtlasTabMarkMode): Boolean;
begin
  Result := False;
  if (AMode = TAtlasTabMarkMode.Off) or AProblem.Unnecessary then
  begin
    Exit;
  end;
  if AProblem.IsCompiler or AProblem.Confirmed then
  begin
    Result := True;
  end
  else if AMode = TAtlasTabMarkMode.All then
  begin
    Result := SameText(AProblem.Source, TAtlasTabMarks.cAtlasSource);
  end;
end;

{ TAtlasTabMarks }

class function TAtlasTabMarks.ModeOf(const AValue: string): TAtlasTabMarkMode;
var
  mMode: TAtlasTabMarkMode;
begin
  Result := TAtlasTabMarkMode.All;
  for mMode := Low(TAtlasTabMarkMode) to High(TAtlasTabMarkMode) do
  begin
    if SameText(Trim(AValue), cModeNames[mMode]) then
    begin
      Result := mMode;
    end;
  end;
end;

class function TAtlasTabMarks.Count(const AProblems: TArray<TAtlasProblem>; AMode: TAtlasTabMarkMode): TAtlasTabCounts;
var
  mProblem: TAtlasProblem;
begin
  Result := Default(TAtlasTabCounts);
  for mProblem in AProblems do
  begin
    if not Counts(mProblem, AMode) then
    begin
      Continue;
    end;
    if mProblem.Severity = TAtlasProblemSeverity.Error then
    begin
      Inc(Result.Errors);
    end
    else if mProblem.Severity = TAtlasProblemSeverity.Warning then
    begin
      Inc(Result.Warnings);
    end;
  end;
end;

class function TAtlasTabMarks.Add(const ALeft, ARight: TAtlasTabCounts): TAtlasTabCounts;
begin
  Result.Errors := ALeft.Errors + ARight.Errors;
  Result.Warnings := ALeft.Warnings + ARight.Warnings;
end;

class function TAtlasTabMarks.MarkOf(const ACounts: TAtlasTabCounts): TAtlasTabMark;
begin
  Result := TAtlasTabMark.None;
  if ACounts.Errors > 0 then
  begin
    Result := TAtlasTabMark.Error;
  end
  else if ACounts.Warnings > 0 then
  begin
    Result := TAtlasTabMark.Warning;
  end;
end;

end.
