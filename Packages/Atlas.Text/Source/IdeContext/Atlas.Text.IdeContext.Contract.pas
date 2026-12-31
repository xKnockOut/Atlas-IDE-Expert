/// <summary>Zustand der IDE für KI-Assistenten (#2050, get_ide_context) als Datensätze.</summary>
/// <remarks>
/// Gemeinsam für Plugin und Server; Format, Lesen und Schreiben der Datei stehen in Atlas.Text.IdeContext.</remarks>
unit Atlas.Text.IdeContext.Contract;

interface

type
  /// <summary>Meldung des letzten Builds.</summary>
  TIdeContextMessage = record
    FileName: string;
    /// <summary>Ab 1; 0 = ohne.</summary>
    Line: Integer;
    Column: Integer;
    /// <summary>"error", "warning", "hint" oder "fatal".</summary>
    Severity: string;
    Code: string;
    Text: string;
  end;

  /// <summary>Datei und Cursor im oberen Editor.</summary>
  TIdeContextEditor = record
    Known: Boolean;
    FileName: string;
    /// <summary>Ab 1.</summary>
    Line: Integer;
    Column: Integer;
    Modified: Boolean;
    /// <summary>Qualifizierter Name der Methode am Cursor aus der Gliederung; '' ohne.</summary>
    Method: string;
  end;

  /// <summary>Auswahl im oberen Editor.</summary>
  TIdeContextSelection = record
    Known: Boolean;
    /// <summary>Ab 1.</summary>
    StartLine: Integer;
    StartColumn: Integer;
    EndLine: Integer;
    EndColumn: Integer;
    /// <summary>Zeichen der ganzen Auswahl.</summary>
    Length: Integer;
    Text: string;
    Truncated: Boolean;
    /// <summary>Text abgeschaltet (assistants.context.selection aus).</summary>
    TextOmitted: Boolean;
  end;

  /// <summary>Aktives Projekt.</summary>
  TIdeContextProject = record
    FileName: string;
    Configuration: string;
    Platform: string;
    Group: string;
  end;

  /// <summary>Letzter Build mit seinen Meldungen.</summary>
  TIdeContextBuild = record
    Known: Boolean;
    Project: string;
    Kind: string;
    Success: Boolean;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
    FinishedAtUtc: TDateTime;
    /// <summary>Nur beim Lesen gesetzt: FinishedAtUtc in Ortszeit.</summary>
    FinishedAtLocal: TDateTime;
    Messages: TArray<TIdeContextMessage>;
  end;

  /// <summary>Zustand der IDE zu einem Zeitpunkt.</summary>
  TIdeContext = record
    Pid: Cardinal;
    AtUtc: TDateTime;
    /// <summary>Nur beim Lesen gesetzt: AtUtc in Ortszeit.</summary>
    AtLocal: TDateTime;
    Editor: TIdeContextEditor;
    Selection: TIdeContextSelection;
    Project: TIdeContextProject;
    Build: TIdeContextBuild;
    Tabs: TArray<string>;
  end;

implementation

end.
