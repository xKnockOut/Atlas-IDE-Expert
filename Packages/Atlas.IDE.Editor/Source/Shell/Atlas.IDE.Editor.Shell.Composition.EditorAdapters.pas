/// <summary>Quellen der Editor-Funktionen: Vervollständigung, Parameter-Hint, Eingabefelder und Vorschau.</summary>
/// <remarks>
/// Quellen der Editor-Funktionen (#2935): Quellen von Vervollständigung, Parameter-Hint und
/// Eingabefeld-Vervollständigung aus dem Kern, Vorschau im Editor und Vorlagenbibliothek. Nur diese Unit erzeugt sie;
/// die Features bekommen sie über Fabriken und Parameter. Die Adapter von Base legen Composition.IdeAdapters und
/// Composition.HostAdapters an.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorAdapters;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Hosting.ProbeView,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorPreview,
  Atlas.IDE.Editor.Completion.Hosting.Editor,
  Atlas.IDE.Editor.Completion.Hosting.EditorSnippets;

/// <summary>Quellen der Vervollständigung: Server, XML-Doku und Snippets, mit Abbau und Schaltern; dazu die Teile
/// der Liste (TAtlasCompletionParts).</summary>
function EditorCompletionSources(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc):
  TAtlasCompletionSources;
/// <summary>Quelle des Parameter-Hints: der Server.</summary>
function EditorSignatureSource(const ASession: TAtlasSessionFunc): IAtlasSignatureSource;
/// <summary>Meldewege der Prüfpunkte des Parameter-Hints an den Selbsttest (#3638).</summary>
function EditorSignatureProbes: TAtlasSignatureProbes;
/// <summary>Quelle der Vervollständigung in Eingabefeldern (#538): AHistory oder atlas/expressionCompletion an
/// den laufenden Server; ACaption beschriftet die Verlaufseinträge.</summary>
function ExpressionProvider(const AHistory: TFunc<TArray<string>>; const ACaption: string):
  IAtlasCompletionProvider;
/// <summary>Neue Vorschau im Editor über den Vertrag von Base (IAtlasEditorPreviews); nil, wenn Base sie nicht
/// anbietet.</summary>
function EditorPreview(AElement: TAtlasDrawnElement; AFollowCursor: Boolean): IAtlasEditorPreview;
/// <summary>Vorschau für Muster (#671) und Schattentext (#1890): nur in der Zeile des Cursors.</summary>
function PatternPreview: IAtlasEditorPreview;
/// <summary>Vorlagenbibliothek der IDE für die Vervollständigung (TAtlasIdeSnippets).</summary>
function EditorSnippetLibrary: TAtlasCompletionSnippetLibrary;

implementation

uses
  System.JSON,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.IDE.Editor.Shell.Composition.CompletionStores,
  Atlas.IDE.Editor.Completion.Providers.Server,
  Atlas.IDE.Editor.Completion.Providers.Snippets,
  Atlas.IDE.Editor.Completion.Providers.XmlDoc,
  Atlas.IDE.Editor.Completion.Providers.Expression,
  Atlas.IDE.Editor.Signature.Providers.Server,
  Atlas.IDE.Editor.Completion.Composition.Parts,
  Atlas.IDE.Editor.Adapters.SelfTestSource,
  Atlas.IDE.Editor.Shell.Composition.Probes,
  Atlas.IDE.Base.Core.IssueLinks,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.Snippets;

function EditorCompletionSources(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc):
  TAtlasCompletionSources;
var
  mServer: TAtlasServerCompletionProvider;
  mSnippets: TAtlasSnippetCompletionProvider;
begin
  mServer := TAtlasServerCompletionProvider.Create(ASession);
  mServer.OnLog :=
    procedure(const AMessage: string)
    begin
      ALog(AMessage);
    end;
  mSnippets := TAtlasSnippetCompletionProvider.Create(TAtlasSnippets.BuiltIn);
  // Die Schnittstellen halten die Quellen; die Funktionen greifen über die Objekte zu.
  Result.Server := mServer;
  Result.XmlDoc := TAtlasXmlDocCompletionProvider.Create;
  Result.Snippets := mSnippets;
  Result.Shutdown :=
    procedure
    begin
      mServer.Shutdown;
      mSnippets.Shutdown;
    end;
  Result.SetSnippetsEnabled :=
    procedure(AEnabled: Boolean)
    begin
      mSnippets.Enabled := AEnabled;
      mServer.Snippets := AEnabled;
    end;
  Result.SetSnippetList :=
    procedure(AList: TAtlasSnippetList)
    begin
      mSnippets.SetSnippets(AList);
    end;
  // Vorschau des gewählten Eintrags (#434), auf jeder Zeile der Liste.
  Result.Preview := EditorPreview(TAtlasDrawnElement.CompletionPreview, False);
  Result.Publish := EditorProbe(cProbeCompletionItems);
  Result.History := EditorCompletionHistory;
  Result.Favorites := EditorCompletionFavorites;
  Result.IssueUrl := TAtlasIssueLinks.Resolver();
  TAtlasCompletionParts.AddTo(Result);
end;

function EditorSignatureSource(const ASession: TAtlasSessionFunc): IAtlasSignatureSource;
begin
  Result := TAtlasServerSignatureProvider.Create(ASession);
end;

function EditorSignatureProbes: TAtlasSignatureProbes;
begin
  Result.Text := EditorProbe(cProbeSignatureText);
  Result.Parameter := EditorProbe(cProbeSignatureParameter);
end;

function ExpressionProvider(const AHistory: TFunc<TArray<string>>; const ACaption: string):
  IAtlasCompletionProvider;
var
  mProvider: TAtlasExpressionCompletionProvider;
begin
  mProvider := TAtlasExpressionCompletionProvider.Create(
    function: TLspSession
    begin
      // Startet keinen Server.
      Result := TAtlasIdeHost.RunningSession;
    end, AHistory,
    function(AResponse: TJSONValue): TAtlasCompletionItems
    begin
      Result := TAtlasServerCompletionProvider.ItemsFromLsp(AResponse);
    end, TAtlasExpressionCompletionProvider.cDefaultTimeoutMs);
  mProvider.HistoryCaption := ACaption;
  Result := mProvider;
end;

function EditorPreview(AElement: TAtlasDrawnElement; AFollowCursor: Boolean): IAtlasEditorPreview;
var
  mPreviews: IAtlasEditorPreviews;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorPreviews, mPreviews) then
  begin
    Result := mPreviews.NewPreview(AElement, AFollowCursor);
  end;
end;

function PatternPreview: IAtlasEditorPreview;
begin
  Result := EditorPreview(TAtlasDrawnElement.PatternPreview, True);
end;

function EditorSnippetLibrary: TAtlasCompletionSnippetLibrary;
begin
  Result.Refresh :=
    procedure
    begin
      TAtlasIdeSnippets.Refresh;
    end;
  Result.Version :=
    function: Integer
    begin
      Result := TAtlasIdeSnippets.Version;
    end;
  Result.All :=
    function: TAtlasSnippetList
    begin
      Result := TAtlasIdeSnippets.All;
    end;
  Result.Postfix :=
    function: TAtlasSnippetList
    begin
      Result := TAtlasIdeSnippets.Postfix;
    end;
end;

end.
