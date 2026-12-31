/// <summary>MCP-Werkzeug run_corpus.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug run_corpus (#3857): Regelqualität an fremden Delphi-Projekten
/// messen, derselbe Lauf wie --run-corpus, aber im Hintergrund. Vorlauf und Ordner der Projekte müssen im
/// Arbeitsbereich liegen, die Liste im Arbeitsordner selbst: Kopien, Bericht und Bewertungen entstehen neben ihr, und
/// in die Bibliothekspfade schreibt kein Werkzeug.</remarks>
unit Mcp.Internals.Tools.Corpus;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>run_corpus (#3857).</summary>
procedure RegisterCorpusTool(const AContext: TMcpToolContext);

implementation

uses
  Atlas.Text.Json,
  System.SysUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Server,
  Mcp.Internals.Paths,
  Mcp.Contract.Corpus,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMcpCorpusText = (Tool, List, Compare, Status, Cancel, ListOutside);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpCorpusText] of TAtlasText = (
    (De: 'Regelqualität an fremden Delphi-Projekten messen (#3857, wie AtlasServer --run-corpus): prüft die Projekte ' +
    'einer Korpusliste parallel und nennt je Regel die Treffer jetzt und im Vorlauf, neue und weggefallene Regeln, ' +
    'Zeit je Projekt und die Fehlalarmquote aus bewertungen.csv neben der Liste. Projekte mit "repo" klont der Lauf ' +
    'einmal von github.com nach .atlas-corpus neben der Liste; Ordner müssen im Arbeitsbereich liegen. Ein Lauf ' +
    'dauert Minuten bis Stunden; das Werkzeug wartet nicht, sondern startet ihn mit list im Hintergrund. Stand und ' +
    'nach dem Ende den Bericht nennt nur status true: Ein weiterer Aufruf mit list startet nach dem Ende einen neuen ' +
    'Lauf. cancel true bricht ab. Es läuft immer nur ein Korpuslauf; mit dem Server endet auch er.';
    En: 'Measures rule quality on other Delphi projects (#3857, like AtlasServer --run-corpus): checks the projects ' +
    'of a corpus list in parallel and reports per rule the findings now and in the previous run, new and dropped ' +
    'rules, time per project and the false alarm rate from bewertungen.csv next to the list. Projects with "repo" ' +
    'are cloned once from github.com to .atlas-corpus next to the list; folders must be in the workspace. A run ' +
    'takes minutes to hours; the tool does not wait but starts it with list in the background. Only status true ' +
    'reports the state and after the end the report: a further call with list starts a new run once the last one has ' +
    'ended. cancel true stops it. Only one corpus run at a time; it ends with the server.'),
    (De: 'Korpusliste (JSON) im Arbeitsordner, relativ oder absolut: {"projects":[{"name":"jvcl","repo":' +
    '"jvcl/jvcl"},{"name":"eigen","folder":"../Eigen","dproj":"Eigen.dproj"}]}; zum Starten nötig';
    En: 'Corpus list (JSON) in the working folder, relative or absolute: {"projects":[{"name":"jvcl","repo":' +
    '"jvcl/jvcl"},{"name":"own","folder":"../Own","dproj":"Own.dproj"}]}; needed to start'),
    (De: 'Ablage eines früheren Laufs (<liste>.run.json) zum Vergleich; leer = der letzte Lauf';
    En: 'Stored previous run (<list>.run.json) to compare with; empty = the last run'),
    (De: 'Nur Stand bzw. Bericht nennen, nichts starten (Vorgabe false)';
    En: 'Only report the state or the report, start nothing (default false)'),
    (De: 'Laufenden Korpuslauf abbrechen (Vorgabe false)'; En: 'Cancel the running corpus run (default false)'),
    (De: 'Die Korpusliste %s muss im Arbeitsordner %s liegen: Kopien, Bericht und Bewertungen entstehen neben ihr';
    En: 'The corpus list %s must be in the working folder %s: copies, report and ratings are created next to it'));

/// <summary>Argument AName als geprüfter Pfad; '' ohne.</summary>
function PathOf(const AContext: TMcpToolContext; const AArguments: TJSONObject; const AName: string): string;
begin
  Result := TJsonRead.TrimmedText(AArguments, AName);
  if Result <> '' then
  begin
    Result := AContext.Guard.Resolve(Result);
  end;
end;

/// <summary>Korpusliste als geprüfter Pfad im Arbeitsordner; '' ohne. Lesbare Bibliothekspfade reichen nicht, weil der
/// Lauf neben die Liste schreibt.</summary>
function ListOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
begin
  Result := PathOf(AContext, AArguments, 'list');
  if (Result <> '') and not TMcpPathGuard.IsInside(AContext.Guard.Root, Result) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpCorpusText.ListOutside].Fmt([Result, AContext.Guard.Root]));
  end;
end;

/// <summary>Prüfung der Projektordner mit AGuard.</summary>
function FolderCheckOf(AGuard: TMcpPathGuard): TProc<string>;
begin
  Result :=
    procedure(AFolder: string)
    begin
      AGuard.Resolve(AFolder);
    end;
end;

function ToolRunCorpus(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mQuery: TMcpCorpusQuery;
  mFailed: Boolean;
begin
  mQuery := Default(TMcpCorpusQuery);
  mQuery.ListFile := ListOf(AContext, AArguments);
  mQuery.CompareFile := PathOf(AContext, AArguments, 'compare');
  mQuery.StatusOnly := TJsonRead.FlagOr(AArguments, 'status', False);
  mQuery.Cancel := TJsonRead.FlagOr(AArguments, 'cancel', False);
  mQuery.CheckFolder := FolderCheckOf(AContext.Guard);
  Result := AContext.Adapters.Corpus.Run(mQuery, mFailed);
  if mFailed then
  begin
    raise EMcpToolError.Create(Result);
  end;
end;

procedure RegisterCorpusTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('run_corpus', cTexts[TMcpCorpusText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"list":{"type":"string","description":%s},' +
      '"compare":{"type":"string","description":%s},' +
      '"status":{"type":"boolean","description":%s},' +
      '"cancel":{"type":"boolean","description":%s}}}',
      [cTexts[TMcpCorpusText.List].Text, cTexts[TMcpCorpusText.Compare].Text, cTexts[TMcpCorpusText.Status].Text,
      cTexts[TMcpCorpusText.Cancel].Text]),
    ContextTool(AContext, ToolRunCorpus), TMcpToolKind.Process);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Corpus', cTexts);

end.
