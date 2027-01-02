/// <summary>Block beiseitelegen: einen Block der Änderungsmarken festhalten, als Diff schreiben und
/// wiederfinden.</summary>
/// <remarks>
/// Block beiseitelegen (#898), ohne VCL, OTA und Prozess, für Git und SVN gleich:
/// - Capture hält einen Block der Änderungsmarken (#507) samt Umgebung fest:
///   die Zeilen des Puffers (neu), die der Basis (alt) und Kontextzeilen
///   darüber und darunter. Zurückgesetzt wird der Block danach wie bisher mit
///   TAtlasLineChanges.Revert.
/// - Patch schreibt den Block als vereinigten Diff (Datei, Kopf, Umgebung).
/// - Locate sucht die Stelle für das Wieder-Anwenden: Umgebung und alter Stand
///   an der alten Zeile (Exact), sonst die nächstgelegene passende Stelle
///   (Shifted, etwa nach darüber eingefügten Zeilen), sonst Conflict.
/// - Reapply baut daraus die Textänderung (ein Rückgängig-Schritt, #397).
/// Zeilen sind 0-basiert.
/// </remarks>
unit Atlas.IDE.VersionControl.Framework.Hunks.Shelf;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.LineChanges;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie ein beiseitegelegter Block in den Puffer passt.</summary>
  TAtlasShelfFit = (
    /// <summary>An der alten Zeile.</summary>
    Exact,
    /// <summary>An einer anderen Zeile (Versatz).</summary>
    Shifted,
    /// <summary>Umgebung oder alter Stand nicht mehr da: von Hand übernehmen.</summary>
    Conflict);
{$SCOPEDENUMS OFF}

  /// <summary>Beiseitegelegter Block mit Umgebung.</summary>
  TAtlasShelvedHunk = Atlas.Plugin.Editor.Contract.TAtlasShelvedHunk;

  TAtlasHunkShelf = class
  public
    /// <summary>Block AChange aus den Pufferzeilen ALines mit höchstens AContext Kontextzeilen je Seite. Die Umgebung
    /// endet am nächsten anderen Block aus AChanges: Dessen Zeilen können bis zum Wiedereinsetzen andere sein
    /// (#4305).</summary>
    class function Capture(const AChange: TAtlasLineChange; const AChanges: TAtlasLineChangeList;
      const ALines: TArray<string>; AContext: Integer): TAtlasShelvedHunk; static;
    /// <summary>Vereinigter Diff des Blocks ("--- a/AFileName", "+++ b/AFileName", Kopf, Zeilen) vom alten zum
    /// beiseitegelegten Stand.</summary>
    class function Patch(const AHunk: TAtlasShelvedHunk; const AFileName: string): TArray<string>; static;
    /// <summary>Zeile in ALines, an der der alte Stand des Blocks samt Umgebung steht; bei mehreren die nächste
    /// zur alten Zeile. Mit gekürzter Umgebung gilt eine andere Zeile nur, wenn es die einzige passende ist. Eine
    /// ganze Datei passt nur in eine leere. -1 bei Conflict.</summary>
    class function Locate(const AHunk: TAtlasShelvedHunk; const ALines: TArray<string>;
      out ALine: Integer): TAtlasShelfFit; static;
    /// <summary>Textänderung, die den Block in ALines wieder einsetzt; ALineBreak trennt die eingefügten Zeilen.
    /// Bei Conflict ist AEdit leer.</summary>
    class function Reapply(const AHunk: TAtlasShelvedHunk; const ALines: TArray<string>; const ALineBreak: string;
      out AEdit: TAtlasLineEdit): TAtlasShelfFit; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Diff;

// AMark vor jede Zeile von ALines (Kennzeichen im Patch).
function Marked(const AMark: string; const ALines: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := AMark + ALines[mIndex];
  end;
end;

// Steht APattern in ALines ab AStart?
function MatchesAt(const ALines, APattern: TArray<string>; AStart: Integer): Boolean;
var
  mIndex: Integer;
begin
  if (AStart < 0) or (AStart + Length(APattern) > Length(ALines)) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(APattern) do
  begin
    if ALines[AStart + mIndex] <> APattern[mIndex] then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

// Zahl der Stellen in ALines, an denen APattern steht.
function MatchCount(const ALines, APattern: TArray<string>): Integer;
var
  mStart: Integer;
begin
  Result := 0;
  for mStart := 0 to Length(ALines) - Length(APattern) do
  begin
    Inc(Result, Ord(MatchesAt(ALines, APattern, mStart)));
  end;
end;

// Ist AHunk eine ganze Datei: keine alten Zeilen und keine Umgebung, an der sich eine Stelle erkennen ließe?
function IsWholeFile(const AHunk: TAtlasShelvedHunk): Boolean;
begin
  Result := (AHunk.Before = nil) and (AHunk.OldLines = nil) and (AHunk.After = nil);
end;

{ TAtlasHunkShelf }

class function TAtlasHunkShelf.Capture(const AChange: TAtlasLineChange; const AChanges: TAtlasLineChangeList;
  const ALines: TArray<string>; AContext: Integer): TAtlasShelvedHunk;
var
  mStart, mEnd, mFirst, mLast: Integer;
  mOther: TAtlasLineChange;
begin
  Result := Default(TAtlasShelvedHunk);
  Result.Line := AChange.Line;
  Result.OldLines := Copy(AChange.OldLines);
  Result.NewLines := Copy(ALines, AChange.Line, AChange.Count);
  mEnd := AChange.Line + AChange.Count;
  mStart := Max(AChange.Line - Max(AContext, 0), 0);
  mLast := Min(mEnd + Max(AContext, 0), Length(ALines));
  mFirst := mStart;
  for mOther in AChanges do
  begin
    // Zwischen zwei Blöcken steht immer eine unveränderte Zeile; AChange selbst trifft keine der beiden Fragen.
    if mOther.Line + mOther.Count < AChange.Line then
    begin
      mFirst := Max(mFirst, mOther.Line + mOther.Count);
    end
    else if (mOther.Line > mEnd) and (mOther.Line < mLast) then
    begin
      mLast := mOther.Line;
      Result.Truncated := True;
    end;
  end;
  Result.Truncated := Result.Truncated or (mFirst > mStart);
  Result.Before := Copy(ALines, mFirst, AChange.Line - mFirst);
  Result.After := Copy(ALines, mEnd, mLast - mEnd);
end;

class function TAtlasHunkShelf.Patch(const AHunk: TAtlasShelvedHunk; const AFileName: string): TArray<string>;
var
  mStart, mContext: Integer;
begin
  mStart := AHunk.Line - Length(AHunk.Before);
  mContext := Length(AHunk.Before) + Length(AHunk.After);
  Result := ['--- a/' + AFileName, '+++ b/' + AFileName,
    TTextDiff.HunkHeader(mStart, mContext + Length(AHunk.OldLines), mStart, mContext + Length(AHunk.NewLines))] +
    Marked(' ', AHunk.Before) + Marked('-', AHunk.OldLines) + Marked('+', AHunk.NewLines) +
    Marked(' ', AHunk.After);
end;

class function TAtlasHunkShelf.Locate(const AHunk: TAtlasShelvedHunk; const ALines: TArray<string>;
  out ALine: Integer): TAtlasShelfFit;
var
  mPattern: TArray<string>;
  mExpected, mDistance, mStart: Integer;
begin
  if IsWholeFile(AHunk) then
  begin
    ALine := -1;
    Result := TAtlasShelfFit.Conflict;
    // Ein leerer Text hat keine oder eine leere Zeile.
    if string.Join(#10, ALines) = '' then
    begin
      ALine := 0;
      Result := TAtlasShelfFit.Exact;
    end;
    Exit;
  end;
  mPattern := AHunk.Before + AHunk.OldLines + AHunk.After;
  mExpected := AHunk.Line - Length(AHunk.Before);
  ALine := -1;
  Result := TAtlasShelfFit.Conflict;
  if AHunk.Truncated and not MatchesAt(ALines, mPattern, mExpected) and (MatchCount(ALines, mPattern) <> 1) then
  begin
    // Wenige Zeilen Umgebung stehen leicht mehrmals da; lieber ein Konflikt als die falsche Stelle.
    Exit;
  end;
  // Von der alten Stelle aus abwechselnd darüber und darunter suchen.
  for mDistance := 0 to Max(mExpected, Length(ALines) - Length(mPattern) - mExpected) do
  begin
    mStart := mExpected - mDistance;
    if not MatchesAt(ALines, mPattern, mStart) then
    begin
      mStart := mExpected + mDistance;
    end;
    if MatchesAt(ALines, mPattern, mStart) then
    begin
      ALine := mStart + Length(AHunk.Before);
      if mDistance = 0 then
      begin
        Exit(TAtlasShelfFit.Exact);
      end;
      Exit(TAtlasShelfFit.Shifted);
    end;
  end;
end;

class function TAtlasHunkShelf.Reapply(const AHunk: TAtlasShelvedHunk; const ALines: TArray<string>;
  const ALineBreak: string; out AEdit: TAtlasLineEdit): TAtlasShelfFit;
var
  mLine: Integer;
  mChange: TAtlasLineChange;
begin
  AEdit := Default(TAtlasLineEdit);
  Result := Locate(AHunk, ALines, mLine);
  if Result = TAtlasShelfFit.Conflict then
  begin
    Exit;
  end;
  // Im Puffer steht der alte Stand; „zurücksetzen“ auf die beiseitegelegten Zeilen setzt den Block wieder ein.
  mChange := Default(TAtlasLineChange);
  mChange.Line := mLine;
  mChange.Count := Length(AHunk.OldLines);
  if IsWholeFile(AHunk) then
  begin
    // Die eine leere Zeile ersetzen; davor eingefügt, käme ein Umbruch dazu.
    mChange.Count := Length(ALines);
  end;
  mChange.OldLines := AHunk.NewLines;
  if mChange.Count = 0 then
  begin
    mChange.Kind := TAtlasLineChangeKind.Deleted;
  end
  else if Length(AHunk.NewLines) = 0 then
  begin
    mChange.Kind := TAtlasLineChangeKind.Added;
  end
  else
  begin
    mChange.Kind := TAtlasLineChangeKind.Modified;
  end;
  AEdit := TAtlasLineChanges.Revert(mChange, ALines, ALineBreak);
end;

end.
