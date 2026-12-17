/// <summary>Profil eines Laufs (#2057) als Werttypen für Verträge (#3093): Rahmen, Stapel und Profil führen Contracts
/// des Debuggers in ihren Signaturen. Sammeln, Lesen, Schreiben und Ablage bleiben in Atlas.Text.Profile (dort auch als
/// Alias).</summary>
unit Atlas.Text.Profile.Contract;

interface

type
  /// <summary>Eine aufgelöste Stelle: Routine, Unit, Datei und Zeile (0 = ohne); IsLibrary für RTL/VCL usw.
  /// </summary>
  TAtlasProfileFrame = record
    Routine: string;
    UnitName: string;
    FileName: string;
    Line: Integer;
    IsLibrary: Boolean;
    /// <summary>Schlüssel für das Zusammenfassen gleicher Rahmen.</summary>
    function Key: string;
  end;

  /// <summary>Ein Aufrufstapel als Indizes in TAtlasProfile.Frames (0 = innerster) und wie oft er vorkam.</summary>
  TAtlasProfileStack = record
    Frames: TArray<Integer>;
    Count: Integer;
  end;

  TAtlasProfile = record
    ProgramName: string;
    Project: string;
    Platform: string;
    StartedAt: TDateTime;
    DurationMs: Int64;
    IntervalMs: Integer;
    /// <summary>Proben, in denen ein Thread gerechnet hat (Summe der Count aller Stapel).</summary>
    Samples: Integer;
    Frames: TArray<TAtlasProfileFrame>;
    Stacks: TArray<TAtlasProfileStack>;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasProfileFrame }

function TAtlasProfileFrame.Key: string;
begin
  Result := Routine + #1 + FileName + #1 + IntToStr(Line);
end;

end.
