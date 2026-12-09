unit Atlas.IDE.Tests.Testing.PatchCoverage;

// Abdeckung des geänderten Codes (#2405) ohne VCL und Open Tools API: Hat ein Test die Zeilen ausgeführt, die ich
// gerade geändert habe? (Vorbild: „patch coverage“ von Codecov.)
// - Anfrage atlas/changedLines an den Server (geänderte Zeilen je Quelltext gegenüber der Basis der Einstellung
//   problems.newCode.base, dieselbe Wahl wie „Nur neuer Code“, #2374) und die Antwort als Records.
// - Intersect schneidet die geänderten Zeilen einer Datei mit den Zeilen mit Code im Abdeckungsbericht: Nur
//   ausführbare Zeilen zählen (Kommentare, Leerzeilen und `end;` ohne Code stehen nicht im Bericht). Zeilen zählen
//   in der neuen Fassung der Datei, die der Server meldet: ein verschobener Block steht an seiner neuen Stelle, die
//   alte Stelle und gelöschte Zeilen zählen nicht.
// - Measure fasst alle geänderten Dateien zusammen; Dateien, die der Bericht nicht kennt (nie gelaufen, nicht im
//   Lauf), zählen nicht in die Prozent, werden aber genannt. Ist eine Quelldatei nach dem Bericht gespeichert worden,
//   ist die Abdeckung veraltet: Die Zeilen des Berichts passen womöglich nicht mehr.

interface

uses
  System.SysUtils,
  Atlas.Text.Coverage;

type
  /// <summary>Zeilen von First bis Last, 0-basiert und einschließlich.</summary>
  TAtlasPatchSpan = record
    First: Integer;
    Last: Integer;
  end;

  TAtlasPatchFile = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Ganz neue Datei: Alle Zeilen sind neu.</summary>
    Whole: Boolean;
    Spans: TArray<TAtlasPatchSpan>;
  end;

  /// <summary>Antwort von atlas/changedLines.</summary>
  TAtlasPatchChanges = record
    /// <summary>"Git" oder "SVN".</summary>
    Vcs: string;
    /// <summary>uncommitted, branch oder days: die Basis, die galt.</summary>
    Base: string;
    /// <summary>Wogegen verglichen wurde: Hauptzweig, HEAD, BASE, Commit oder Datum.</summary>
    Ref: string;
    /// <summary>Die verlangte Basis gab es nicht (SVN kennt keinen Abzweig); Base ist die, die galt.</summary>
    Substituted: Boolean;
    Days: Integer;
    Files: TArray<TAtlasPatchFile>;
  end;

  /// <summary>Abdeckung des geänderten Codes einer Datei.</summary>
  TAtlasPatchUnit = record
    FileName: string;
    /// <summary>Geänderte Zeilen mit Code und davon abgedeckte.</summary>
    Total: Integer;
    Covered: Integer;
    /// <summary>Nicht abgedeckte geänderte Zeilen als Bereiche (0-basiert, aufsteigend).</summary>
    Missing: TArray<TAtlasPatchSpan>;
    /// <summary>Die Datei wurde nach dem Bericht gespeichert.</summary>
    Stale: Boolean;
    /// <summary>Anteil in Prozent, abgerundet; 0 ohne Zeilen.</summary>
    function Percent: Integer;
  end;

  TAtlasPatchResult = record
    /// <summary>Dateien mit geänderten Zeilen mit Code; die mit den meisten nicht abgedeckten Zeilen zuerst.</summary>
    Units: TArray<TAtlasPatchUnit>;
    /// <summary>Geänderte Dateien, deren Zeilen der Bericht nicht kennt (volle Pfade).</summary>
    Unmeasured: TArray<string>;
    Total: Integer;
    Covered: Integer;
    /// <summary>Mindestens eine geänderte Datei ist neuer als der Bericht.</summary>
    Stale: Boolean;
    function Percent: Integer;
  end;

  /// <summary>Zeilen mit Code (aufsteigend) von AFileName im Bericht; False, wenn der Bericht die Datei nicht kennt.
  /// </summary>
  TAtlasPatchReportLines = reference to function(const AFileName: string;
    out ALines: TArray<TCoverageLine>): Boolean;
  /// <summary>Wurde AFileName nach dem Bericht gespeichert?</summary>
  TAtlasPatchNewer = reference to function(const AFileName: string): Boolean;

  TAtlasPatchCoverage = class
  public const
    cMethod = 'atlas/changedLines';
    /// <summary>So viele Zeilen ohne Code (geändert, etwa ein Kommentar oder `end;`) verbinden zwei nicht abgedeckte
    /// Zeilen noch zu einem Bereich.</summary>
    cJoinGap = 2;
  public
    /// <summary>Parameter der Anfrage als JSON: eine Datei des Arbeitsbereichs, Basis (uncommitted, branch, days),
    /// Tage und ob Nicht-Übertragenes mitzählt.</summary>
    class function Params(const AUri, ABase: string; ADays: Integer; AIncludeUncommitted: Boolean): string; static;
    /// <summary>Antwort lesen; False, wenn sie kein Objekt ist. AUriToPath macht aus einer URI den Pfad.</summary>
    class function FromJson(const AJson: string; const AUriToPath: TFunc<string, string>;
      out AChanges: TAtlasPatchChanges): Boolean; static;
    /// <summary>Schnittmenge der geänderten Zeilen ASpans mit den Zeilen mit Code ALines (ab 1, aufsteigend).
    /// </summary>
    class function Intersect(const ALines: TArray<TCoverageLine>;
      const ASpans: TArray<TAtlasPatchSpan>): TAtlasPatchUnit; static;
    /// <summary>Alle geänderten Dateien; ALines liefert den Bericht, ANewer die Veraltet-Erkennung.</summary>
    class function Measure(const AChanges: TAtlasPatchChanges; const ALines: TAtlasPatchReportLines;
      const ANewer: TAtlasPatchNewer): TAtlasPatchResult; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON;

{ TAtlasPatchUnit }

function TAtlasPatchUnit.Percent: Integer;
begin
  Result := 0;
  if Total > 0 then
  begin
    Result := Int64(Covered) * 100 div Total;
  end;
end;

{ TAtlasPatchResult }

function TAtlasPatchResult.Percent: Integer;
begin
  Result := 0;
  if Total > 0 then
  begin
    Result := Int64(Covered) * 100 div Total;
  end;
end;

{ TAtlasPatchCoverage }

class function TAtlasPatchCoverage.Params(const AUri, ABase: string; ADays: Integer;
  AIncludeUncommitted: Boolean): string;
var
  mParams, mDocument: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mDocument := TJSONObject.Create;
    mDocument.AddPair('uri', AUri);
    mParams.AddPair('textDocument', mDocument);
    mParams.AddPair('base', ABase);
    mParams.AddPair('days', TJSONNumber.Create(ADays));
    mParams.AddPair('includeUncommitted', TJSONBool.Create(AIncludeUncommitted));
    Result := mParams.ToJSON;
  finally
    mParams.Free;
  end;
end;

function SpansOf(AEntry: TJSONObject): TArray<TAtlasPatchSpan>;
var
  mSpans: TJSONArray;
  mItem: TJSONValue;
  mSpan: TAtlasPatchSpan;
begin
  Result := nil;
  if not AEntry.TryGetValue<TJSONArray>('spans', mSpans) then
  begin
    Exit;
  end;
  for mItem in mSpans do
  begin
    if (mItem is TJSONArray) and (TJSONArray(mItem).Count = 2) then
    begin
      mSpan.First := TJSONArray(mItem).Items[0].GetValue<Integer>;
      mSpan.Last := TJSONArray(mItem).Items[1].GetValue<Integer>;
      Result := Result + [mSpan];
    end;
  end;
end;

function FileOf(AEntry: TJSONObject; const AUriToPath: TFunc<string, string>): TAtlasPatchFile;
begin
  Result := Default(TAtlasPatchFile);
  Result.FileName := AEntry.GetValue<string>('uri', '');
  if Assigned(AUriToPath) then
  begin
    Result.FileName := AUriToPath(Result.FileName);
  end;
  Result.Whole := AEntry.GetValue<Boolean>('whole', False);
  Result.Spans := SpansOf(AEntry);
end;

class function TAtlasPatchCoverage.FromJson(const AJson: string; const AUriToPath: TFunc<string, string>;
  out AChanges: TAtlasPatchChanges): Boolean;
var
  mValue, mItem: TJSONValue;
  mRoot: TJSONObject;
  mFiles: TJSONArray;
begin
  AChanges := Default(TAtlasPatchChanges);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    AChanges.Vcs := mRoot.GetValue<string>('vcs', '');
    AChanges.Base := mRoot.GetValue<string>('base', '');
    AChanges.Ref := mRoot.GetValue<string>('ref', '');
    AChanges.Substituted := mRoot.GetValue<Boolean>('substituted', False);
    AChanges.Days := mRoot.GetValue<Integer>('days', 0);
    if mRoot.TryGetValue<TJSONArray>('files', mFiles) then
    begin
      for mItem in mFiles do
      begin
        if mItem is TJSONObject then
        begin
          AChanges.Files := AChanges.Files + [FileOf(TJSONObject(mItem), AUriToPath)];
        end;
      end;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Liegt Zeile ALine in einem der Bereiche?</summary>
function InSpans(const ASpans: TArray<TAtlasPatchSpan>; ALine: Integer): Boolean;
var
  mSpan: TAtlasPatchSpan;
begin
  Result := False;
  for mSpan in ASpans do
  begin
    if (ALine >= mSpan.First) and (ALine <= mSpan.Last) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Sind alle Zeilen von AFirst bis ALast geändert (ohne Lücke)? Ein leerer Bereich zählt als ja.</summary>
function ChangedBetween(const ASpans: TArray<TAtlasPatchSpan>; AFirst, ALast: Integer): Boolean;
var
  mLine: Integer;
begin
  Result := True;
  for mLine := AFirst to ALast do
  begin
    Result := Result and InSpans(ASpans, mLine);
  end;
end;

/// <summary>Gehört die nicht abgedeckte Zeile ALine noch zum Bereich AOpen: nur wenige geänderte Zeilen ohne Code
/// dazwischen?</summary>
function Continues(const ASpans: TArray<TAtlasPatchSpan>; const AOpen: TAtlasPatchSpan; ALine: Integer): Boolean;
begin
  Result := (ALine - AOpen.Last - 1 <= TAtlasPatchCoverage.cJoinGap) and
    ChangedBetween(ASpans, AOpen.Last + 1, ALine - 1);
end;

type
  /// <summary>Sammelt nicht abgedeckte Zeilen zu Bereichen.</summary>
  TMissingRanges = record
    Done: TArray<TAtlasPatchSpan>;
    IsOpen: Boolean;
    Current: TAtlasPatchSpan;
    /// <summary>Schließt den offenen Bereich (falls einer offen ist).</summary>
    procedure Close;
    /// <summary>Nimmt die nicht abgedeckte Zeile ALine auf: in den offenen Bereich oder in einen neuen.</summary>
    procedure Add(const ASpans: TArray<TAtlasPatchSpan>; ALine: Integer);
  end;

procedure TMissingRanges.Close;
begin
  if IsOpen then
  begin
    Done := Done + [Current];
  end;
  IsOpen := False;
end;

procedure TMissingRanges.Add(const ASpans: TArray<TAtlasPatchSpan>; ALine: Integer);
begin
  if IsOpen and Continues(ASpans, Current, ALine) then
  begin
    Current.Last := ALine;
    Exit;
  end;
  Close;
  Current.First := ALine;
  Current.Last := ALine;
  IsOpen := True;
end;

class function TAtlasPatchCoverage.Intersect(const ALines: TArray<TCoverageLine>;
  const ASpans: TArray<TAtlasPatchSpan>): TAtlasPatchUnit;
var
  mLine: TCoverageLine;
  mRanges: TMissingRanges;
begin
  Result := Default(TAtlasPatchUnit);
  mRanges := Default(TMissingRanges);
  for mLine in ALines do
  begin
    // Eine Zeile mit Code, die nicht geändert ist oder lief, beendet den offenen Bereich.
    if not InSpans(ASpans, mLine.Line - 1) then
    begin
      mRanges.Close;
    end
    else
    begin
      Inc(Result.Total);
      if mLine.Hits > 0 then
      begin
        Inc(Result.Covered);
        mRanges.Close;
      end
      else
      begin
        mRanges.Add(ASpans, mLine.Line - 1);
      end;
    end;
  end;
  mRanges.Close;
  Result.Missing := mRanges.Done;
end;

/// <summary>Mehr nicht abgedeckte Zeilen zuerst, bei Gleichstand nach Dateiname: eindeutig, auch wenn die
/// Sortierung nicht stabil ist.</summary>
function CompareUnits(const ALeft, ARight: TAtlasPatchUnit): Integer;
begin
  Result := (ARight.Total - ARight.Covered) - (ALeft.Total - ALeft.Covered);
  if Result = 0 then
  begin
    Result := CompareText(ALeft.FileName, ARight.FileName);
  end;
end;

class function TAtlasPatchCoverage.Measure(const AChanges: TAtlasPatchChanges; const ALines: TAtlasPatchReportLines;
  const ANewer: TAtlasPatchNewer): TAtlasPatchResult;
var
  mFile: TAtlasPatchFile;
  mLines: TArray<TCoverageLine>;
  mUnit: TAtlasPatchUnit;
  mUnits: TList<TAtlasPatchUnit>;
begin
  Result := Default(TAtlasPatchResult);
  mUnits := TList<TAtlasPatchUnit>.Create;
  try
    for mFile in AChanges.Files do
    begin
      if Length(mFile.Spans) = 0 then
      begin
        Continue;
      end;
      if not ALines(mFile.FileName, mLines) then
      begin
        Result.Unmeasured := Result.Unmeasured + [mFile.FileName];
        Continue;
      end;
      mUnit := Intersect(mLines, mFile.Spans);
      mUnit.FileName := mFile.FileName;
      mUnit.Stale := ANewer(mFile.FileName);
      Result.Stale := Result.Stale or mUnit.Stale;
      if mUnit.Total > 0 then
      begin
        mUnits.Add(mUnit);
        Inc(Result.Total, mUnit.Total);
        Inc(Result.Covered, mUnit.Covered);
      end;
    end;
    mUnits.Sort(TComparer<TAtlasPatchUnit>.Construct(CompareUnits));
    Result.Units := mUnits.ToArray;
  finally
    mUnits.Free;
  end;
end;

end.
