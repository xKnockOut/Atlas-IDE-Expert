/// <summary>Was die Sitzung des Selbsttests vom Fenster „Atlas-Selbsttest“ braucht, ohne VCL.</summary>
/// <remarks>
/// Was die Sitzung des Selbsttests vom Fenster „Atlas-Selbsttest“ braucht (#3638), ohne VCL: Der Frame setzt die
/// Schnittstelle um, die Sitzung bedient sie (und ein Test mit einer Attrappe). Das Fenster meldet seine Ereignisse
/// über die Methodenreferenzen von TAtlasSelfTestHandlers.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.View;

interface

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  /// <summary>Ereignisse des Fensters; die Sitzung setzt sie. Index: Index des Szenarios in der Liste der Szenarien.
  /// </summary>
  TAtlasSelfTestHandlers = record
    OnRunAll: TProc;
    OnRunFailed: TProc;
    OnRunSelected: TProc;
    OnSaveReport: TProc;
    OnStop: TProc;
    /// <summary>Ein anderer Szenariensatz wurde gewählt (Index in der Liste der Sätze).</summary>
    OnSet: TProc<Integer>;
    /// <summary>Enter oder Doppelklick auf ein Szenario: zur Stelle in der Datei des Szenarios.</summary>
    OnOpenLocation: TProc<Integer>;
    /// <summary>F4: Szenariodatei öffnen.</summary>
    OnOpenFile: TProc<Integer>;
  end;

  IAtlasSelfTestView = interface
    ['{C3D0B6E4-7A12-4E5F-8B9A-1F2E3D4C5B6A}']
    /// <summary>Methodenreferenzen der Sitzung für Knöpfe, Satzwahl und Sprünge zu Szenarien.</summary>
    procedure SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
    /// <summary>Szenariensätze zur Wahl (Beschriftung mit Anzahl) und der gewählte (-1 ohne).</summary>
    procedure SetSets(const ACaptions: TArray<string>; AIndex: Integer);
    /// <summary>Szenarien und ihre Ergebnisse (gleicher Index; fehlende gelten als nicht gelaufen) zeigen; Auswahl,
    /// Aufklappzustand und Bildlauf bleiben erhalten.</summary>
    procedure SetScenarios(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>);
    /// <summary>Text der Statuszeile setzen.</summary>
    procedure SetStatus(const AStatus: string);
    /// <summary>Meldungszeile oben; leerer Text blendet sie aus.</summary>
    procedure SetMessage(const AText: string);
    /// <summary>Während eines Laufs: Ausführen-Knöpfe gesperrt, „Anhalten“ sichtbar.</summary>
    procedure SetRunning(ABusy: Boolean);
    /// <summary>Indizes der gewählten Szenarien (bei einem Bereich die gezeigten darunter), ohne doppelte.</summary>
    function SelectedScenarios: TArray<Integer>;
    /// <summary>Index des Szenarios mit dem Fokus; -1 bei einem Bereich oder ohne.</summary>
    function FocusedScenario: Integer;
  end;

implementation

end.
