/// <summary>Contract des Framework-Features Architecture: Optionen des Uses-Graphen.</summary>
unit Atlas.Common.Architecture.Contract;

interface

type
  TUsesGraphOptions = record
    /// <summary>Bibliotheks-Units (RTL, VCL, Suchpfade) als Knoten aufnehmen.</summary>
    IncludeLibrary: Boolean;
    /// <summary>Globs auf Unit-Name oder Pfad relativ zu Root (z. B. "Tests/**", "*.Tests").</summary>
    Exclude: TArray<string>;
    Root: string;
    /// <summary>Namensräume des Projekts für Namen ohne Präfix (System, Vcl, Winapi …).</summary>
    Namespaces: TArray<string>;
    /// <summary>Ohne Bibliotheks-Units, ohne Ausschlüsse, ohne Root und ohne Namensräume.</summary>
    class function Default: TUsesGraphOptions; static;
  end;

implementation

{ TUsesGraphOptions }

class function TUsesGraphOptions.Default: TUsesGraphOptions;
begin
  Result.IncludeLibrary := False;
  Result.Exclude := nil;
  Result.Root := '';
  Result.Namespaces := nil;
end;

end.
