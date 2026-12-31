/// <summary>Vertrag des Dialogs „Befehl auf mehrere Issues“ (#3804): Auswahl, Sitzung und Fenster.</summary>
/// <remarks>
/// Der Dialog zeigt nur und fragt nach; prüfen und schreiben lässt er die
/// Sitzung, die im Hintergrund arbeitet und im Hauptthread antwortet. Die
/// Rückfrage stellt der Dialog, bevor er Run ruft: Ohne Ja schreibt nichts.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.BulkDialog;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
  /// <summary>Ein ausgewähltes Issue.</summary>
  TAtlasBulkIssue = record
    /// <summary>Kennung, z. B. ATL-12 oder #12.</summary>
    Key: string;
    /// <summary>Titel des Issues.</summary>
    Title: string;
    /// <summary>Issue AKey mit dem Titel ATitle.</summary>
    class function Create(const AKey, ATitle: string): TAtlasBulkIssue; static;
  end;

  /// <summary>Worauf der Befehl wirken soll.</summary>
  TAtlasBulkRequest = record
    /// <summary>Name der Abfrage, aus der die Auswahl stammt; '' ohne.</summary>
    Source: string;
    /// <summary>Tracker und Projekt aller Issues.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Ausgewählte Issues, jede Kennung einmal; auch mehr als cAtlasBulkMaxIssues.</summary>
    Issues: TArray<TAtlasBulkIssue>;
  end;

  /// <summary>Nimmt das Ergebnis einer Prüfung entgegen.</summary>
  TAtlasCommandCheckProc = reference to procedure(const ACheck: TAtlasCommandCheck);

  /// <summary>Nimmt das Ergebnis des Issues an der Stelle AIndex (ab 0) des Laufs entgegen.</summary>
  TAtlasBulkStepProc = reference to procedure(AIndex: Integer; const AItem: TAtlasBulkItem);

  /// <summary>Nimmt die Ergebnisse aller Issues eines Laufs entgegen, in seiner Reihenfolge.</summary>
  TAtlasBulkDoneProc = reference to procedure(const AItems: TArray<TAtlasBulkItem>);

  /// <summary>Prüft und schreibt für einen Dialog; antwortet im Hauptthread.</summary>
  IAtlasBulkSession = interface
    ['{5D1E7B40-93C6-4F28-A7D5-0B8E62F4C913}']
    /// <summary>Prüft ACommand mit Einfügemarke ACaret (ab 0) für AKeys, ohne etwas zu ändern. Eine frühere Prüfung
    /// endet ohne Antwort. Antwortet der Tracker nicht, steht der Grund in Problem.</summary>
    procedure Check(const AKeys: TArray<string>; const ACommand: string; ACaret: Integer;
      const ADone: TAtlasCommandCheckProc);
    /// <summary>Verwirft die laufende Prüfung; ihre Antwort kommt nicht mehr an.</summary>
    procedure CancelCheck;
    /// <summary>Wendet den geprüften Befehl ACheck der Reihe nach auf AKeys an. AStep meldet jedes begonnene Issue,
    /// ADone kommt genau einmal, auch nach Halt und wenn das Modul geht. Gilt ACheck nicht oder läuft schon ein
    /// Befehl, gilt keines als begonnen.</summary>
    procedure Run(const AKeys: TArray<string>; const ACheck: TAtlasCommandCheck; const AStep: TAtlasBulkStepProc;
      const ADone: TAtlasBulkDoneProc);
    /// <summary>Beendet den Lauf nach dem Issue, das gerade geschrieben wird.</summary>
    procedure Halt;
    /// <summary>Warum der Tracker AItem abgelehnt hat bzw. was offen ist; '' bei einem geänderten und bei einem
    /// nicht begonnenen.</summary>
    function Reason(const AItem: TAtlasBulkItem): string;
  end;

  /// <summary>Was der geschlossene Dialog hinterlässt.</summary>
  TAtlasBulkResult = record
    /// <summary>Kennungen, die ausgewählt bleiben: alles, was der Tracker nicht geändert hat.</summary>
    Stay: TArray<string>;
    /// <summary>Ergebnis in einem Satz, z. B. „2 geändert, 1 abgelehnt. …“; '' ohne Lauf.</summary>
    Summary: string;
    /// <summary>Ergebnis ohne Lauf: Alle AIssues bleiben ausgewählt.</summary>
    class function Untouched(const AIssues: TArray<TAtlasBulkIssue>): TAtlasBulkResult; static;
  end;

  /// <summary>Öffnet den Dialog.</summary>
  IAtlasBulkDialogs = interface
    ['{E92A4C07-6B1D-4835-8F3E-71D0C5A9B264}']
    /// <summary>Zeigt den Dialog zu ARequest modal; liefert, was ausgewählt bleibt, und das Ergebnis.</summary>
    function Execute(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession): TAtlasBulkResult;
  end;

implementation

{ TAtlasBulkIssue }

class function TAtlasBulkIssue.Create(const AKey, ATitle: string): TAtlasBulkIssue;
begin
  Result.Key := AKey;
  Result.Title := ATitle;
end;

{ TAtlasBulkResult }

class function TAtlasBulkResult.Untouched(const AIssues: TArray<TAtlasBulkIssue>): TAtlasBulkResult;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasBulkResult);
  SetLength(Result.Stay, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    Result.Stay[mIndex] := AIssues[mIndex].Key;
  end;
end;

end.
