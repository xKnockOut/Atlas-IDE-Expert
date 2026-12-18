/// <summary>Befehl atlas.server.conditionalSymbols (#572): Übersicht über die bedingten Symbole eines Projekts für das
/// Fenster „Bedingte Symbole“, gelesen von der Platte.</summary>
/// <remarks>
/// Befehl atlas.server.conditionalSymbols (#572): die Übersicht über die bedingten Symbole eines Projekts. Das Plugin
/// zeigt sie im Fenster „Bedingte Symbole“; gelesen wird von der Platte, ein Projekt muss nicht geladen sein. Argument:
///   [{"project": Pfad oder URI der .dproj ('' = das aktive Projekt), "all": Boolean, "symbol": Name}]
/// all: auch Symbole ohne Befund; symbol: nur dieses Symbol. Antwort: der Bericht als JSON (Format in
/// Atlas.Common.Projects.ConditionalReport). Die Symbole von außen (conditionals.external) liefert der Aufrufer je
/// Projekt; die Logik liegt in Atlas.Common.Projects.ConditionalOverview.</remarks>
unit Lsp.ConditionalOverview;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.IncludeFiles;

type
  /// <summary>Symbole von außen (conditionals.external) für das Projekt AProject.</summary>
  TLspConditionalExternal = reference to function(const AProject: string): TArray<string>;

  /// <summary>Was der Befehl von seinem Aufrufer braucht.</summary>
  TLspConditionalSources = record
    /// <summary>Das aktive Projekt, wenn das Argument keines nennt; '' ohne.</summary>
    DefaultProject: string;
    External: TLspConditionalExternal;
    FileExists: TIncludeFileExists;
    ReadText: TIncludeReadText;
  end;

  TLspConditionalOverview = class
  public const
    cCommand = 'atlas.server.conditionalSymbols';
  public
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError ohne Projekt oder bei einer unlesbaren Projektdatei.
    /// Der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const ASources: TLspConditionalSources): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.ConditionalOverview,
  Atlas.Common.Projects.ConditionalReport,
  Atlas.Common.Projects.Contract;

{$SCOPEDENUMS ON}

type
  TLspConditionalOverviewText = (NoProject);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLspConditionalOverviewText] of TAtlasText = (
    (De: 'Es ist kein Projekt geladen.'; En: 'No project is loaded.'));

{ TLspConditionalOverview }

class function TLspConditionalOverview.Run(const AArguments: TJSONArray;
  const ASources: TLspConditionalSources): TJSONObject;
var
  mOptions: TJSONObject;
  mProject: string;
  mReport: TConditionalReportOptions;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mProject := Trim(TJsonRead.Text(mOptions, 'project'));
  if mProject <> '' then
  begin
    mProject := TDocumentUris.PathOrSelf(mProject);
  end
  else
  begin
    mProject := ASources.DefaultProject;
  end;
  if mProject = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspConditionalOverviewText.NoProject].Text);
  end;
  mReport := Default(TConditionalReportOptions);
  mReport.All := TJsonRead.Flag(mOptions, 'all');
  mReport.Symbol := TJsonRead.Text(mOptions, 'symbol');
  mProject := ChangeFileExt(mProject, '.dproj');
  try
    Result := TConditionalReports.JsonObject(TConditionalCollector.Collect(mProject, ASources.External(mProject),
      ASources.FileExists, ASources.ReadText), mReport);
  except
    on E: EProjectError do
    begin
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.ConditionalOverview', cTexts);

end.
