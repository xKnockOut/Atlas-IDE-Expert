/// <summary>Vertrag des Features Build: ein Schritt im Ablauf eines Builds und sein Ergebnis.</summary>
/// <remarks>
/// Schritte eines Builds (#2302), wie sie ein Teilnehmer der Compile-Ereignisse zurückmeldet
/// (IAtlasCompileParticipant.StepReport). Liste, JSON und Ablauf je Projekt stehen in Atlas.Plugin.Build.Steps, das die
/// Typen als Alias weiterführt.</remarks>
unit Atlas.Plugin.Build.Contract.Steps;

interface

{$SCOPEDENUMS ON}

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
    /// <summary>Schritt AId mit Namen AName, Ergebnis AResult und Kurztext AText; ohne Dauer (die Ereignisse messen
    /// sie).</summary>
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

implementation

{ TAtlasBuildStep }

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

end.
