/// <summary>Zeile „Zusätzlich filtern“ in „Meine Issues“ (#2438), reine VCL.</summary>
/// <remarks>
/// Zeile unter der Klappliste „Abfrage“, sichtbar nach „Zusätzlich filtern …“
/// oder solange ein Filter gilt:
///   [ tag: Release                                        ] ×
/// Das Eingabefeld hilft beim Tippen wie der Dialog „Abfrage bearbeiten“.
/// Enter wendet den Filter an, Esc und „×“ heben ihn auf und schließen die
/// Zeile. Der Filter selbst gehört der Quelle (IAtlasIssuesTools.Narrow); ein
/// Wechsel des Projekts zeigt dessen Filter.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryNarrow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit;

type
  /// <summary>Woher die Zeile ihre Hilfe bekommt und wohin der Filter geht; alle Felder sind gesetzt.</summary>
  TAtlasIssuesNarrowActions = record
    /// <summary>Filter anwenden; '' hebt ihn auf.</summary>
    Apply: TProc<string>;
    /// <summary>Werkzeuge der Quelle; nil ohne Quelle.</summary>
    Tools: TFunc<IAtlasIssuesTools>;
    /// <summary>Die Zeile ist auf- oder zugegangen: Ansicht neu anordnen.</summary>
    Changed: TProc;
  end;

  /// <summary>Zeile mit Eingabefeld und „×“.</summary>
  TAtlasIssuesNarrowBar = class
  private
    /// <summary>Quelle, Anwenden und Anordnen.</summary>
    FActions: TAtlasIssuesNarrowActions;
    /// <summary>Die Zeile.</summary>
    FBar: TPanel;
    /// <summary>Eingabefeld.</summary>
    FEdit: TAtlasQueryEdit;
    /// <summary>„×“.</summary>
    FClose: TLabel;
    /// <summary>Über das Menü geöffnet, auch ohne geltenden Filter.</summary>
    FOpened: Boolean;
    /// <summary>Filter, den das Feld zuletzt übernommen oder angewandt hat.</summary>
    FApplied: string;
    /// <summary>Projekt, zu dem Text und Filter gehören.</summary>
    FProject: string;
    /// <summary>Tracker des Projekts beim letzten Update (Anbieter und Adresse); '' ohne.</summary>
    FTracker: string;
    /// <summary>Filter AText anwenden.</summary>
    procedure Apply(const AText: string);
    /// <summary>Filter aufheben und Zeile schließen.</summary>
    procedure Close;
    /// <summary>Tracker für die Hilfe beim Tippen.</summary>
    function TargetOf(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Wert für FTracker.</summary>
    function TrackerKey: string;
    /// <summary>Enter wendet an.</summary>
    procedure EditKeyPress(Sender: TObject; var AKey: Char);
    /// <summary>Esc hebt auf; mit offener Vorschlagsliste gehört die Taste ihr.</summary>
    procedure EditKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Klick auf „×“.</summary>
    procedure CloseClick(Sender: TObject);
  public
    /// <summary>Verborgene Zeile in AParent; AOwner gibt die Steuerelemente frei.</summary>
    constructor Create(AOwner: TComponent; AParent: TWinControl; const AActions: TAtlasIssuesNarrowActions);
    /// <summary>Zeile öffnen und das Eingabefeld betreten.</summary>
    procedure Open;
    /// <summary>Sichtbarkeit und Filter nach AView, unter der Zeile AAbove.</summary>
    procedure Update(const AView: TAtlasIssuesView; AAbove: TControl);
    /// <summary>Die Zeile.</summary>
    property Bar: TPanel read FBar;
    /// <summary>Eingabefeld.</summary>
    property Edit: TAtlasQueryEdit read FEdit;
    /// <summary>„×“.</summary>
    property CloseLabel: TLabel read FClose;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryTexts;

const
  /// <summary>Höhe der Zeile.</summary>
  cBarHeight = 30;
  /// <summary>Abstand des Eingabefelds von den Rändern.</summary>
  cMargin = 4;
  /// <summary>Beschriftung von „Filter aufheben“.</summary>
  cCloseText = #$00D7;

{ TAtlasIssuesNarrowBar }

constructor TAtlasIssuesNarrowBar.Create(AOwner: TComponent; AParent: TWinControl;
  const AActions: TAtlasIssuesNarrowActions);
begin
  inherited Create;
  FActions := AActions;
  FBar := TPanel.Create(AOwner);
  FBar.Parent := AParent;
  FBar.Align := alTop;
  FBar.BevelOuter := bvNone;
  FBar.ShowCaption := False;
  FBar.ParentBackground := True;
  FBar.Height := AParent.ScaleValue(cBarHeight);
  FBar.Visible := False;
  FClose := TLabel.Create(AOwner);
  FClose.Parent := FBar;
  FClose.Align := alRight;
  FClose.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FClose, 0, cMargin + cMargin, cMargin + cMargin, 0);
  FClose.Cursor := crHandPoint;
  FClose.ShowHint := True;
  FClose.Hint := TAtlasQueryMenuStrings.Text(TAtlasQueryMenuTextId.NarrowClose);
  TAtlasUiTheme.UseFontColor(FClose, clHotLight);
  FClose.OnClick := CloseClick;
  FEdit := TAtlasQueryEdit.Create(AOwner);
  FEdit.Parent := FBar;
  FEdit.Align := alClient;
  FEdit.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FEdit, cMargin, cMargin, cMargin, cMargin);
  FEdit.Hint := TAtlasQueryMenuStrings.Text(TAtlasQueryMenuTextId.NarrowHint);
  FEdit.OnTarget := TargetOf;
  FEdit.OnKeyPress := EditKeyPress;
  FEdit.OnKeyDown := EditKeyDown;
end;

procedure TAtlasIssuesNarrowBar.Apply(const AText: string);
begin
  // Zuerst merken: Die Antwort der Quelle darf nicht überschreiben, was inzwischen getippt ist.
  FApplied := Trim(AText);
  FActions.Apply(FApplied);
end;

procedure TAtlasIssuesNarrowBar.Close;
begin
  FOpened := False;
  FEdit.Text := '';
  if FApplied <> '' then
  begin
    // Die Quelle meldet die Änderung; bis dahin zeigt die Ansicht noch den alten Filter.
    Apply('');
  end
  else
  begin
    FActions.Changed();
  end;
end;

function TAtlasIssuesNarrowBar.TargetOf(out ATarget: TAtlasTrackerTarget): Boolean;
var
  mTools: IAtlasIssuesTools;
begin
  mTools := FActions.Tools();
  Result := (mTools <> nil) and mTools.AssistTarget(ATarget);
end;

function TAtlasIssuesNarrowBar.TrackerKey: string;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := '';
  if TargetOf(mTarget) then
  begin
    Result := mTarget.Provider + '|' + mTarget.Url;
  end;
end;

procedure TAtlasIssuesNarrowBar.EditKeyPress(Sender: TObject; var AKey: Char);
begin
  if AKey = #13 then
  begin
    AKey := #0;
    Apply(FEdit.Text);
  end
  else if AKey = #27 then
  begin
    // Sonst gibt Windows einen Ton aus.
    AKey := #0;
  end;
end;

procedure TAtlasIssuesNarrowBar.EditKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  if (AKey = VK_ESCAPE) and (AShift = []) then
  begin
    AKey := 0;
    Close;
  end;
end;

procedure TAtlasIssuesNarrowBar.CloseClick(Sender: TObject);
begin
  Close;
end;

procedure TAtlasIssuesNarrowBar.Open;
begin
  FOpened := True;
  FActions.Changed();
  if FBar.Visible then
  begin
    FEdit.TakeFocus;
  end;
end;

procedure TAtlasIssuesNarrowBar.Update(const AView: TAtlasIssuesView; AAbove: TControl);
var
  mTools: IAtlasIssuesTools;
  mAssist: IAtlasQueryAssist;
  mTracker: string;
begin
  mTracker := TrackerKey;
  // Auch verborgen: Beim nächsten Öffnen gilt der Filter des gezeigten Projekts.
  if (AView.Project <> FProject) or (mTracker <> FTracker) then
  begin
    // Getipptes, Fehlerstellen und Vorschläge gehören zum vorigen Tracker.
    FOpened := FOpened and (FProject = '');
    FProject := AView.Project;
    FTracker := mTracker;
    FApplied := AView.Extra;
    FEdit.Text := FApplied;
    FEdit.Forget;
  end
  else if AView.Extra <> FApplied then
  begin
    FApplied := AView.Extra;
    FEdit.Text := FApplied;
  end;
  FBar.Visible := AView.CanNarrow and (FOpened or (AView.Extra <> ''));
  if not FBar.Visible then
  begin
    Exit;
  end;
  // Beim Einblenden ordnet die VCL nach Top: unter die Klapplisten.
  FBar.Top := AAbove.Top + AAbove.Height;
  // Die Beschriftung misst ihren Text: erst mit Fenster.
  FClose.Caption := cCloseText;
  mTools := FActions.Tools();
  if mTools <> nil then
  begin
    FEdit.TextHint := TAtlasQueryMenuStrings.Fmt(TAtlasQueryMenuTextId.NarrowPrompt, [mTools.NarrowExample]);
    mAssist := mTools.Assist;
  end;
  // Nur bei einer Änderung: Das Feld vergisst dabei seine Vorschläge.
  if FEdit.Assist <> mAssist then
  begin
    FEdit.Assist := mAssist;
  end;
end;

end.
