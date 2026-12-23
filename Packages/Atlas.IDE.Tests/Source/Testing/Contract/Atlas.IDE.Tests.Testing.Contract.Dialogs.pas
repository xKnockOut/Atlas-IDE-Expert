/// <summary>Dialoge des Features Testing: Die Abläufe öffnen ihre Fenster nur über IAtlasTestsDialogs.</summary>
/// <remarks>
/// Dialoge des Features Testing (#3093): Die Abläufe öffnen ihre Fenster nur über IAtlasTestsDialogs. Die Fenster
/// stehen in Atlas.IDE.Tests.Testing.Hosting.Dialogs; die Shell gibt sie über TAtlasTestsHost weiter. Ohne Fenster
/// (Modul abgemeldet) bricht jeder Dialog ab. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Dialogs;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Contract.CaseTable,
  Atlas.IDE.Tests.Testing.Contract.Compare,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Contract.Lists,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.IDE.Tests.Testing.Contract.Traces;

type
{$SCOPEDENUMS ON}
  /// <summary>Antwort auf den Dialog der Grenzfälle.</summary>
  TAtlasBoundaryAnswer = (
    /// <summary>Abgebrochen.</summary>
    Cancel,
    /// <summary>Gewählte Fälle übernehmen.</summary>
    Apply,
    /// <summary>Übernehmen und das heutige Ergebnis als Erwartung eintragen.</summary>
    ApplyToday);
{$SCOPEDENUMS OFF}

  IAtlasTestsDialogs = interface
    ['{B700180E-B2EC-425F-8D67-F9A58B2BC936}']
    /// <summary>Erwartet und erhalten von ATest nebeneinander; AActual für „Kopieren“.</summary>
    procedure Compare(const ATest, AActual: string; const AResult: TAtlasCompareResult);
    /// <summary>Freigegeben und erhalten von ATest nebeneinander, mit Übernehmen und Sprung zum Test.</summary>
    function CompareApproval(const ATest, AReceived: string;
      const AResult: TAtlasCompareResult): TAtlasTestsCompareChoice;
    /// <summary>Test aus dem Halt im Debugger; True mit „Test anlegen“, Auswahl dann in ADescription und
    /// AChoice. ALocation ist „Datei:Zeile“ des Halts.</summary>
    function FromDebugStop(var ADescription: TAtlasStopDescription; var AChoice: TAtlasStopChoice;
      const ALocation: string): Boolean;
    /// <summary>Lecksuche einrichten; True mit „Einrichten“.</summary>
    function LeakSetup(const AInfo: TAtlasLeakSetupInfo; out AChoice: TAtlasLeakChoice;
      out AFileReport: Boolean): Boolean;
    /// <summary>Langsamste Tests; Index der gewählten Zeile in AList.Rows, sonst -1.</summary>
    function Slowest(const AList: TAtlasTestSlowList): Integer;
    /// <summary>Ergebnis einer Benchmark-Messung (#2622): Tabelle mit Median, Streuung und Vergleich.</summary>
    procedure Benchmark(const AView: TAtlasBenchmarkView);
    /// <summary>Spuren der Tests (#2625): Liste je Fixture mit „Zur Fixture“ und „Spuren entfernen …“ (ARemove
    /// liefert die Sicht nach der Rückfrage). Index der Zeile, zu deren Fixture gesprungen werden soll, sonst -1;
    /// er gilt für die zuletzt gezeigte Sicht.</summary>
    function Traces(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer;
    /// <summary>Ergebnis der Suche nach dem Verursacher (#2400); die Wahl, bei „Zum Verursacher“ mit dem Index des
    /// gewählten Verursachers in AInfo.Culprits (ACulprit). Ohne Fenster: Close.</summary>
    function Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice;
    /// <summary>Grenzfälle wählen; ATodayLocked sperrt „Heutiges Ergebnis“ (kein Testprojekt). Die gewählten
    /// Fälle in ACases.</summary>
    function BoundaryCases(const ASuggestion: TAtlasBoundarySuggestion; ATodayLocked: Boolean;
      out ACases: TArray<TAtlasBoundaryCase>): TAtlasBoundaryAnswer;
    /// <summary>Fenster der Fall-Tabelle (noch nicht gezeigt); nil ohne Fenster.</summary>
    function CaseTable(const ATable: TAtlasTestCaseTable;
      const AHooks: TAtlasTestCaseTableHooks): IAtlasTestCaseTableView;
    /// <summary>Testliste bearbeiten (ANew: neu anlegen); ATaken sind die Namen der anderen Listen, ACategories
    /// die Kategorien zur Auswahl. True mit OK, AList dann geändert.</summary>
    function EditList(var AList: TAtlasTestList; ANew: Boolean; const ATaken, ACategories: TArray<string>): Boolean;
    /// <summary>Anzahl für „N-mal ausführen …“ (#1782) erfragen, vorbelegt mit ADefault; AMin und AMax nennt
    /// die Frage. False, wenn der Benutzer abbricht; AText ist die Eingabe (prüft der Aufrufer).</summary>
    function AskRepeatCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean;
    /// <summary>Testunit aus ANames wählen (Unitnamen), vorgewählt AIndex; True mit OK, AIndex dann die Wahl.
    /// </summary>
    function ChooseTestUnit(const ANames: TArray<string>; var AIndex: Integer): Boolean;
    /// <summary>Mehrere Tests nach Namen wählen (#2644). True mit „Übernehmen“, APick.Chosen ist dann die Wahl.
    /// Mit APick.Load holt das Fenster die Zeilen, während es offen ist; kommen keine, schließt es sich. APick nennt
    /// danach die geholten Zeilen, Load ist nil, sobald sie da sind.</summary>
    function PickTests(var APick: TAtlasTestPickList): Boolean;
    /// <summary>Bericht der Testabdeckung wählen; ALoaded ist der geladene ('' ohne, dann Ordner des aktiven
    /// Projekts). True mit OK, APath dann die Wahl.</summary>
    function ChooseCoverageReport(const ALoaded: string; out APath: string): Boolean;
    /// <summary>Kontextmenü mit ACaptions ('-' Trennlinie, '&amp;' wörtlich) an APoint (Bildschirm); AEnabled je
    /// Eintrag (fehlt: an). AChosen bekommt den Index des gewählten Eintrags, auch nach der Rückkehr.</summary>
    procedure PopupMenu(const APoint: TPoint; const ACaptions: TArray<string>; const AEnabled: TArray<Boolean>;
      const AChosen: TProc<Integer>);
  end;

implementation

end.
