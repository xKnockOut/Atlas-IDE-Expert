/// <summary>Ergebnis eines Builds aus der IDE (#527, #528) mit Meldungen und Ablauf.</summary>
/// <remarks>
/// Reine Werte: Atlas.Common.Compiler.IdeBuild füllt sie aus den Meldungen des IDE-Plugins, Server und MCP-Werkzeuge
/// lesen sie.</remarks>
unit Atlas.Common.Compiler.Contract.IdeBuild;

interface

uses
  Atlas.Common.Compiler.Contract;

type
  /// <summary>Ein Schritt im Ablauf eines Builds (#2302); Result: passed, finding, cancelled, skipped.</summary>
  TIdeBuildStep = record
    Id: string;
    Name: string;
    Result: string;
    Text: string;
    /// <summary>Zusatz hinter dem Namen, z. B. die Stufe „block“; '' ohne.</summary>
    Detail: string;
    /// <summary>Dauer in ms; -1 = nicht gemessen.</summary>
    DurationMs: Int64;
    /// <summary>Erste Fundstelle, Zeile und Spalte 1-basiert; '' und 0 ohne.</summary>
    FileName: string;
    Line: Integer;
    Column: Integer;
    /// <summary>Schritt mit Kennung, Name, Ergebnis und Text; DurationMs -1 (Dauer unbekannt).</summary>
    class function Make(const AId, AName, AResult, AText: string): TIdeBuildStep; static;
  end;

  /// <summary>Ergebnis eines Builds aus der IDE mit seinen Meldungen und Schritten.</summary>
  TIdeBuild = record
    /// <summary>False, solange kein Build bekannt ist.</summary>
    Known: Boolean;
    Project: string;
    Kind: string;
    Configuration: string;
    Platform: string;
    Success: Boolean;
    DurationMs: Int64;
    FinishedAt: TDateTime;
    Messages: TArray<TCompilerMessage>;
    /// <summary>Wer den Build angestoßen hat: '' = Benutzer, "mcp" = ein KI-Assistent über build_project
    /// (#261).</summary>
    RequestedBy: string;
    /// <summary>Ein Teilnehmer vor dem Compile hat den Build abgebrochen (#2302); Reason nennt den Grund.</summary>
    Cancelled: Boolean;
    Reason: string;
    Steps: TArray<TIdeBuildStep>;
  end;

implementation

{ TIdeBuildStep }

class function TIdeBuildStep.Make(const AId, AName, AResult, AText: string): TIdeBuildStep;
begin
  Result := Default(TIdeBuildStep);
  Result.Id := AId;
  Result.Name := AName;
  Result.Result := AResult;
  Result.Text := AText;
  Result.DurationMs := -1;
end;

end.
