/// <summary>Was der Server zu einer Datei weiß, für die Leiste mit den Befundzahlen, als Contract.</summary>
/// <remarks>
/// Was der Server zu einer Datei weiß, für die Leiste mit den Befundzahlen (#2571), als Contract, damit die Verträge
/// des Abgleichs der Probleme (Atlas.Plugin.Problems.Contract.Sync) ihn führen dürfen; Atlas.Plugin.Lsp.UnitSummary
/// liest die Antwort von atlas.server.unitSummary und führt den Typ als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Lsp.Contract.UnitSummary;

interface

type
  /// <summary>Was der Server zu einer Datei weiß. Known = False: noch nicht gefragt, keine Antwort oder der Server
  /// hatte die Treffer des aktuellen Texts noch nicht (die Prüfung lief noch).</summary>
  TAtlasUnitFacts = record
    Known: Boolean;
    /// <summary>Sicher behebbare Befunde (source.fixAll).</summary>
    Fixable: Integer;
    /// <summary>Treffer, die die Baseline abzieht.</summary>
    Baselined: Integer;
    /// <summary>Bekannte Zahlen: AFixable sicher behebbare Befunde und ABaselined Treffer der Baseline.</summary>
    class function Create(AFixable, ABaselined: Integer): TAtlasUnitFacts; static;
  end;

implementation

class function TAtlasUnitFacts.Create(AFixable, ABaselined: Integer): TAtlasUnitFacts;
begin
  Result.Known := True;
  Result.Fixable := AFixable;
  Result.Baselined := ABaselined;
end;

end.
