/// <summary>Verdrahtet Feldleiste, Reiter „Verlauf“, Stimmen und Reaktionen des Fensters „Atlas-Issue“ mit Kontext und
/// Sperren.</summary>
/// <remarks>
/// Legt die Steuerungen der Feldleiste (#2434), des Reiters „Verlauf“ (#2451), der Stimmen und Reaktionen (#2457) an:
/// Anbieter und Zugang aus dem gemeinsamen Kontext, Hintergrund, Uhr, Sperren mangels Recht (#2437) und die Dialoge der
/// Feldleiste. Besitzer ist Atlas.IDE.Tracker.Issues.IssueParts, der sie in TAtlasIssueWorkers hält.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueWiring;

interface

uses
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueDevelopment,
  Atlas.IDE.Tracker.Issues.IssueFields,
  Atlas.IDE.Tracker.Issues.IssueHistory,
  Atlas.IDE.Tracker.Issues.IssueLocks,
  Atlas.IDE.Tracker.Issues.IssueReactions;

type
  /// <summary>Steuerungen des Fensters, die zählende Objekte sind: Rückrufe können sie überleben lassen. Sie werden
  /// angehalten statt freigegeben; frei werden sie mit den Referenzen aus Keep.</summary>
  TAtlasIssueWorkers = record
  private
    /// <summary>Halten die Steuerungen am Leben.</summary>
    FRefs: TArray<IInterface>;
  public
    /// <summary>Reiter „Entwicklung“ (#1269).</summary>
    Development: TAtlasIdeIssueDevelopment;
    /// <summary>Feldleiste (#2434).</summary>
    Fields: TAtlasIdeIssueFields;
    /// <summary>Reiter „Verlauf“ (#2451).</summary>
    History: TAtlasIdeIssueHistory;
    /// <summary>Stimmen und Reaktionen (#2457).</summary>
    Reactions: TAtlasIdeIssueReactions;
    /// <summary>AWorker am Leben halten; gleich nach dem Anlegen rufen.</summary>
    procedure Keep(const AWorker: IInterface);
    /// <summary>Alle anhalten, auch wenn noch nicht jede angelegt ist.</summary>
    procedure Stop;
  end;

  /// <summary>Legt Feldleiste, Verlauf, Stimmen und Reaktionen an. Alle sind zählende Objekte: Der Aufrufer merkt sich
  /// eine Interface-Referenz (TAtlasIssueWorkers.Keep) und ruft Stop, statt sie freizugeben.</summary>
  TAtlasIssueWiring = class
  public
    /// <summary>Feldleiste; AHooks bringt Me, KeepMe und Reload mit, den Rest setzt die Routine. ACacheFolder: Ordner
    /// des Zwischenspeichers ('' = nur im Speicher).</summary>
    class function Fields(AContext: TAtlasIdeIssueContext; ALocks: TAtlasIdeIssueLocks;
      const AHooks: TAtlasIssueFieldsHooks; const ACacheFolder: string): TAtlasIdeIssueFields; static;
    /// <summary>Reiter „Verlauf“.</summary>
    class function History(AContext: TAtlasIdeIssueContext): TAtlasIdeIssueHistory; static;
    /// <summary>Stimmen und Reaktionen; AHooks bringt Me und Reload mit, den Rest setzt die Routine.</summary>
    class function Reactions(AContext: TAtlasIdeIssueContext; ALocks: TAtlasIdeIssueLocks;
      const AHooks: TAtlasIssueReactionsHooks): TAtlasIdeIssueReactions; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Tracker.Issues.FieldPrompts,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Reactions;

{ TAtlasIssueWorkers }

procedure TAtlasIssueWorkers.Keep(const AWorker: IInterface);
begin
  FRefs := FRefs + [AWorker];
end;

procedure TAtlasIssueWorkers.Stop;
begin
  if Development <> nil then
  begin
    Development.Stop;
  end;
  if Fields <> nil then
  begin
    Fields.Stop;
  end;
  if History <> nil then
  begin
    History.Stop;
  end;
  if Reactions <> nil then
  begin
    Reactions.Stop;
  end;
end;

/// <summary>Anbieter und Zugang für die Feldleiste zu ATarget; leer, wenn der Anbieter keine Felder kann.</summary>
function ConnectFields(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget):
  TAtlasIssueFieldsSource;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasIssueFieldsSource);
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerIssueFields, Result.Fields) then
  begin
    if not Supports(mProvider, IAtlasTrackerPeople, Result.People) then
    begin
      Result.People := nil;
    end;
    Result.Transport := AContext.TransportOf(mProvider, ATarget);
    Result.LoginUrl := mProvider.ProbeUrl(ATarget);
  end;
end;

/// <summary>Dialoge der Feldleiste; eigene Routine, damit die anonymen Methoden nichts fangen.</summary>
procedure AddFieldDialogs(var AHooks: TAtlasIssueFieldsHooks);
begin
  AHooks.AskComment :=
    function(const ACaption: string; var AText: string): Boolean
    begin
      Result := TAtlasTrackerViews.Workflow.AskComment(ACaption, AText);
    end;
  AHooks.Confirm :=
    function(AText: string): Boolean
    begin
      Result := TAtlasTrackerViews.Prompts.Confirm(AText);
    end;
end;

{ TAtlasIssueWiring }

class function TAtlasIssueWiring.Fields(AContext: TAtlasIdeIssueContext; ALocks: TAtlasIdeIssueLocks;
  const AHooks: TAtlasIssueFieldsHooks; const ACacheFolder: string): TAtlasIdeIssueFields;
var
  mHooks: TAtlasIssueFieldsHooks;
begin
  // Die anonymen Methoden halten nur Kontext und Sperren; der Hintergrund hält deren Besitzer.
  mHooks := AHooks;
  mHooks.View :=
    function: IAtlasIssueView
    begin
      Result := AContext.View;
    end;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsSource
    begin
      Result := ConnectFields(AContext, ATarget);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := AContext.RunThen(TAtlasFeature.Tracker, AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssueContext.NowUtc;
    end;
  mHooks.LockReason :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string; const AField: TAtlasIssueField): string
    begin
      Result := ALocks.FieldLock(ATarget, AKey, AField);
    end;
  AddFieldDialogs(mHooks);
  Result := TAtlasIdeIssueFields.Create(mHooks, ACacheFolder, TAtlasTrackerFiles.Files);
end;

/// <summary>Anbieter und Zugang für den Verlauf zu ATarget; leer, wenn der Anbieter keinen Verlauf kann.</summary>
function ConnectHistory(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget):
  TAtlasIssueHistorySource;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasIssueHistorySource);
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerHistory, Result.History) then
  begin
    Result.Transport := AContext.TransportOf(mProvider, ATarget);
  end;
end;

class function TAtlasIssueWiring.History(AContext: TAtlasIdeIssueContext): TAtlasIdeIssueHistory;
var
  mHooks: TAtlasIssueHistoryHooks;
begin
  // Die anonymen Methoden halten nur den Kontext; der Hintergrund hält dessen Besitzer.
  mHooks := Default(TAtlasIssueHistoryHooks);
  mHooks.View :=
    function: IAtlasIssueView
    begin
      Result := AContext.View;
    end;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueHistorySource
    begin
      Result := ConnectHistory(AContext, ATarget);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := AContext.RunThen(TAtlasFeature.Tracker, AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssueContext.NowUtc;
    end;
  Result := TAtlasIdeIssueHistory.Create(mHooks);
end;

/// <summary>Anbieter und Zugang für Stimmen und Reaktionen zu ATarget; leer, wenn der Anbieter keine kann.</summary>
function ConnectReactions(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget):
  TAtlasIssueReactionsSource;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasIssueReactionsSource);
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerReactions, Result.Reactions) then
  begin
    Result.Transport := AContext.TransportOf(mProvider, ATarget);
  end;
end;

class function TAtlasIssueWiring.Reactions(AContext: TAtlasIdeIssueContext; ALocks: TAtlasIdeIssueLocks;
  const AHooks: TAtlasIssueReactionsHooks): TAtlasIdeIssueReactions;
var
  mHooks: TAtlasIssueReactionsHooks;
begin
  // Die anonymen Methoden halten nur Kontext und Sperren; der Hintergrund hält deren Besitzer.
  mHooks := AHooks;
  mHooks.Cache := AContext.Cache;
  mHooks.View :=
    function: IAtlasIssueView
    begin
      Result := AContext.View;
    end;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueReactionsSource
    begin
      Result := ConnectReactions(AContext, ATarget);
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := AContext.RunThen(TAtlasFeature.Tracker, AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := TAtlasIdeIssueContext.NowUtc;
    end;
  mHooks.ReactLock :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): string
    begin
      Result := ALocks.ReactLock(ATarget, AKey);
    end;
  Result := TAtlasIdeIssueReactions.Create(mHooks);
end;

end.
