unit Atlas.Plugin.Build.Steps;

// Ablauf eines Builds als Schritte (#2302), ohne Open Tools API: Jeder Teilnehmer der Compile-Ereignisse
// (Atlas.Plugin.Build.Events) darf nach seinem Lauf einen Schritt zurückmelden: Name in der Sprache der Oberfläche,
// Ergebnis, Kurztext, Dauer. Die Ereignisse sammeln sie in der Reihenfolge des Ablaufs, ergänzen den Compile und
// melden sie als steps in atlas/compileFinished an den Server (get_last_build). Teilnehmer ohne Rückmeldung
// erscheinen nicht.

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>Passed = ohne Befund, Finding = lief mit Befund weiter, Cancelled = hat den Build abgebrochen,
  /// Skipped = nicht gelaufen (wegen eines Abbruchs davor).</summary>
  TAtlasBuildStepResult = (Passed, Finding, Cancelled, Skipped);

  TAtlasBuildStep = record
    /// <summary>Feste Kennung ohne Sprache: runningProgram, tasks, gate, releaseGuard, compile, tests u. a.</summary>
    Id: string;
    /// <summary>Name in der Sprache der Oberfläche.</summary>
    Name: string;
    Result: TAtlasBuildStepResult;
    /// <summary>Ergebnis in Kurzform, z. B. „1 Fehler in uKasse.pas“.</summary>
    Text: string;
    /// <summary>Zusatz hinter dem Namen in Klammern, z. B. die Stufe „block“; '' ohne.</summary>
    Detail: string;
    /// <summary>Dauer in ms; kleiner null: Die Ereignisse messen die Dauer des Aufrufs.</summary>
    DurationMs: Int64;
    /// <summary>Erste Fundstelle (Datei, Zeile und Spalte 1-basiert); '' und 0 ohne.</summary>
    FileName: string;
    Line: Integer;
    Column: Integer;
    class function Make(const AId, AName: string; AResult: TAtlasBuildStepResult;
      const AText: string): TAtlasBuildStep; static;
    /// <summary>Hängt die Fundstelle an.</summary>
    function At(const AFileName: string; ALine, AColumn: Integer): TAtlasBuildStep;
    /// <summary>Hängt den Zusatz hinter dem Namen an.</summary>
    function WithDetail(const ADetail: string): TAtlasBuildStep;
    /// <summary>Hängt die Dauer an.</summary>
    function Took(ADurationMs: Int64): TAtlasBuildStep;
  end;

  TAtlasBuildSteps = TArray<TAtlasBuildStep>;

  TAtlasBuildStepList = class
  public const
    /// <summary>Kennung des Compile-Schritts, den die Ereignisse selbst ergänzen.</summary>
    cCompileId = 'compile';
  public
    /// <summary>passed, finding, cancelled, skipped.</summary>
    class function ResultName(AResult: TAtlasBuildStepResult): string; static;
    /// <summary>Stelle des ersten abbrechenden Schritts; -1 ohne Abbruch.</summary>
    class function CancellingIndex(const ASteps: TAtlasBuildSteps): Integer; static;
    /// <summary>Hat ein Schritt Befunde oder abgebrochen? Dann zeigt die Zusammenfassung den Ablauf auch bei
    /// build.summary aus.</summary>
    class function NeedsAttention(const ASteps: TAtlasBuildSteps): Boolean; static;
    /// <summary>Summe der gemessenen Dauern.</summary>
    class function TotalMs(const ASteps: TAtlasBuildSteps): Int64; static;
    /// <summary>Schritte als steps-Feld der Meldung an den Server: id, name, result, text, detail (nur gesetzt),
    /// durationMs (nur gemessen), file, line, column (nur mit Fundstelle).</summary>
    class function ToJson(const ASteps: TAtlasBuildSteps): TJSONArray; static;
  end;

implementation

class function TAtlasBuildStep.Make(const AId, AName: string; AResult: TAtlasBuildStepResult;
  const AText: string): TAtlasBuildStep;
begin
  Result := Default(TAtlasBuildStep);
  Result.Id := AId;
  Result.Name := AName;
  Result.Result := AResult;
  Result.Text := AText;
  Result.DurationMs := -1;
end;

function TAtlasBuildStep.At(const AFileName: string; ALine, AColumn: Integer): TAtlasBuildStep;
begin
  Result := Self;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := AColumn;
end;

function TAtlasBuildStep.WithDetail(const ADetail: string): TAtlasBuildStep;
begin
  Result := Self;
  Result.Detail := ADetail;
end;

function TAtlasBuildStep.Took(ADurationMs: Int64): TAtlasBuildStep;
begin
  Result := Self;
  Result.DurationMs := ADurationMs;
end;

{ TAtlasBuildStepList }

class function TAtlasBuildStepList.ResultName(AResult: TAtlasBuildStepResult): string;
const
  cNames: array[TAtlasBuildStepResult] of string = ('passed', 'finding', 'cancelled', 'skipped');
begin
  Result := cNames[AResult];
end;

class function TAtlasBuildStepList.CancellingIndex(const ASteps: TAtlasBuildSteps): Integer;
begin
  for Result := 0 to High(ASteps) do
  begin
    if ASteps[Result].Result = TAtlasBuildStepResult.Cancelled then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasBuildStepList.NeedsAttention(const ASteps: TAtlasBuildSteps): Boolean;
var
  mStep: TAtlasBuildStep;
begin
  Result := False;
  for mStep in ASteps do
  begin
    if mStep.Result in [TAtlasBuildStepResult.Finding, TAtlasBuildStepResult.Cancelled] then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasBuildStepList.TotalMs(const ASteps: TAtlasBuildSteps): Int64;
var
  mStep: TAtlasBuildStep;
begin
  Result := 0;
  for mStep in ASteps do
  begin
    if mStep.DurationMs > 0 then
    begin
      Inc(Result, mStep.DurationMs);
    end;
  end;
end;

class function TAtlasBuildStepList.ToJson(const ASteps: TAtlasBuildSteps): TJSONArray;
var
  mStep: TAtlasBuildStep;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mStep in ASteps do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('id', mStep.Id);
    mItem.AddPair('name', mStep.Name);
    mItem.AddPair('result', ResultName(mStep.Result));
    mItem.AddPair('text', mStep.Text);
    if mStep.Detail <> '' then
    begin
      mItem.AddPair('detail', mStep.Detail);
    end;
    if mStep.DurationMs >= 0 then
    begin
      mItem.AddPair('durationMs', TJSONNumber.Create(mStep.DurationMs));
    end;
    if mStep.FileName <> '' then
    begin
      mItem.AddPair('file', mStep.FileName);
      mItem.AddPair('line', TJSONNumber.Create(mStep.Line));
      mItem.AddPair('column', TJSONNumber.Create(mStep.Column));
    end;
    Result.AddElement(mItem);
  end;
end;

end.
