/// <summary>Fenster ohne eigene Entscheidung hinter IAtlasTestsDialogs: langsamste Tests, Benchmark, Spuren,
/// Verursacher und Testauswahl.</summary>
/// <remarks>
/// Fenster ohne eigene Entscheidung hinter IAtlasTestsDialogs: langsamste Tests (#1772), Benchmark (#2622), Spuren
/// (#2625), Suche nach dem Verursacher (#2400) und Testauswahl (#2644). Aus
/// Atlas.IDE.Tests.Testing.Hosting.Dialogs gelöst, damit deren uses-Klausel nicht
/// mit jedem Fenster wächst. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ViewDialogs;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.PickTests;

type
  TAtlasTestsViewDialogs = class
  public
    /// <summary>Langsamste Tests zeigen; Index der gewählten Zeile, sonst -1.</summary>
    class function Slowest(const AList: TAtlasTestSlowList): Integer; static;
    /// <summary>Tests wählen; True mit „Übernehmen“, APick.Chosen ist dann die Wahl.</summary>
    class function PickTests(var APick: TAtlasTestPickList): Boolean; static;
    /// <summary>Ergebnis einer Benchmark-Messung zeigen.</summary>
    class procedure Benchmark(const AView: TAtlasBenchmarkView); static;
    /// <summary>Spuren zeigen; Index der Zeile, zu deren Fixture gesprungen werden soll, sonst -1.</summary>
    class function Traces(const AView: TAtlasTraceView; const ARemove: TAtlasTraceRemoveFunc): Integer; static;
    /// <summary>Ergebnis der Suche nach dem Verursacher zeigen; die Wahl und der gewählte Verursacher.</summary>
    class function Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice; static;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Hosting.BenchmarkDialog,
  Atlas.IDE.Tests.Testing.Hosting.TracesDialog,
  Atlas.IDE.Tests.Testing.Hosting.BisectDialog,
  Atlas.IDE.Tests.Testing.Hosting.PickTestsDialog,
  Atlas.IDE.Tests.Testing.Hosting.SlowestDialog;

{ TAtlasTestsViewDialogs }

class function TAtlasTestsViewDialogs.Slowest(const AList: TAtlasTestSlowList): Integer;
begin
  Result := TAtlasTestsSlowestDialog.Execute(AList);
end;

class function TAtlasTestsViewDialogs.PickTests(var APick: TAtlasTestPickList): Boolean;
begin
  Result := TAtlasTestsPickDialog.Execute(APick);
end;

class procedure TAtlasTestsViewDialogs.Benchmark(const AView: TAtlasBenchmarkView);
begin
  TAtlasTestsBenchmarkDialog.Execute(AView);
end;

class function TAtlasTestsViewDialogs.Traces(const AView: TAtlasTraceView;
  const ARemove: TAtlasTraceRemoveFunc): Integer;
begin
  Result := TAtlasTestsTracesDialog.Execute(AView, ARemove);
end;

class function TAtlasTestsViewDialogs.Bisect(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice;
begin
  Result := TAtlasTestsBisectDialog.Execute(AInfo, ACulprit);
end;

end.
