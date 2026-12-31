/// <summary>Ausschlussmuster der Konfiguration („exclude“, „index.exclude“) auf einen Pfad anwenden.</summary>
unit Atlas.Common.Configuration.Exclusions;

interface

type
  /// <summary>Vergleicht Pfade mit den Ausschlussmustern aus TServerSettings.</summary>
  TExclusions = class
  public
    /// <summary>True, wenn APath auf eines der Muster passt. Muster aus Exclude gelten relativ zum Ordner der
    /// Konfiguration; "/" und "\" sind gleich, Groß-/Kleinschreibung zählt nicht.</summary>
    class function Contains(const APatterns: TArray<string>; const APath: string): Boolean; static;
  end;

implementation

uses
  Atlas.Text.Glob;

{ TExclusions }

class function TExclusions.Contains(const APatterns: TArray<string>; const APath: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in APatterns do
  begin
    if TTextGlob.Matches(mPattern, APath) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
