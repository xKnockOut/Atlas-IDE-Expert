/// <summary>Stern im Fenster „Atlas-Issue“: zeigt, ob man das Issue beobachtet, und schaltet ihn um.</summary>
/// <remarks>
/// Knopf „★ Beobachten“ bzw. „★ Beobachtet“ (#2435). Den Stand kennt der gemeinsame Dienst
/// (Atlas.IDE.Tracker.Issues.Internals.IdeStars), damit Fenster und „Meine Issues“ dasselbe zeigen.
/// - Apply beim Zeigen eines Issues, auch aus dem Zwischenspeicher; Update nach jedem Umschalten (auch in der Liste)
///   und nach jedem Lesen der Rechte.
/// - Der Stern gehört zum gezeigten Issue (Context.Shown), auch wenn schon ein anderes lädt.
/// - Ohne Dienst oder bei einem Tracker ohne Sterne fehlt der Knopf.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueStar;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Internals.IdeStars,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Zugänge zum Dienst der Sterne.</summary>
  TAtlasIssueStarHooks = record
    /// <summary>Stand für den Knopf; nil = kein Knopf.</summary>
    State: TFunc<TAtlasTrackerStarAsk, TAtlasTrackerStarState>;
    /// <summary>Umschalten; der Rückruf bringt das Ergebnis in den Hauptthread.</summary>
    Toggle: TProc<TAtlasTrackerStarAsk, TAtlasTrackerSendDone>;
  end;

  /// <summary>Zeigt den Stern des gezeigten Issues im Fenster und schaltet ihn um.</summary>
  TAtlasIdeIssueStar = class
  private
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Zugänge zum Dienst; leer nach Stop.</summary>
    FHooks: TAtlasIssueStarHooks;
    /// <summary>Frage nach dem Stern des gezeigten Issues ADetails.</summary>
    function AskFor(const ADetails: TAtlasTrackerDetails): TAtlasTrackerStarAsk;
    /// <summary>Umschalten von AKey ist fertig: Nur ein Fehler wird gemeldet, den neuen Stand zeigt der Knopf.
    /// </summary>
    procedure Finished(const AKey: string; const AResult: TAtlasTrackerWriteResult);
  public
    /// <summary>AContext gehört dem Aufrufer.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueStarHooks);
    /// <summary>AView zeigt gleich ADetails (Context.Shown): seinen Stern setzen.</summary>
    procedure Apply(const AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);
    /// <summary>Stern oder Rechte haben sich geändert: Knopf nachziehen. Ohne gezeigtes Issue geschieht nichts.
    /// </summary>
    procedure Update;
    /// <summary>Stern des gezeigten Issues umschalten; ohne Issue geschieht nichts.</summary>
    procedure Toggle;
    /// <summary>Abgemeldet: keine Hooks mehr.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasIdeIssueStar }

constructor TAtlasIdeIssueStar.Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueStarHooks);
begin
  inherited Create;
  FContext := AContext;
  FHooks := AHooks;
end;

function TAtlasIdeIssueStar.AskFor(const ADetails: TAtlasTrackerDetails): TAtlasTrackerStarAsk;
begin
  Result := TAtlasTrackerStarAsk.ForIssue(FContext.Shown.Target, ADetails.Issue, ADetails.StarFetched);
end;

procedure TAtlasIdeIssueStar.Apply(const AView: IAtlasIssueView; const ADetails: TAtlasTrackerDetails);
var
  mState: TAtlasTrackerStarState;
begin
  mState := Default(TAtlasTrackerStarState);
  if Assigned(FHooks.State) then
  begin
    mState := FHooks.State(AskFor(ADetails));
  end;
  AView.SetStar(mState);
end;

procedure TAtlasIdeIssueStar.Update;
begin
  FContext.Refresh(Apply);
end;

procedure TAtlasIdeIssueStar.Toggle;
var
  mView: IAtlasIssueView;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueStar;
  mAsk: TAtlasTrackerStarAsk;
begin
  mView := FContext.View;
  if (mView = nil) or not mView.State.HasDetails or not Assigned(FHooks.Toggle) then
  begin
    Exit;
  end;
  // Der Besitzer der Teile hält auch dieses Objekt, solange die Antwort aussteht.
  mKeep := FContext.Keep;
  mOwner := Self;
  mAsk := AskFor(mView.State.Details);
  FHooks.Toggle(mAsk,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      if mKeep <> nil then
      begin
        mOwner.Finished(mAsk.Key, AResult);
      end;
    end);
end;

procedure TAtlasIdeIssueStar.Finished(const AKey: string; const AResult: TAtlasTrackerWriteResult);
var
  mView: IAtlasIssueView;
begin
  mView := FContext.View;
  if AResult.Succeeded or not FContext.Started or (mView = nil) then
  begin
    Exit;
  end;
  mView.ShowError(TAtlasWorkflowMessages.WriteError(AKey, AResult), TAtlasIssuePreview.FixOf(AResult.Error));
end;

procedure TAtlasIdeIssueStar.Stop;
begin
  FHooks := Default(TAtlasIssueStarHooks);
end;

end.
