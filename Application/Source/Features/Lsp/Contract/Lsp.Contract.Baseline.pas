/// <summary>Vertrag der Befehle zur Baseline (#97, #530, #2602): geprüfte Dateien, Dateizugriff und das Schreiben der
/// Baseline für eine Regel.</summary>
unit Lsp.Contract.Baseline;

interface

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Metrics;

type
  /// <summary>Eine geprüfte Datei: Pfad relativ zum Arbeitsbereich wie im Editor, Text und Regeltreffer ohne
  /// Baseline.</summary>
  TLspBaselineCheck = record
    RelativePath: string;
    Text: string;
    Findings: TArray<TRuleFinding>;
  end;

  /// <summary>Prüft AFileName wie der Editor; False, wenn die Datei nicht lesbar ist.</summary>
  TLspBaselineCheckFunc = reference to function(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;

  /// <summary>Prüfung einzelner Dateien für die Befehle zur Baseline; setzt der Host um.</summary>
  ILspBaselineCheckSource = interface
    ['{A41D7C0E-5B83-4F26-9E1A-73C8D05B62F9}']
    /// <summary>Prüft AFileName wie der Editor; False, wenn die Datei nicht lesbar ist oder zu keinem Ordner
    /// gehört.</summary>
    function CheckFor(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
  end;

  TLspBaselineExists = reference to function(const AFileName: string): Boolean;

  TLspBaselineRead = reference to function(const AFileName: string; out AText: string): Boolean;

  TLspBaselineWrite = reference to procedure(const AFileName, AText: string);

  /// <summary>Benennt AFileName in AFileName + '.defekt' um (eine ältere wird ersetzt); ATarget = neuer Name.
  /// False, wenn es nicht ging.</summary>
  TLspBaselineSetAside = reference to function(const AFileName: string; out ATarget: string): Boolean;

  /// <summary>Dateizugriffe des Befehls; volle Pfade.</summary>
  TLspBaselineFiles = record
    Exists: TLspBaselineExists;
    Read: TLspBaselineRead;
    /// <summary>Soll atomar ersetzen: Der Arbeitsbereich liest die Datei, sobald sich ihr Zeitstempel ändert.
    /// </summary>
    Write: TLspBaselineWrite;
    /// <summary>Unbrauchbare bisherige Baseline beiseitelegen. nil: Sie wird ersetzt.</summary>
    SetAside: TLspBaselineSetAside;
    /// <summary>Nach dem Schreiben mit dem vollen Pfad der Datei; nil: Niemand hört zu.</summary>
    Written: TProc<string>;
  end;

  /// <summary>Baseline aller Treffer (#97): Befehl atlas.updateBaseline; für eine einzelne Regel schreibt sie auch der
  /// Probelauf (#2602).</summary>
  ILspBaseline = interface(IServerCommandFeature)
    ['{3E7A1C95-6D24-4B8F-9C03-D15F82A7B46E}']
    /// <summary>Prüft ASource.Files mit ACheck, schreibt die Baseline in ASource.Root und liefert die Antwort als
    /// JSON-Text. ACheck liefert die Treffer der Regel ARuleId (z. B. unter einem überlagerten Eintrag); ihre
    /// bisherigen Einträge werden ersetzt, alle übrigen bleiben. Löst EJsonRpcError aus, wenn es keine Dateien
    /// gibt.</summary>
    function UpdateRule(const ASource: TLspMetricsSource; const ARuleId: string;
      const ACheck: TLspBaselineCheckFunc): string;
  end;

implementation

end.
