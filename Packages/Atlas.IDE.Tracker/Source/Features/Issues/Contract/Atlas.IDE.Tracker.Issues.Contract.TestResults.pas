/// <summary>Vertrag der Kachel „Testergebnisse“: Zeilen, Fehlschläge, Ansicht und Aktionen der Kachel.</summary>
/// <remarks>
/// Die Ansicht (#763, #1443) berechnet Atlas.IDE.Tracker.Issues.Internals.TestResults, die Quelle ist
/// Atlas.IDE.Tracker.Issues.Providers.TestResults, gezeichnet wird in Atlas.IDE.Tracker.Issues.Hosting.TestResults. Die
/// Aktionen der Kachel (IAtlasTestResultsActions) setzt die Shell um.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.TestResults;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Contract.Summary;

type
{$SCOPEDENUMS ON}
  /// <summary>Ampel: Unknown grau, Passed grün, Warning gelb, Failed rot.</summary>
  TAtlasTestLevel = (Unknown, Passed, Warning, Failed);
  TAtlasTestMismatch = (None, LocalGreenServerRed, LocalRedServerGreen);
{$SCOPEDENUMS OFF}

  TAtlasTestRow = record
    /// <summary>Projektdatei; Schlüssel der Auswahl.</summary>
    Project: string;
    /// <summary>Name des Testprojekts, sonst des Projekts, ohne Endung.</summary>
    Name: string;
    /// <summary>Testprojekt des letzten Laufs (.dproj); '' ohne lokalen Lauf.</summary>
    TestProject: string;
    Local: TAtlasProjectTests;
    LocalLevel: TAtlasTestLevel;
    /// <summary>Für das Projekt ist ein Build-Server eingetragen (und welcomePage.tests.ci an).</summary>
    HasCi: Boolean;
    Job: TAtlasCiJob;
    /// <summary>Anzeigename des Anbieters von Job („Jenkins“); '' ohne Anbieter.</summary>
    ProviderCaption: string;
    /// <summary>Stand vom Server, nur wenn er zum Job passt; sonst Empty.</summary>
    Ci: TAtlasProjectCi;
    CiLevel: TAtlasTestLevel;
    /// <summary>Der letzte Abruf schlug fehl, gezeigt wird der Stand vom Ci.At.</summary>
    CiStale: Boolean;
    CiQuerying: Boolean;
    Mismatch: TAtlasTestMismatch;
    /// <summary>Höchste Ampel aus lokal und Server.</summary>
    function Level: TAtlasTestLevel;
  end;

  TAtlasTestFailureItem = record
    /// <summary>Voller Name (Unit.Fixture.Methode).</summary>
    Test: string;
    Message: string;
    /// <summary>Nur lokal: Datei (absolut) und Zeile ab 1; sonst '' und 0.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Im letzten lokalen Lauf fehlgeschlagen.</summary>
    Local: Boolean;
    /// <summary>Im letzten Build auf dem Server fehlgeschlagen.</summary>
    Server: Boolean;
  end;

  TAtlasTestResultsView = record
    Rows: TArray<TAtlasTestRow>;
    /// <summary>Index der gewählten Zeile; -1 ohne Zeilen.</summary>
    Selected: Integer;
    /// <summary>Fehlschläge der gewählten Zeile.</summary>
    Failures: TArray<TAtlasTestFailureItem>;
    /// <summary>Weitere Fehlschläge, die nicht in der Liste stehen.</summary>
    More: Integer;
    /// <summary>Namen für „Fehlgeschlagene erneut ausführen“.</summary>
    Rerun: TArray<string>;
    /// <summary>Die langsamsten Tests des lokalen Laufs der gewählten Zeile (#1772).</summary>
    Slowest: TArray<TAtlasProjectSlowTest>;
    /// <summary>Gibt es keine Zeilen?</summary>
    function Empty: Boolean;
    /// <summary>Gewählte Zeile in ARow; False ohne gültige Auswahl.</summary>
    function SelectedRow(out ARow: TAtlasTestRow): Boolean;
    /// <summary>Index des Fehlschlags ATest (voller Name) in Failures; -1 ohne.</summary>
    function FailureIndex(const ATest: string): Integer;
  end;

  /// <summary>Aktionen der Kachel in der IDE (#763): Projekt und Test öffnen, ausführen und debuggen (über das
  /// Modul Tests), „Vergleichen“ (#1779), Seite des Builds. Umgesetzt in Atlas.IDE.Tracker.Adapters.TestActions.
  /// Hauptthread.</summary>
  IAtlasTestResultsActions = interface
    ['{C41F7A92-3E5D-4B08-9A6C-2D8E1B75F039}']
    /// <summary>Test des Fehlschlags AItem im Editor öffnen.</summary>
    procedure OpenTest(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
    /// <summary>Die fehlgeschlagenen Tests ATests der Zeile ARow erneut ausführen.</summary>
    procedure RerunFailed(const ARow: TAtlasTestRow; const ATests: TArray<string>);
    /// <summary>Test des Fehlschlags AItem im Debugger ausführen.</summary>
    procedure Debug(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
    /// <summary>„Vergleichen“ (#1779): Kennt das Modul Tests erwartet und erhalten des Fehlschlags AItem? Nur
    /// lokale Fehlschläge; False ohne Modul.</summary>
    function CanCompare(const AItem: TAtlasTestFailureItem): Boolean;
    /// <summary>Fenster „Erwartet und erhalten“ des Fehlschlags AItem über das Modul Tests.</summary>
    procedure Compare(const AItem: TAtlasTestFailureItem);
    /// <summary>Testprojekt der Zeile ARow öffnen.</summary>
    procedure OpenProject(const ARow: TAtlasTestRow);
    /// <summary>Seite des Builds ABuild; nur Web-Adressen aus der eingetragenen Adresse.</summary>
    procedure OpenBuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild);
    /// <summary>Job aus der .atlas von AProject ohne Branch (Zugang hinterlegen).</summary>
    function JobOfProject(const AProject: string): TAtlasCiJob;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTestRow }

function TAtlasTestRow.Level: TAtlasTestLevel;
begin
  Result := LocalLevel;
  if Ord(CiLevel) > Ord(Result) then
  begin
    Result := CiLevel;
  end;
end;

{ TAtlasTestResultsView }

function TAtlasTestResultsView.Empty: Boolean;
begin
  Result := Length(Rows) = 0;
end;

function TAtlasTestResultsView.SelectedRow(out ARow: TAtlasTestRow): Boolean;
begin
  Result := (Selected >= 0) and (Selected < Length(Rows));
  if Result then
  begin
    ARow := Rows[Selected];
  end
  else
  begin
    ARow := Default(TAtlasTestRow);
  end;
end;

function TAtlasTestResultsView.FailureIndex(const ATest: string): Integer;
begin
  Result := High(Failures);
  while (Result >= 0) and not SameText(Failures[Result].Test, ATest) do
  begin
    Dec(Result);
  end;
end;

end.
