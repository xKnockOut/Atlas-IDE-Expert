/// <summary>„Zusammenfassen“ im Fenster „Atlas-Issue“ über den KI-Anbieter des Moduls KI-Assistenten.</summary>
/// <remarks>
/// „Zusammenfassen“ im Fenster „Atlas-Issue“ (#2462): fragt den KI-Anbieter des
/// Moduls KI-Assistenten über den Vertrag Atlas.IDE.Base.Foundation.AiText; der
/// Tracker kennt weder Anbieter noch Schlüssel. Ohne das Modul, ohne
/// eingerichteten Anbieter oder mit issues.aiSummary aus gibt es weder Knopf
/// noch Menüeintrag.
/// - Knopf in der Werkzeugleiste ab issues.aiSummary.minComments Kommentaren,
///   im Kontextmenü immer. Nur auf Knopfdruck; vor dem ersten Senden je
///   Tracker-Verbindung ein Hinweis, dass die Inhalte an den Anbieter gehen.
/// - Eingabe, Anweisung und Antwort: Atlas.IDE.Tracker.Issues.Internals.AiSummary. Units nur,
///   wenn sie in den Projekten der offenen Gruppe liegen; Klick öffnet sie.
/// - Zwischenspeicher je Tracker und Issue in &lt;Zwischenspeicher&gt;\summaries.json;
///   hat sich das Issue seitdem geändert, steht die Karte mit „veraltet“ da.
/// - Eine Anfrage zur Zeit; Stop bricht sie ab (danach kommt keine Antwort mehr).
/// - In den Tracker geht nichts: „Als Kommentar übernehmen“ füllt nur das
///   Kommentarfeld, gesendet wird mit „Senden“.
/// - Protokoll anonym: nie Kennung, Titel, Inhalt oder Anbieter-Antwort.
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueSummary;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.AiSummary,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIdeIssueSummary = class
  private
    FContext: TAtlasIdeIssueContext;
    FCache: TAtlasIssueSummaryCache;
    /// <summary>Datei des Zwischenspeichers; '' = nur im Speicher.</summary>
    FFile: string;
    FKept: Boolean;
    FLoaded: Boolean;
    /// <summary>Laufende Anfrage: Dienst, Ticket und Issue.</summary>
    FAi: IAtlasAiText;
    FTicket: Integer;
    FEntry: TAtlasIssueHistoryEntry;
    FStamp: string;
    /// <summary>Zwischenspeicher beim ersten Bedarf laden.</summary>
    procedure Load;
    /// <summary>Zwischenspeicher speichern, wenn er geändert ist.</summary>
    procedure Save;
    /// <summary>Gemerkte Zusammenfassung zum Issue, wie das Fenster sie zeigt.</summary>
    function ShownFromCache(const AEntry: TAtlasIssueHistoryEntry; const ADetails: TAtlasTrackerDetails):
      TAtlasIssueSummaryShown;
    /// <summary>Hinweis vor dem ersten Senden für ATarget; True, wenn gesendet werden darf.</summary>
    function Consent(const ATarget: TAtlasTrackerTarget; const AProvider: string): Boolean;
    /// <summary>Antwort AResult der KI übernehmen.</summary>
    procedure Done(const AResult: TAtlasAiTextResult);
    /// <summary>Zusammenfassung AShown zeigen, wenn das Issue noch gezeigt wird.</summary>
    procedure Show(const AShown: TAtlasIssueSummaryShown);
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers ('' = nur im Speicher).</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const ACacheFolder: string);
    destructor Destroy; override;
    /// <summary>Text vom KI-Anbieter, wenn das Modul KI-Assistenten läuft und einer eingerichtet ist; sonst nil.
    /// </summary>
    class function AiText(const AViews: IAtlasTrackerViews): IAtlasAiText; static;
    /// <summary>Zusammenfassen und Unit öffnen in AEvents eintragen.</summary>
    procedure AddEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Nach ShowDetails: Knopf, Menüeintrag und Karte aus dem Zwischenspeicher.</summary>
    procedure Shown(AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);
    /// <summary>Gezeigtes Issue zusammenfassen (Knopf, Kontextmenü, „Neu zusammenfassen“).</summary>
    procedure Summarize;
    /// <summary>Unit APath im Editor öffnen, wenn es sie gibt.</summary>
    procedure OpenUnit(const APath: string);
    /// <summary>Laufende Anfrage abbrechen und den Zwischenspeicher sichern.</summary>
    procedure Stop;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Services;

const
  cCacheFile = 'summaries.json';
  cCacheKind = 'Zusammenfassungen'; // german-ok Protokoll

{ TAtlasIdeIssueSummary }

constructor TAtlasIdeIssueSummary.Create(AContext: TAtlasIdeIssueContext; const ACacheFolder: string);
begin
  inherited Create;
  FContext := AContext;
  FCache := TAtlasIssueSummaryCache.Create;
  FFile := '';
  if ACacheFolder <> '' then
  begin
    FFile := TPath.Combine(ACacheFolder, cCacheFile);
  end;
end;

destructor TAtlasIdeIssueSummary.Destroy;
begin
  Stop;
  FCache.Free;
  inherited Destroy;
end;

class function TAtlasIdeIssueSummary.AiText(const AViews: IAtlasTrackerViews): IAtlasAiText;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := AViews.Services;
  if Assigned(mServices.AiText) then
  begin
    Result := mServices.AiText();
  end;
end;

/// <summary>Dateien der Projektgruppe; leer ohne Dienst.</summary>
function GroupFiles(const AViews: IAtlasTrackerViews): TArray<string>;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := AViews.Services;
  if Assigned(mServices.GroupFiles) then
  begin
    Result := mServices.GroupFiles();
  end;
end;

procedure TAtlasIdeIssueSummary.Load;
var
  mLoad: TAtlasDataLoad;
  mCache: TAtlasIssueSummaryCache;
begin
  // Erst beim ersten Bedarf: Das Fenster öffnet ohne Plattenzugriff.
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  if FFile = '' then
  begin
    Exit;
  end;
  mCache := FCache;
  mLoad := TAtlasDataFile.Load(FFile, cCacheKind,
    function(const AText: string): Boolean
    begin
      Result := mCache.LoadJson(AText);
    end);
  FKept := not TAtlasDataFile.Writable(mLoad);
  FCache.MarkSaved;
end;

procedure TAtlasIdeIssueSummary.Save;
begin
  if (FFile = '') or FKept or not FCache.Changed then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(FFile, FCache.ToJson);
    FCache.MarkSaved;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cCacheKind, E);
  end;
end;

procedure TAtlasIdeIssueSummary.AddEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueSummary;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.Summarize :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Summarize;
      end;
    end;
  AEvents.OpenUnit :=
    procedure(APath: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.OpenUnit(APath);
      end;
    end;
end;

function TAtlasIdeIssueSummary.ShownFromCache(const AEntry: TAtlasIssueHistoryEntry;
  const ADetails: TAtlasTrackerDetails): TAtlasIssueSummaryShown;
begin
  Result := Default(TAtlasIssueSummaryShown);
  Result.Key := ADetails.Key;
  if (FTicket > 0) and FEntry.SameAs(AEntry) then
  begin
    // Läuft noch: Die Karte bleibt bei „Wird zusammengefasst …“.
    Result.Kind := TAtlasIssueSummaryKind.Running;
    if FAi <> nil then
    begin
      Result.Text := FAi.ProviderName;
    end;
    Exit;
  end;
  if FCache.Find(TAtlasIssueSummaryCache.KeyOf(AEntry.Target, ADetails.Key), TAtlasIssueSummaries.StampOf(ADetails),
    Result.Summary, Result.Stale) then
  begin
    Result.Kind := TAtlasIssueSummaryKind.Ready;
    Result.Units := TAtlasIssueSummaries.KnownUnits(Result.Summary.Units, GroupFiles(FContext.Environment.Views));
  end;
end;

procedure TAtlasIdeIssueSummary.Shown(AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);
var
  mCan: Boolean;
  mShown: TAtlasIssueSummaryShown;
begin
  mCan := TAtlasTrackerIssuesSettings.Current.IssuesAiSummary and FContext.HasCurrent and
    (AiText(FContext.Environment.Views) <> nil);
  AView.SetFlag(TAtlasIssueFlag.CanSummarize, mCan);
  AView.SetFlag(TAtlasIssueFlag.SummaryButton, mCan and TAtlasIssueSummaries.ShowButton(Length(ADetails.Comments),
    TAtlasTrackerIssuesSettings.Current.IssuesAiSummaryMinComments));
  mShown := Default(TAtlasIssueSummaryShown);
  if mCan or (FTicket > 0) then
  begin
    Load;
    mShown := ShownFromCache(FContext.Current, ADetails);
  end;
  // Neu bauen nur, wenn sich an der Karte etwas ändert.
  if (mShown.Kind <> TAtlasIssueSummaryKind.None) or (AView.State.Summary.Kind <> TAtlasIssueSummaryKind.None) then
  begin
    AView.ShowSummary(mShown);
  end;
end;

function TAtlasIdeIssueSummary.Consent(const ATarget: TAtlasTrackerTarget; const AProvider: string): Boolean;
begin
  Load;
  Result := FCache.Acknowledged(ATarget.Key);
  if Result then
  begin
    Exit;
  end;
  Result := FContext.Environment.Views.Prompts.Confirm(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueSummaryConsent,
    [AProvider, sLineBreak + sLineBreak]));
  if Result then
  begin
    FCache.Acknowledge(ATarget.Key);
    Save;
  end;
end;

/// <summary>Sprache der Antwort wie die der Oberfläche.</summary>
function AnswerLanguage: string;
begin
  Result := 'German';
  if TAtlasStrings.Language = TAtlasLanguage.English then
  begin
    Result := 'English';
  end;
end;

procedure TAtlasIdeIssueSummary.Summarize;
var
  mView: IAtlasIssueView;
  mAi: IAtlasAiText;
  mRequest: TAtlasAiTextRequest;
  mShown: TAtlasIssueSummaryShown;
  mOwner: TAtlasIdeIssueSummary;
  mDetails: TAtlasTrackerDetails;
begin
  mView := FContext.View;
  mAi := AiText(FContext.Environment.Views);
  if (mView = nil) or not mView.State.HasDetails or not FContext.HasCurrent or (mAi = nil) or
    not TAtlasTrackerIssuesSettings.Current.IssuesAiSummary then
  begin
    Exit;
  end;
  mDetails := mView.State.Details;
  if not Consent(FContext.Current.Target, mAi.ProviderName) then
  begin
    Exit;
  end;
  Stop;
  FAi := mAi;
  FEntry := FContext.Current;
  FStamp := TAtlasIssueSummaries.StampOf(mDetails);
  mRequest := Default(TAtlasAiTextRequest);
  mRequest.Instructions := TAtlasIssueSummaries.Instructions(AnswerLanguage);
  mRequest.Task := TAtlasIssueSummaries.Input(mDetails, TAtlasIssueSummaries.cMaxInput);
  mRequest.MaxTokens := TAtlasIssueSummaries.cMaxTokens;
  mShown := Default(TAtlasIssueSummaryShown);
  mShown.Kind := TAtlasIssueSummaryKind.Running;
  mShown.Key := mDetails.Key;
  mShown.Text := mAi.ProviderName;
  mView.ShowSummary(mShown);
  mOwner := Self;
  // Ask kann ADone sofort rufen (nicht bereit, Ticket 0): Done setzt FTicket dann selbst zurück.
  FTicket := mAi.Ask(mRequest,
    procedure(const AResult: TAtlasAiTextResult)
    begin
      mOwner.Done(AResult);
    end);
end;

procedure TAtlasIdeIssueSummary.Done(const AResult: TAtlasAiTextResult);
var
  mShown: TAtlasIssueSummaryShown;
begin
  FTicket := 0;
  FAi := nil;
  mShown := Default(TAtlasIssueSummaryShown);
  mShown.Key := FEntry.Key;
  case AResult.Status of
    TAtlasAiTextStatus.Ok:
      begin
        if TAtlasIssueSummaries.TryParse(AResult.Text, mShown.Summary) then
        begin
          FCache.Put(TAtlasIssueSummaryCache.KeyOf(FEntry.Target, FEntry.Key), FStamp, mShown.Summary);
          Save;
          mShown.Kind := TAtlasIssueSummaryKind.Ready;
          mShown.Units := TAtlasIssueSummaries.KnownUnits(mShown.Summary.Units,
            GroupFiles(FContext.Environment.Views));
        end
        else
        begin
          mShown.Kind := TAtlasIssueSummaryKind.Failed;
          mShown.Text := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueSummaryUnreadable);
        end;
      end;
    TAtlasAiTextStatus.Failed:
      begin
        mShown.Kind := TAtlasIssueSummaryKind.Failed;
        mShown.Text := AResult.Error;
      end;
    TAtlasAiTextStatus.Cancelled, TAtlasAiTextStatus.NotReady:
      begin
        // Abgebrochen bzw. Anbieter weg: Karte weg.
      end;
  end;
  Show(mShown);
end;

/// <summary>AShown zeigen, wenn das Fenster noch das Issue der Anfrage zeigt.</summary>
procedure TAtlasIdeIssueSummary.Show(const AShown: TAtlasIssueSummaryShown);
var
  mView: IAtlasIssueView;
begin
  mView := FContext.View;
  if (mView <> nil) and FContext.HasCurrent and FContext.Current.SameAs(FEntry) then
  begin
    mView.ShowSummary(AShown);
  end;
end;

procedure TAtlasIdeIssueSummary.OpenUnit(const APath: string);
begin
  if (APath <> '') and FileExists(APath) then
  begin
    TAtlasIdeNavigation.GoToLocation(APath, 0, 0);
  end;
end;

procedure TAtlasIdeIssueSummary.Stop;
begin
  if (FTicket > 0) and (FAi <> nil) then
  begin
    FAi.Cancel(FTicket);
  end;
  FTicket := 0;
  FAi := nil;
  Save;
end;

end.
