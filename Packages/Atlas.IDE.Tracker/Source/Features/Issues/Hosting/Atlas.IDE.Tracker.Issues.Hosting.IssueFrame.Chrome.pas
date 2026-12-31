/// <summary>Feste Steuerelemente des Fensters „Atlas-Issue“: Werkzeugleiste, Menü, Status, Kommentarfeld und
/// Reiter.</summary>
/// <remarks>
/// Feste Steuerelemente des Fensters „Atlas-Issue“ (#1264), die über jedem Issue gleich bleiben:
///   Werkzeugleiste [◀] [▶] [Beginnen] [Beenden …] [Prüfen …] [Im Browser öffnen] [★ Beobachten] [Kennung kopieren]
///   [Anhängen …] [Zusammenfassen] [Aktualisieren] mit Kontextmenü (#1276, #2462) und Alt+Links/Alt+Rechts;
///   Ladeleiste und Statuszeile (Stand, Fehler mit Knopf zum Beheben, „Wird gespeichert …“);
///   Kommentarfeld unten (#1266, #1278);
///   Reiter „Details“ (Bildlauf des Inhalts, daneben oder darin die Feldleiste, #2434), „Entwicklung“ (#1269) und
///   „Verlauf“ (#2451).
/// Was die Knöpfe bewirken, entscheidet der Frame: Jeder Klick geht an AOnClick, der Tag ist
/// cAtlasIssueToolTag + Ord(TAtlasIssueTool). Freischalten, Statuszeile und Reiter folgen dem Zustand, den der Frame
/// übergibt. Ohne Recht im Tracker (#2437) bleiben Beginnen, Prüfen, Anhängen und das Kommentarfeld stehen, grau mit
/// Schloss und Grund; ein getippter Entwurf bleibt lesbar.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Chrome;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ActnList,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.ControlLocks;

type
  /// <summary>Leiste anpassen (#3546) und der Stand, nach dem die Knöpfe je Issue sichtbar sind.</summary>
  TAtlasIssueBarState = record
    Bars: TAtlasBarCustomizer;
    HasDetails: Boolean;
    Flags: TAtlasIssueFlags;
    /// <summary>Gründe der Sperren mangels Recht (#2437).</summary>
    Locks: TAtlasIssueLocks;
    /// <summary>Stern des gezeigten Issues (#2435).</summary>
    Star: TAtlasTrackerStarState;
    /// <summary>Sperrt Knöpfe mit Schloss und Grund.</summary>
    Controls: TAtlasControlLocks;
    /// <summary>Das erste Laden endete ohne Inhalt, z. B. abgebrochen: „Aktualisieren“ lädt noch einmal.</summary>
    Reload: Boolean;
  end;

  /// <summary>Werkzeugleiste, Statuszeile, Kommentarfeld und Reiter des Fensters „Atlas-Issue“; sie und die
  /// Steuerelemente gehören AFrame. Angelegt vor den Steuerelementen, wird sie erst nach ihnen freigegeben.</summary>
  TAtlasIssueChrome = class(TComponent)
  private
    FFrame: TFrame;
    FOnClick: TNotifyEvent;
    FParts: TAtlasIssueFrameParts;
    FFixKind: TAtlasIssueFix;
    FBarState: TAtlasIssueBarState;
    /// <summary>Knopf in der Werkzeugleiste hinter den bisherigen.</summary>
    function AddTool(const ACaption: string; ATool: TAtlasIssueTool): TButton;
    /// <summary>Knopf mit Text und Tooltip aus den Texten des Fensters.</summary>
    function AddHintedTool(ACaption, AHint: TAtlasIssueTextId; ATool: TAtlasIssueTool): TButton;
    /// <summary>Kontextmenü der Werkzeugleiste anlegen.</summary>
    procedure AddMenu;
    /// <summary>Kommentarfeld (#1266) nach Schreibrecht, laufendem Senden und Sperre; der Text bleibt.</summary>
    procedure UpdateComment(AHasDetails: Boolean; AFlags: TAtlasIssueFlags);
    /// <summary>Werkzeugleiste anlegen.</summary>
    procedure AddToolbar;
    /// <summary>Fortschritt und Statuszeile anlegen.</summary>
    procedure AddStatus;
    /// <summary>Kommentarfeld anlegen.</summary>
    procedure AddCommentPanel;
    /// <summary>Reiter anlegen.</summary>
    procedure AddPages;
    /// <summary>Bildlauf und Leertext des Reiters „Details“ anlegen.</summary>
    procedure AddDetails;
    /// <summary>Aktionen für Zurück und Vor anlegen.</summary>
    procedure AddActions;
    /// <summary>Mausrad scrollt den Inhalt.</summary>
    procedure ScrollWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint;
      var Handled: Boolean);
  public
    /// <summary>Legt alle festen Steuerelemente in AFrame an; Klicks gehen an AOnClick.</summary>
    constructor Create(AFrame: TFrame; AOnClick: TNotifyEvent); reintroduce;
    /// <summary>Feldleiste (#2434) neben dem Bildlauf bzw. in seiner Ablagefläche AStack anlegen, noch abgeschaltet;
    /// einmal, sobald es AStack gibt.</summary>
    procedure AddFields(AStack: TAtlasIssueStack);
    /// <summary>Knöpfe, Menü und Kommentarfeld nach Issue (AHasDetails) und Schaltern freischalten.</summary>
    procedure UpdateButtons(AHasDetails: Boolean; AFlags: TAtlasIssueFlags);
    /// <summary>Sperren mangels Recht (#2437) übernehmen und zeigen; ohne Grund wieder freigeben.</summary>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <summary>Stern (#2435) übernehmen: Der Knopf nennt den Stand; ohne Available fehlt er.</summary>
    procedure SetStar(const AStar: TAtlasTrackerStarState);
    /// <summary>Statuszeile mit AText ohne Knopf zeigen.</summary>
    procedure ShowStatusLine(const AText: string; AVisible: Boolean);
    /// <summary>Fehler bzw. Hinweis mit Knopf zum Beheben (TAtlasIssueFix.None: ohne Knopf).</summary>
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    /// <summary>Statuszeile ausblenden.</summary>
    procedure HideStatus;
    /// <summary>Laden beginnt bzw. endet; ohne bisherigen Inhalt (AHasDetails) steht „Wird geladen …“ da. Endet es
    /// so, verschwindet der Text, und „Aktualisieren“ bleibt bedienbar.</summary>
    procedure LoadingChanged(AValue, AHasDetails: Boolean);
    /// <summary>Zurückschreiben der Checkliste läuft (#1273): „Wird gespeichert …“.</summary>
    procedure BusyChanged(AValue: Boolean);
    /// <summary>Kommentar wird gesendet (#1266): Hinweis unter dem Feld; das Feld sperrt UpdateButtons.</summary>
    procedure SendingChanged(AValue: Boolean);
    /// <summary>Ergebnis des Sendens: AError '' = gesendet (Feld und Entwurf leer), sonst der Grund unter dem Feld.
    /// </summary>
    procedure CommentDone(const AError: string);
    /// <summary>AText als Entwurf ins Kommentarfeld (#2462: Zusammenfassung übernehmen); gesendet wird erst mit
    /// „Senden“.</summary>
    procedure SetCommentDraft(const AText: string);
    /// <summary>ADraft als eigenen Absatz hinter den Text im Kommentarfeld (#3336), auch solange es noch verborgen ist;
    /// Schreibmarke ans Ende.</summary>
    procedure AddCommentDraft(const ADraft: string);
    /// <summary>Text im Kommentarfeld ohne Leerraum außen, Zeilenenden als #10.</summary>
    function CommentText: string;
    /// <summary>Reiter nach den Schaltern Development und History zeigen; verschwindet der gewählte, gilt „Details“.
    /// Ohne Fenster bleibt es beim nächsten Aufruf.</summary>
    procedure ApplyTabs(AFlags: TAtlasIssueFlags);
    /// <summary>Reiter ATab wählen; True, wenn er dadurch neu gewählt wurde.</summary>
    function SelectPage(ATab: TAtlasIssueTab): Boolean;
    /// <summary>Gewählter Reiter.</summary>
    function SelectedPage: TAtlasIssueTab;
    /// <summary>Zurück mit ACanBack und Vor mit ACanForward freigeben.</summary>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <summary>Farben AColors übernehmen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasIssueFrameParts read FParts;
    /// <summary>Was der Knopf der Statuszeile beheben soll.</summary>
    property FixKind: TAtlasIssueFix read FFixKind;
  end;

implementation

uses
  System.Actions,
  System.Math,
  System.SysUtils,
  System.UITypes,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.DevelopmentView,
  Atlas.IDE.Tracker.Issues.Hosting.FieldsPlace,
  Atlas.IDE.Tracker.Issues.Hosting.HistoryView,
  Atlas.Vcl.Theme.Scaling;

const
  /// <summary>Maße bei 96 dpi: Knöpfe der Werkzeugleiste, Leiste, Pfeilknöpfe, Mindestbreite und Breite je Zeichen
  /// eines Knopfs.</summary>
  cToolHeight = 26;
  cToolbarHeight = 32;
  cArrowWidth = 32;
  cToolMinWidth = 80;
  cCharWidth = 8;
  /// <summary>Ladeleiste, Abstand der Statuszeile unter der Werkzeugleiste, Statuszeile, Knopf zum Beheben.
  /// </summary>
  cProgressHeight = 3;
  cStatusGap = 10;
  cStatusHeight = 30;
  cFixWidth = 150;
  /// <summary>Kommentarfeld und Knopf „Senden“.</summary>
  cCommentHeight = 150;
  cSendWidth = 90;
  /// <summary>Innenabstand des Bildlaufs (links, oben, rechts, unten).</summary>
  cScrollPadSide = 8;
  cScrollPadTop = 4;

/// <summary>Leiste anpassen (#3546): Knöpfe der Werkzeugleiste; Knöpfe, die es nur in manchen Zuständen gibt,
/// sind nur dann verfügbar. Der Weg zurück liegt im Kontextmenü des Fensters.</summary>
procedure CustomizeIssueBar(AChrome: TAtlasIssueChrome);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AChrome, 'tracker.issue');
  AChrome.FBarState.Bars := mBars;
  mBars.Add('back', AChrome.FParts.Back.Hint, [AChrome.FParts.Back]);
  mBars.Add('forward', AChrome.FParts.Forward.Hint, [AChrome.FParts.Forward]);
  mBars.EndGroup;
  mBars.AddControl('start', AChrome.FParts.Start);
  mBars.AddControl('finish', AChrome.FParts.Finish);
  mBars.SetAvailable('finish',
    function: Boolean
    begin
      Result := TAtlasIssueFlag.CanWrite in AChrome.FBarState.Flags;
    end);
  mBars.AddControl('review', AChrome.FParts.Review);
  mBars.SetAvailable('review',
    function: Boolean
    begin
      Result := AChrome.FBarState.HasDetails and (TAtlasIssueFlag.CanReview in AChrome.FBarState.Flags);
    end);
  mBars.EndGroup;
  mBars.AddControl('browse', AChrome.FParts.Browse);
  mBars.AddControl('star', AChrome.FParts.Star);
  mBars.SetAvailable('star',
    function: Boolean
    begin
      Result := AChrome.FBarState.HasDetails and AChrome.FBarState.Star.Available;
    end);
  mBars.AddControl('copyKey', AChrome.FParts.CopyKey);
  mBars.AddControl('attach', AChrome.FParts.Attach);
  mBars.SetAvailable('attach',
    function: Boolean
    begin
      Result := TAtlasIssueFlag.CanAttach in AChrome.FBarState.Flags;
    end);
  mBars.AddControl('summarize', AChrome.FParts.Summarize);
  mBars.SetAvailable('summarize',
    function: Boolean
    begin
      Result := AChrome.FBarState.HasDetails and ([TAtlasIssueFlag.CanSummarize, TAtlasIssueFlag.SummaryButton] <=
        AChrome.FBarState.Flags);
    end);
  mBars.AddControl('refresh', AChrome.FParts.Refresh);
  mBars.AddBars([AChrome.FParts.Tools]);
  mBars.AddToMenu(AChrome.FParts.Menu, -1);
  mBars.Load;
end;

{ TAtlasIssueChrome }

constructor TAtlasIssueChrome.Create(AFrame: TFrame; AOnClick: TNotifyEvent);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FOnClick := AOnClick;
  FBarState.Controls := TAtlasControlLocks.Create(Self);
  AddToolbar;
  AddStatus;
  AddCommentPanel;
  AddPages;
  AddActions;
  CustomizeIssueBar(Self);
end;

/// <summary>Breite des Knopfs AButton in der Leiste nach seiner Beschriftung.</summary>
function ToolWidth(AButton: TButton): Integer;
begin
  Result := AButton.ScaleValue(Max(cToolMinWidth, Length(AButton.Caption) * cCharWidth));
end;

function TAtlasIssueChrome.AddTool(const ACaption: string; ATool: TAtlasIssueTool): TButton;
begin
  Result := TButton.Create(FFrame);
  // Reihenfolge wie angelegt: Die Leiste reiht in der Reihenfolge der Kinder.
  Result.Parent := FParts.Tools;
  Result.AlignWithMargins := True;
  Result.Height := Result.ScaleValue(cToolHeight);
  Result.Caption := ACaption;
  Result.ShowHint := True;
  Result.Width := ToolWidth(Result);
  Result.Tag := cAtlasIssueToolTag + Ord(ATool);
  Result.OnClick := FOnClick;
end;

function TAtlasIssueChrome.AddHintedTool(ACaption, AHint: TAtlasIssueTextId; ATool: TAtlasIssueTool): TButton;
begin
  Result := AddTool(TAtlasIssueStrings.Text(ACaption), ATool);
  Result.Hint := TAtlasIssueStrings.Text(AHint);
end;

/// <summary>Verborgener Eintrag mit Text AText für das Werkzeug ATool in AMenu; Klicks gehen wie die der Knöpfe an
/// AOnClick.</summary>
function NewMenuItem(AMenu: TPopupMenu; AText: TAtlasIssueTextId; ATool: TAtlasIssueTool;
  const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := TAtlasIssueStrings.Text(AText);
  Result.Tag := cAtlasIssueToolTag + Ord(ATool);
  Result.OnClick := AOnClick;
  Result.Visible := False;
  AMenu.Items.Add(Result);
end;

/// <summary>Kontextmenü des Fensters (#1276): Kinder ohne eigenes Menü übernehmen es.</summary>
procedure TAtlasIssueChrome.AddMenu;
begin
  FParts.Menu := TPopupMenu.Create(FFrame);
  FParts.AttachItem := NewMenuItem(FParts.Menu, TAtlasIssueTextId.IssuePreviewAttachMenu, TAtlasIssueTool.Attach,
    FOnClick);
  // Zusammenfassen (#2462) im Kontextmenü auch dann, wenn der Knopf wegen weniger Kommentare fehlt.
  FParts.SummarizeItem := NewMenuItem(FParts.Menu, TAtlasIssueTextId.IssueSummaryMenu, TAtlasIssueTool.Summarize,
    FOnClick);
  FFrame.PopupMenu := FParts.Menu;
end;

/// <summary>Werkzeugleiste: Zurück, Vor, Beginnen, Beenden, Prüfen, Browser, Beobachten, Kennung, Anhängen,
/// Zusammenfassen, Aktualisieren.</summary>
procedure TAtlasIssueChrome.AddToolbar;
begin
  FParts.Tools := TFlowPanel.Create(FFrame);
  FParts.Tools.Height := FParts.Tools.ScaleValue(cToolbarHeight);
  FParts.Tools.Parent := FFrame;
  FParts.Tools.Align := alTop;
  FParts.Tools.BevelOuter := bvNone;
  FParts.Tools.ShowCaption := False;
  // Schmales Fenster: Knöpfe in die nächste Zeile statt abgeschnitten.
  FParts.Tools.AutoSize := True;
  FParts.Back := AddTool('◀', TAtlasIssueTool.Back);
  FParts.Back.Hint := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewBack);
  FParts.Back.Width := FParts.Back.ScaleValue(cArrowWidth);
  FParts.Forward := AddTool('▶', TAtlasIssueTool.Forward);
  FParts.Forward.Hint := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewForward);
  FParts.Forward.Width := FParts.Forward.ScaleValue(cArrowWidth);
  FParts.Start := AddTool(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStart), TAtlasIssueTool.Start);
  FParts.Finish := AddHintedTool(TAtlasIssueTextId.IssuePreviewEnd, TAtlasIssueTextId.IssuePreviewEndHint,
    TAtlasIssueTool.Finish);
  FParts.Finish.Visible := False;
  FParts.Review := AddHintedTool(TAtlasIssueTextId.IssuePreviewReview, TAtlasIssueTextId.IssuePreviewReviewHint,
    TAtlasIssueTool.Review);
  FParts.Review.Visible := False;
  FParts.Browse := AddTool(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewBrowse), TAtlasIssueTool.Browse);
  FParts.Star := AddHintedTool(TAtlasIssueTextId.IssuePreviewStar, TAtlasIssueTextId.IssuePreviewStarHint,
    TAtlasIssueTool.Star);
  FParts.Star.Visible := False;
  FParts.CopyKey := AddTool(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCopyKey),
    TAtlasIssueTool.CopyKey);
  FParts.Attach := AddHintedTool(TAtlasIssueTextId.IssuePreviewAttach, TAtlasIssueTextId.IssuePreviewAttachHint,
    TAtlasIssueTool.Attach);
  FParts.Attach.Visible := False;
  FParts.Summarize := AddHintedTool(TAtlasIssueTextId.IssueSummaryButton, TAtlasIssueTextId.IssueSummaryHint,
    TAtlasIssueTool.Summarize);
  FParts.Summarize.Visible := False;
  AddMenu;
  FParts.Refresh := AddTool(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewRefresh),
    TAtlasIssueTool.Refresh);
end;

/// <summary>Leiste beim Laden und Zeile für Stand, Fehler und Hinweise mit Knopf zum Beheben.</summary>
procedure TAtlasIssueChrome.AddStatus;
begin
  FParts.Progress := TProgressBar.Create(FFrame);
  FParts.Progress.Parent := FFrame;
  FParts.Progress.Align := alTop;
  FParts.Progress.Top := FParts.Tools.Height;
  FParts.Progress.Height := FParts.Progress.ScaleValue(cProgressHeight);
  FParts.Progress.Style := pbstMarquee;
  FParts.Progress.Visible := False;
  FParts.Status := TPanel.Create(FFrame);
  FParts.Status.Parent := FFrame;
  FParts.Status.Align := alTop;
  FParts.Status.Top := FParts.Tools.Height + FParts.Status.ScaleValue(cStatusGap);
  FParts.Status.BevelOuter := bvNone;
  FParts.Status.Height := FParts.Status.ScaleValue(cStatusHeight);
  FParts.Status.ShowCaption := False;
  FParts.Status.Visible := False;
  FParts.Fix := TButton.Create(FFrame);
  FParts.Fix.Parent := FParts.Status;
  FParts.Fix.Align := alRight;
  FParts.Fix.AlignWithMargins := True;
  FParts.Fix.Width := FParts.Fix.ScaleValue(cFixWidth);
  FParts.Fix.Tag := cAtlasIssueToolTag + Ord(TAtlasIssueTool.Fix);
  FParts.Fix.OnClick := FOnClick;
  FParts.StatusLabel := TLabel.Create(FFrame);
  FParts.StatusLabel.Parent := FParts.Status;
  FParts.StatusLabel.Align := alClient;
  FParts.StatusLabel.AlignWithMargins := True;
  FParts.StatusLabel.Layout := tlCenter;
  FParts.StatusLabel.ShowAccelChar := False;
  FParts.StatusLabel.EllipsisPosition := epEndEllipsis;
end;

/// <summary>Beschriftung ACaption in APanel mit Ausrichtung AAlign; sie gehört dem Besitzer von APanel.</summary>
function NewPanelLabel(APanel: TPanel; AAlign: TAlign; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(APanel.Owner);
  Result.Parent := APanel;
  Result.Align := AAlign;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
end;

/// <summary>Kommentar schreiben (#1266): unten, nur mit CanWrite.</summary>
procedure TAtlasIssueChrome.AddCommentPanel;
begin
  FParts.CommentPanel := TPanel.Create(FFrame);
  FParts.CommentPanel.Parent := FFrame;
  FParts.CommentPanel.Align := alBottom;
  FParts.CommentPanel.BevelOuter := bvNone;
  FParts.CommentPanel.Height := FParts.CommentPanel.ScaleValue(cCommentHeight);
  FParts.CommentPanel.ShowCaption := False;
  FParts.CommentPanel.Visible := False;
  FParts.CommentHint := NewPanelLabel(FParts.CommentPanel, alTop,
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCommentHint));
  FParts.CommentNote := NewPanelLabel(FParts.CommentPanel, alBottom, '');
  FParts.CommentSend := TButton.Create(FFrame);
  FParts.CommentSend.Parent := FParts.CommentPanel;
  FParts.CommentSend.Align := alRight;
  FParts.CommentSend.AlignWithMargins := True;
  FParts.CommentSend.Width := FParts.CommentSend.ScaleValue(cSendWidth);
  FParts.CommentSend.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCommentSend);
  FParts.CommentSend.Tag := cAtlasIssueToolTag + Ord(TAtlasIssueTool.CommentSend);
  FParts.CommentSend.OnClick := FOnClick;
  // Kommentar-Editor (#1278): Strg+Enter sendet; Vorschläge, Textbausteine und Entwurf, sobald die IDE ihn bindet.
  FParts.Comment := TAtlasCommentEditor.Create(FFrame);
  FParts.Comment.Parent := FParts.CommentPanel;
  FParts.Comment.Align := alClient;
  FParts.Comment.AlignWithMargins := True;
  FParts.Comment.Tag := cAtlasIssueToolTag + Ord(TAtlasIssueTool.CommentSend);
  FParts.Comment.Events := TAtlasCommentEditorEvents.Create(FOnClick, nil);
  FParts.CommentEdit := FParts.Comment.Memo;
end;

/// <summary>Verborgener Reiter mit der Beschriftung ACaption in APages, im Besitz von AFrame.</summary>
function NewSheet(AFrame: TFrame; APages: TPageControl; const ACaption: string): TTabSheet;
begin
  Result := TTabSheet.Create(AFrame);
  Result.TabVisible := False;
  Result.PageControl := APages;
  Result.Caption := ACaption;
end;

/// <summary>Reiter „Details“ (Bildlauf mit dem Inhalt), „Entwicklung“ (#1269) und „Verlauf“ (#2451).</summary>
procedure TAtlasIssueChrome.AddPages;
begin
  FParts.Pages := TPageControl.Create(FFrame);
  FParts.Pages.Parent := FFrame;
  FParts.Pages.Align := alClient;
  // Ohne Reiter einhängen: Ein sichtbarer Reiter braucht das Fenster des PageControls (ApplyTabs in CreateWnd).
  FParts.DetailsSheet := NewSheet(FFrame, FParts.Pages,
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewTabDetails));
  FParts.DevelopmentSheet := NewSheet(FFrame, FParts.Pages,
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewTabDevelopment));
  FParts.HistorySheet := NewSheet(FFrame, FParts.Pages, TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.Tab));
  FParts.Pages.Tag := cAtlasIssueToolTag + Ord(TAtlasIssueTool.Pages);
  FParts.Pages.OnChange := FOnClick;
  FParts.Development := TAtlasIssueDevelopmentView.Create(FFrame);
  FParts.Development.Parent := FParts.DevelopmentSheet;
  FParts.Development.Align := alClient;
  FParts.History := TAtlasIssueHistoryList.Create(FFrame);
  FParts.History.Parent := FParts.HistorySheet;
  FParts.History.Align := alClient;
  AddDetails;
end;

procedure TAtlasIssueChrome.AddDetails;
begin
  FParts.Scroll := TScrollBox.Create(FFrame);
  FParts.Scroll.Parent := FParts.DetailsSheet;
  FParts.Scroll.Align := alClient;
  FParts.Scroll.BorderStyle := bsNone;
  FParts.Scroll.VertScrollBar.Tracking := True;
  FParts.Scroll.HorzScrollBar.Visible := False;
  TAtlasControlScaling.SetPadding(FParts.Scroll, cScrollPadSide, cScrollPadTop, cScrollPadSide, cScrollPadSide);
  FParts.Scroll.OnMouseWheel := ScrollWheel;
  FParts.Empty := TAtlasWrapLabel.Create(FFrame);
  FParts.Empty.Parent := FParts.Scroll;
  FParts.Empty.Align := alTop;
  FParts.Empty.AlignWithMargins := True;
  FParts.Empty.ShowAccelChar := False;
  FParts.Empty.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewEmpty);
end;

procedure TAtlasIssueChrome.AddFields(AStack: TAtlasIssueStack);
begin
  FParts.Fields := TAtlasIssueFieldsPlace.Create(FParts.DetailsSheet, FParts.Scroll, AStack);
  // Wie die Schalter des Frames: Die Steuerung schaltet sie ein (issues.preview.fields).
  FParts.Fields.Enabled := False;
end;

/// <summary>Alt+Links und Alt+Rechts blättern im Verlauf.</summary>
procedure TAtlasIssueChrome.AddActions;
begin
  FParts.Actions := TActionList.Create(FFrame);
  FParts.BackAction := TAction.Create(FFrame);
  FParts.BackAction.ActionList := FParts.Actions;
  FParts.BackAction.ShortCut := ShortCut(VK_LEFT, [ssAlt]);
  FParts.BackAction.Tag := cAtlasIssueToolTag + Ord(TAtlasIssueTool.Back);
  FParts.BackAction.OnExecute := FOnClick;
  FParts.ForwardAction := TAction.Create(FFrame);
  FParts.ForwardAction.ActionList := FParts.Actions;
  FParts.ForwardAction.ShortCut := ShortCut(VK_RIGHT, [ssAlt]);
  FParts.ForwardAction.Tag := cAtlasIssueToolTag + Ord(TAtlasIssueTool.Forward);
  FParts.ForwardAction.OnExecute := FOnClick;
end;

procedure TAtlasIssueChrome.ScrollWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  FParts.Scroll.VertScrollBar.Position := FParts.Scroll.VertScrollBar.Position - WheelDelta div 2;
  Handled := True;
end;

/// <summary>Knopf AButton der Leiste nach AEnabled bzw. mit AReason gesperrt; die Breite folgt der Beschriftung.
/// </summary>
procedure LockTool(ALocks: TAtlasControlLocks; AButton: TButton; AEnabled: Boolean; const AReason: string);
var
  mCaption: string;
begin
  mCaption := AButton.Caption;
  ALocks.Apply(AButton, AEnabled, AReason);
  // Nur mit dem Schloss: Sonst bliebe eine Breite nach Schrift oder DPI nicht stehen.
  if AButton.Caption <> mCaption then
  begin
    AButton.Width := ToolWidth(AButton);
  end;
end;

procedure TAtlasIssueChrome.UpdateComment(AHasDetails: Boolean; AFlags: TAtlasIssueFlags);
var
  mReason: string;
  mSending: Boolean;
begin
  mReason := FBarState.Locks.Comment;
  mSending := TAtlasIssueFlag.CommentSending in AFlags;
  FParts.CommentPanel.Visible := AHasDetails and (TAtlasIssueFlag.CanWrite in AFlags);
  FBarState.Controls.Apply(FParts.CommentSend, AHasDetails and not mSending, mReason);
  FParts.Comment.Commands.Lock(mSending or (mReason <> ''), mReason);
  FParts.CommentHint.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCommentHint);
  if mReason <> '' then
  begin
    FParts.CommentHint.Caption := TAtlasControlLocks.LockedCaption(mReason, mReason);
  end;
end;

procedure TAtlasIssueChrome.SetLocks(const ALocks: TAtlasIssueLocks);
begin
  FBarState.Locks := ALocks;
  UpdateButtons(FBarState.HasDetails, FBarState.Flags);
end;

procedure TAtlasIssueChrome.SetStar(const AStar: TAtlasTrackerStarState);
const
  cCaptions: array [Boolean] of TAtlasIssueTextId = (TAtlasIssueTextId.IssuePreviewStar,
    TAtlasIssueTextId.IssuePreviewStarred);
  cHints: array [Boolean] of TAtlasIssueTextId = (TAtlasIssueTextId.IssuePreviewStarHint,
    TAtlasIssueTextId.IssuePreviewStarredHint);
begin
  if AStar.Starred <> FBarState.Star.Starred then
  begin
    // Die Sperre merkt sich die alte Beschriftung: erst lösen; UpdateButtons sperrt neu.
    FBarState.Controls.Apply(FParts.Star, True, '');
    FParts.Star.Caption := TAtlasIssueStrings.Text(cCaptions[AStar.Starred]);
    FParts.Star.Hint := TAtlasIssueStrings.Text(cHints[AStar.Starred]);
    FParts.Star.Width := ToolWidth(FParts.Star);
  end;
  FBarState.Star := AStar;
  UpdateButtons(FBarState.HasDetails, FBarState.Flags);
end;

procedure TAtlasIssueChrome.UpdateButtons(AHasDetails: Boolean; AFlags: TAtlasIssueFlags);
var
  mLoading: Boolean;
begin
  mLoading := TAtlasIssueFlag.Loading in AFlags;
  LockTool(FBarState.Controls, FParts.Start, AHasDetails and (TAtlasIssueFlag.CanStart in AFlags),
    FBarState.Locks.Start);
  FBarState.HasDetails := AHasDetails;
  FBarState.Flags := AFlags;
  // Sichtbar je nach Zustand und Leiste anpassen; ein wieder gezeigter Knopf kommt an seinen Platz.
  FBarState.Bars.Apply;
  FParts.Finish.Enabled := AHasDetails and (TAtlasIssueFlag.CanEnd in AFlags);
  LockTool(FBarState.Controls, FParts.Review, True, FBarState.Locks.Review);
  UpdateComment(AHasDetails, AFlags);
  FParts.Browse.Enabled := AHasDetails;
  LockTool(FBarState.Controls, FParts.Star, AHasDetails and not FBarState.Star.Busy, FBarState.Star.Lock);
  FParts.CopyKey.Enabled := AHasDetails;
  LockTool(FBarState.Controls, FParts.Attach, AHasDetails, FBarState.Locks.Attach);
  FParts.AttachItem.Visible := TAtlasIssueFlag.CanAttach in AFlags;
  FParts.AttachItem.Enabled := AHasDetails and (FBarState.Locks.Attach = '');
  // Ein Menüeintrag hat keinen Tooltip: Der Grund steht in der Beschriftung.
  FParts.AttachItem.Caption := TAtlasControlLocks.MenuCaption(
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewAttachMenu), FBarState.Locks.Attach);
  FParts.SummarizeItem.Visible := AHasDetails and (TAtlasIssueFlag.CanSummarize in AFlags);
  FParts.Refresh.Enabled := AHasDetails or mLoading or FBarState.Reload;
  FParts.Refresh.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewRefresh);
  if mLoading then
  begin
    FParts.Refresh.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCancel);
  end;
  FParts.BackAction.Enabled := FParts.Back.Enabled;
  FParts.ForwardAction.Enabled := FParts.Forward.Enabled;
end;

procedure TAtlasIssueChrome.ShowStatusLine(const AText: string; AVisible: Boolean);
begin
  FParts.StatusLabel.Caption := AText;
  FParts.Fix.Visible := False;
  FParts.Status.Visible := AVisible;
end;

function FixCaption(AFix: TAtlasIssueFix): string;
begin
  Result := '';
  case AFix of
    TAtlasIssueFix.EnterToken:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFixToken);
    TAtlasIssueFix.Settings:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFixSettings);
    TAtlasIssueFix.Browser:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewBrowse);
    TAtlasIssueFix.Retry:
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFixRetry);
    TAtlasIssueFix.None:
      begin
        // Kein Knopf.
      end;
  end;
end;

procedure TAtlasIssueChrome.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  FFixKind := AFix;
  FParts.StatusLabel.Caption := AText;
  FParts.Fix.Visible := AFix <> TAtlasIssueFix.None;
  if FParts.Fix.Visible then
  begin
    FParts.Fix.Caption := FixCaption(AFix);
  end;
  FParts.Status.Visible := True;
end;

procedure TAtlasIssueChrome.HideStatus;
begin
  FBarState.Reload := False;
  FParts.Status.Visible := False;
end;

procedure TAtlasIssueChrome.LoadingChanged(AValue, AHasDetails: Boolean);
var
  mLoading: string;
begin
  mLoading := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewLoading);
  FParts.Progress.Visible := AValue;
  FBarState.Reload := not AValue and not AHasDetails and FParts.Status.Visible and
    (FParts.StatusLabel.Caption = mLoading);
  if AValue then
  begin
    ShowStatusLine(mLoading, not AHasDetails);
  end
  else if FBarState.Reload then
  begin
    FParts.Status.Visible := False;
  end;
end;

procedure TAtlasIssueChrome.BusyChanged(AValue: Boolean);
var
  mSaving: string;
begin
  mSaving := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistSaving);
  if AValue then
  begin
    ShowStatusLine(mSaving, True);
  end
  else if FParts.StatusLabel.Caption = mSaving then
  begin
    FParts.Status.Visible := False;
  end;
end;

procedure TAtlasIssueChrome.SendingChanged(AValue: Boolean);
begin
  if AValue then
  begin
    FParts.CommentNote.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCommentSending);
  end;
end;

procedure TAtlasIssueChrome.SetCommentDraft(const AText: string);
begin
  if not FParts.CommentPanel.Visible or FParts.CommentEdit.ReadOnly then
  begin
    Exit;
  end;
  FParts.CommentEdit.Text := AText;
  if FParts.CommentEdit.Showing and FParts.CommentEdit.CanFocus then
  begin
    FParts.CommentEdit.SetFocus;
  end;
end;

procedure TAtlasIssueChrome.AddCommentDraft(const ADraft: string);
var
  mEditor: TAtlasCommentEditor;
begin
  mEditor := FParts.Comment;
  if mEditor.Rules = nil then
  begin
    Exit;
  end;
  mEditor.Previewing := False;
  // Über den Text des Memos wie getippt: So wird der Entwurf auch gespeichert.
  mEditor.Memo.Text := AdjustLineBreaks(mEditor.Rules.WithDraft(mEditor.Memo.Text, ADraft), tlbsCRLF);
  if mEditor.Memo.Showing and mEditor.Memo.CanFocus then
  begin
    mEditor.Memo.SetFocus;
    mEditor.Memo.SelStart := Length(mEditor.Memo.Text);
  end;
end;

procedure TAtlasIssueChrome.CommentDone(const AError: string);
begin
  FParts.CommentNote.Caption := AError;
  // Gesendet: Feld leeren und den Entwurf löschen; bei einem Fehler bleibt beides.
  if AError = '' then
  begin
    FParts.Comment.Sent;
  end;
end;

function TAtlasIssueChrome.CommentText: string;
begin
  Result := StringReplace(Trim(FParts.CommentEdit.Text), #13#10, #10, [rfReplaceAll]);
end;

/// <summary>Reiter ATab von AParts.</summary>
function SheetOf(const AParts: TAtlasIssueFrameParts; ATab: TAtlasIssueTab): TTabSheet;
begin
  Result := AParts.DetailsSheet;
  case ATab of
    TAtlasIssueTab.Development:
      Result := AParts.DevelopmentSheet;
    TAtlasIssueTab.History:
      Result := AParts.HistorySheet;
    TAtlasIssueTab.Details:
      begin
        // Vorgabe oben.
      end;
  end;
end;

procedure TAtlasIssueChrome.ApplyTabs(AFlags: TAtlasIssueFlags);
var
  mActive: TTabSheet;
begin
  // Sichtbare Reiter brauchen das Fenster des PageControls; ohne bleibt es bei den Schaltern.
  if not FFrame.HandleAllocated then
  begin
    Exit;
  end;
  mActive := FParts.Pages.ActivePage;
  FParts.DevelopmentSheet.TabVisible := TAtlasIssueFlag.Development in AFlags;
  FParts.HistorySheet.TabVisible := TAtlasIssueFlag.History in AFlags;
  // Mit nur einem Reiter keine Reiterleiste.
  FParts.DetailsSheet.TabVisible := FParts.DevelopmentSheet.TabVisible or FParts.HistorySheet.TabVisible;
  if (mActive = nil) or not mActive.TabVisible then
  begin
    mActive := FParts.DetailsSheet;
  end;
  FParts.Pages.ActivePage := mActive;
end;

function TAtlasIssueChrome.SelectPage(ATab: TAtlasIssueTab): Boolean;
var
  mSheet: TTabSheet;
begin
  mSheet := SheetOf(FParts, ATab);
  Result := FParts.Pages.ActivePage <> mSheet;
  if Result then
  begin
    FParts.Pages.ActivePage := mSheet;
  end;
end;

function TAtlasIssueChrome.SelectedPage: TAtlasIssueTab;
begin
  Result := TAtlasIssueTab.Details;
  if FParts.Pages.ActivePage = FParts.DevelopmentSheet then
  begin
    Result := TAtlasIssueTab.Development;
  end
  else if FParts.Pages.ActivePage = FParts.HistorySheet then
  begin
    Result := TAtlasIssueTab.History;
  end;
end;

procedure TAtlasIssueChrome.SetHistory(ACanBack, ACanForward: Boolean);
begin
  FParts.Back.Enabled := ACanBack;
  FParts.Forward.Enabled := ACanForward;
end;

procedure TAtlasIssueChrome.ApplyColors(const AColors: TAtlasColors);
begin
  FParts.Scroll.Color := TColor(AColors.Surface);
  FParts.Scroll.ParentBackground := False;
  FParts.Development.ApplyColors(AColors);
  FParts.History.ApplyColors(AColors);
  FParts.Fields.ApplyColors(AColors);
  FParts.Empty.Font.Color := TColor(AColors.Muted);
  FParts.CommentHint.Font.Color := TColor(AColors.Muted);
  FParts.CommentNote.Font.Color := TColor(AColors.Muted);
  FParts.Comment.Preview.ApplyColors(AColors);
end;

end.
