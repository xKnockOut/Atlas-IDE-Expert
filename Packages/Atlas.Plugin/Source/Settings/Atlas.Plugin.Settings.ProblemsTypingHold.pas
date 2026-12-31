/// <summary>Werte von problems.typingHoldMs und problems.typingHoldSeverity: neue Befunde beim Tippen
/// zurückhalten.</summary>
/// <remarks>
/// Werte der Einstellungen problems.typingHoldMs (0 = aus, bis 30000 ms) und problems.typingHoldSeverity (#2573):
/// Wie lange neue Befunde in der gerade getippten Routine zurückgehalten werden und welche (nur Hinweise oder
/// Hinweise und Warnungen; Fehler nie). Ohne VCL und Open Tools API; wann etwas zurückgehalten wird, entscheidet
/// Atlas.Plugin.Problems.Internals.TypingHold.
/// </remarks>
unit Atlas.Plugin.Settings.ProblemsTypingHold;

interface

type
  {$SCOPEDENUMS ON}
  TAtlasTypingHoldSeverity = (Hints, HintsAndWarnings);
  {$SCOPEDENUMS OFF}

  TAtlasTypingHoldSetting = record
  public const
    cDefaultMs = 2000;
    cMaxMs = 30000;
    /// <summary>Werte von problems.typingHoldSeverity in der Reihenfolge von TAtlasTypingHoldSeverity.</summary>
    cValues: array[TAtlasTypingHoldSeverity] of string = ('hints', 'hintsAndWarnings');
  public
    /// <summary>Art zu AValue (Groß-/Kleinschreibung egal); Unbekanntes = Hinweise und Warnungen.</summary>
    class function Parse(const AValue: string): TAtlasTypingHoldSeverity; static;
    /// <summary>AValue als gültiger Wert von problems.typingHoldSeverity.</summary>
    class function Normalize(const AValue: string): string; static;
    /// <summary>AMs auf 0 (aus) bis 30000 begrenzt.</summary>
    class function ClampMs(AMs: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

{ TAtlasTypingHoldSetting }

class function TAtlasTypingHoldSetting.Parse(const AValue: string): TAtlasTypingHoldSeverity;
var
  mSeverity: TAtlasTypingHoldSeverity;
begin
  for mSeverity := Low(TAtlasTypingHoldSeverity) to High(TAtlasTypingHoldSeverity) do
  begin
    if SameText(Trim(AValue), cValues[mSeverity]) then
    begin
      Exit(mSeverity);
    end;
  end;
  Result := TAtlasTypingHoldSeverity.HintsAndWarnings;
end;

class function TAtlasTypingHoldSetting.Normalize(const AValue: string): string;
begin
  Result := cValues[Parse(AValue)];
end;

class function TAtlasTypingHoldSetting.ClampMs(AMs: Integer): Integer;
begin
  Result := EnsureRange(AMs, 0, cMaxMs);
end;

end.
