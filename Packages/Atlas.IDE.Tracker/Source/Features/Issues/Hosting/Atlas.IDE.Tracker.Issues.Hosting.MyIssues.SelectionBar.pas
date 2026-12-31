/// <summary>Auswahl in „Meine Issues“ (#3804): Link „Auswählen“, Leiste und Kästchen an den Zeilen.</summary>
/// <remarks>
/// Rechts über der Liste steht „Auswählen“. Danach zeigt jede Zeile ein
/// Kästchen, und darüber erscheint die Leiste:
///   3 Issues ausgewählt   Alle Treffer (37)   Befehl …   Auswahl beenden
///   2 geändert, 1 abgelehnt. Das abgelehnte bleibt ausgewählt.
/// - Solange ausgewählt wird, haken Klick und Strg+Klick eine Zeile an,
///   Umschalt+Klick einen Bereich; „Beginnen“ und die anderen Knöpfe bleiben,
///   was sie sind. Esc beendet die Auswahl.
/// - Die Teile der Leiste brechen um, wenn die Kachel schmal ist.
/// - Was ausgewählt ist, hält TAtlasIssuesSelection. Antworten der Quelle
///   halten nur sie fest, nicht die Kachel, die inzwischen weg sein kann.
/// - Aktionen gehen über die Nachrichtenschleife an die Quelle.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionBar;

interface

uses
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Canvas,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Selection,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks;

type
  /// <summary>Zeichenfläche der Liste, die Esc meldet.</summary>
  TAtlasPickCanvas = class(TAtlasStyledCanvas)
  private
    /// <summary>Esc gedrückt; nil = die Taste gehört dem Fenster.</summary>
    FOnEscape: TNotifyEvent;
    /// <summary>Holt Esc, bevor das Formular die Taste nimmt.</summary>
    procedure CMWantSpecialKey(var AMessage: TMessage); message CM_WANTSPECIALKEY;
  protected
    /// <summary>Meldet Esc.</summary>
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    /// <summary>Esc gedrückt; nur gesetzt, solange ausgewählt wird.</summary>
    property OnEscape: TNotifyEvent read FOnEscape write FOnEscape;
  end;

  /// <summary>Arbeit mit der Quelle.</summary>
  TAtlasIssuesPickWork = reference to procedure(const ABulk: IAtlasIssuesBulk);

  /// <summary>Woher die Leiste ihre Quelle bekommt; alle Felder sind gesetzt.</summary>
  TAtlasIssuesPickActions = record
    /// <summary>Werkzeuge der Quelle; nil ohne Quelle.</summary>
    Tools: TFunc<IAtlasIssuesTools>;
    /// <summary>Führt die Arbeit nach dem eigenen Ereignis aus.</summary>
    Later: TProc<TAtlasIssuesPickWork>;
    /// <summary>Auswahl geändert: Ansicht neu anordnen und zeichnen.</summary>
    Changed: TProc;
  end;

  /// <summary>Steuerelemente der Auswahl über der Liste.</summary>
  TAtlasIssuesPickParts = record
    /// <summary>„Auswählen“ über der Liste.</summary>
    Choose: TLabel;
    /// <summary>Leiste.</summary>
    Bar: TFlowPanel;
    /// <summary>„3 Issues ausgewählt“.</summary>
    Count: TLabel;
    /// <summary>„Alle Treffer (37)“.</summary>
    All: TLabel;
    /// <summary>„Befehl …“.</summary>
    Command: TLabel;
    /// <summary>„Auswahl beenden“.</summary>
    Finish: TLabel;
    /// <summary>Ergebnis des letzten Laufs unter der Leiste.</summary>
    Note: TAtlasWrapLabel;
  end;

  /// <summary>Link „Auswählen“, Leiste und Kästchen.</summary>
  TAtlasIssuesPickBar = class
  public const
    /// <summary>Kantenlänge des Kästchens.</summary>
    cBoxSize = 13;
    /// <summary>Abstand vom Kästchen zur Kennung.</summary>
    cBoxGap = 8;
  private
    /// <summary>Quelle und Ansicht.</summary>
    FActions: TAtlasIssuesPickActions;
    /// <summary>Steuerelement für Skalierung und Farben.</summary>
    FHost: TWinControl;
    /// <summary>Zeichenfläche der Liste.</summary>
    FCanvas: TAtlasPickCanvas;
    /// <summary>Was ausgewählt ist.</summary>
    FSelection: TAtlasIssuesSelection;
    /// <summary>Hält FSelection.</summary>
    FSelectionRef: IInterface;
    /// <summary>Steuerelemente; sie gehören der Ansicht.</summary>
    FParts: TAtlasIssuesPickParts;
    /// <summary>Gezeigter Stand.</summary>
    FView: TAtlasIssuesView;
    /// <summary>Angebot „Alle Treffer“ dazu.</summary>
    FHits: TAtlasPickHits;
    /// <summary>Der Dialog geht auf oder ist offen; danach bekommt die Liste den Fokus zurück.</summary>
    FCommanding: Boolean;
    /// <summary>Teil der Leiste mit dem Hinweis AHint; mit AClick ein Link.</summary>
    function NewPart(const AHint: string; const AClick: TNotifyEvent): TLabel;
    /// <summary>Beschriftet und sperrt die Teile der Leiste.</summary>
    procedure UpdateParts;
    /// <summary>Lässt sich hier überhaupt etwas auswählen?</summary>
    function Selectable: Boolean;
    /// <summary>Welche Abfrage AView zeigt: Eine andere beginnt mit leerer Auswahl. In den Gesamtansichten zählen
    /// Projekt, Abfrage und Zusatzfilter der IDE nicht: Dort zeigt jedes Projekt seine eigene Abfrage.</summary>
    class function ContextOf(const AView: TAtlasIssuesView): string; static;
    /// <summary>Die Auswahl hat sich geändert.</summary>
    procedure SelectionChanged;
    /// <summary>Holt alle Treffer; ihre Antwort geht an die Auswahl.</summary>
    procedure AskAll;
    /// <summary>Klick auf „Auswählen“.</summary>
    procedure ChooseClick(Sender: TObject);
    /// <summary>Klick auf „Alle Treffer“.</summary>
    procedure AllClick(Sender: TObject);
    /// <summary>Klick auf „Befehl …“: Dialog öffnen.</summary>
    procedure CommandClick(Sender: TObject);
    /// <summary>Klick auf „Auswahl beenden“ oder Esc.</summary>
    procedure FinishClick(Sender: TObject);
    /// <summary>Haken im Kästchen ABox.</summary>
    procedure PaintTick(ACanvas: TCanvas; const ABox: TRect);
  public
    /// <summary>„Auswählen“ rechts in AHead, die Leiste verborgen in AHost; AHost gibt die Steuerelemente frei.
    /// </summary>
    constructor Create(AHost, AHead: TWinControl; const AActions: TAtlasIssuesPickActions);
    /// <summary>Löst sich von der Auswahl; Antworten, die noch kommen, erreichen die Leiste nicht.</summary>
    destructor Destroy; override;
    /// <summary>Stand AView übernehmen: Sichtbarkeit, Zeilen und Beschriftungen.</summary>
    procedure Update(const AView: TAtlasIssuesView);
    /// <summary>Leiste und Hinweis ab ATop anordnen.</summary>
    procedure Place(ATop: Integer);
    /// <summary>Höhe der sichtbaren Teile.</summary>
    function Height: Integer;
    /// <summary>Gehört ein Klick auf AHit der Auswahl? Knöpfe und Links der Liste nicht.</summary>
    function Takes(const AHit: TAtlasIssuesHit): Boolean;
    /// <summary>Klick auf AHit mit AShift; False, wenn er nicht der Auswahl gehört.</summary>
    function Click(const AHit: TAtlasIssuesHit; AShift: TShiftState): Boolean;
    /// <summary>Hinweis an der Zeile AIndex: warum sie sich nicht auswählen lässt; '' = sie lässt sich.</summary>
    function LockText(AIndex: Integer): string;
    /// <summary>Einzug der Zeilen für das Kästchen; 0, solange nicht ausgewählt wird.</summary>
    function Inset: Integer;
    /// <summary>Hintergrund und Kästchen der Zeile AIndex in AArea; das Kästchen beginnt bei ALeft, seine Mitte
    /// liegt bei AMiddle.</summary>
    procedure PaintRow(ACanvas: TCanvas; AIndex: Integer; const AArea: TRect; ALeft, AMiddle: Integer);
    /// <summary>Fußzeile zur Auswahl; '' ohne. Ein Hinweis der Quelle geht vor.</summary>
    function FooterText: string;
    /// <summary>Zeichenfläche der Liste; nach dem Erzeugen setzen.</summary>
    property Canvas: TAtlasPickCanvas read FCanvas write FCanvas;
    /// <summary>Was ausgewählt ist.</summary>
    property Selection: TAtlasIssuesSelection read FSelection;
    /// <summary>Steuerelemente über der Liste.</summary>
    property Parts: TAtlasIssuesPickParts read FParts;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text,
  Winapi.Windows,
  System.UITypes,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionTexts;

const
  /// <summary>Rand um „Auswählen“ und den Hinweis.</summary>
  cMargin = 4;
  /// <summary>Rand rechts von „Auswählen“, zur Klappliste daneben.</summary>
  cChooseGap = 10;
  /// <summary>Abstand zwischen den Teilen der Leiste, je Seite.</summary>
  cPartGap = 6;
  /// <summary>Abrundung des Kästchens.</summary>
  cBoxRadius = 3;
  /// <summary>Strichstärke des Hakens.</summary>
  cTickWidth = 2;
  /// <summary>Die Ecken des Hakens stehen in Teilen der Kantenlänge.</summary>
  cTickGrid = 12;
  /// <summary>Ecken des Hakens.</summary>
  cTick: array[0..2] of TPoint = ((X: 3; Y: 6), (X: 5; Y: 9), (X: 10; Y: 3));
  /// <summary>Trennt die Angaben des Kontexts; kommt in keiner vor.</summary>
  cContextSeparator = #1;

/// <summary>Holt alle Treffer, nach denen ASelection gefragt hat, und gibt sie ihr mit ATicket. In einer eigenen
/// Routine: Die Antwort hält so nur die Auswahl fest.</summary>
function HitsWork(ASelection: TAtlasIssuesSelection; ATicket: Integer): TAtlasIssuesPickWork;
var
  mKeep: IInterface;
  mAsked: TAtlasPickRow;
begin
  mKeep := ASelection;
  mAsked := ASelection.Asked;
  Result :=
    procedure(const ABulk: IAtlasIssuesBulk)
    begin
      ABulk.AllHits(mAsked.Project, mAsked.Place,
        procedure(const AIssues: TArray<TAtlasBulkIssue>; const AProblem: string)
        begin
          (mKeep as TAtlasIssuesSelection).TakeAll(ATicket, AIssues, AProblem);
        end);
    end;
end;

/// <summary>Zeigt den Dialog für die Auswahl ASelection aus ASource und gibt ihr das Ergebnis.</summary>
function CommandWork(ASelection: TAtlasIssuesSelection; const ASource: string): TAtlasIssuesPickWork;
var
  mKeep: IInterface;
  mSource, mProject, mPlace: string;
  mIssues: TArray<TAtlasBulkIssue>;
begin
  mKeep := ASelection;
  mSource := ASource;
  mProject := ASelection.Project;
  mPlace := ASelection.Place;
  mIssues := ASelection.Issues;
  Result :=
    procedure(const ABulk: IAtlasIssuesBulk)
    var
      mResult: TAtlasBulkResult;
    begin
      mResult := TAtlasBulkResult.Untouched(mIssues);
      try
        mResult := ABulk.Apply(mProject, mPlace, mSource, mIssues);
      finally
        (mKeep as TAtlasIssuesSelection).TakeResult(mResult);
      end;
    end;
end;

{ TAtlasPickCanvas }

procedure TAtlasPickCanvas.CMWantSpecialKey(var AMessage: TMessage);
begin
  inherited;
  if Assigned(FOnEscape) and (AMessage.WParam = VK_ESCAPE) then
  begin
    AMessage.Result := 1;
  end;
end;

procedure TAtlasPickCanvas.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited KeyDown(AKey, AShift);
  if Assigned(FOnEscape) and (AKey = VK_ESCAPE) and (AShift = []) then
  begin
    AKey := 0;
    FOnEscape(Self);
  end;
end;

{ TAtlasIssuesPickBar }

constructor TAtlasIssuesPickBar.Create(AHost, AHead: TWinControl; const AActions: TAtlasIssuesPickActions);
begin
  inherited Create;
  FHost := AHost;
  FActions := AActions;
  FSelection := TAtlasIssuesSelection.Create;
  FSelectionRef := FSelection;
  FSelection.OnChange := SelectionChanged;
  FParts.Choose := NewPart(TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.ChooseHint), ChooseClick);
  FParts.Choose.Visible := False;
  FParts.Choose.Align := alRight;
  TAtlasControlScaling.SetMargins(FParts.Choose, cMargin, cMargin, cChooseGap, 0);
  FParts.Choose.Parent := AHead;
  FParts.Bar := TFlowPanel.Create(AHost);
  FParts.Bar.Visible := False;
  FParts.Bar.Align := alTop;
  FParts.Bar.BevelOuter := bvNone;
  FParts.Bar.ShowCaption := False;
  FParts.Bar.ParentBackground := True;
  FParts.Bar.AutoWrap := True;
  FParts.Bar.AutoSize := True;
  FParts.Bar.Parent := AHost;
  FParts.Count := NewPart('', nil);
  FParts.Count.Parent := FParts.Bar;
  FParts.All := NewPart(TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.AllHitsHint), AllClick);
  FParts.All.Parent := FParts.Bar;
  FParts.Command := NewPart(TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.CommandHint), CommandClick);
  FParts.Command.Parent := FParts.Bar;
  FParts.Finish := NewPart(TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.FinishHint), FinishClick);
  FParts.Finish.Parent := FParts.Bar;
  FParts.Note := TAtlasWrapLabel.Create(AHost);
  FParts.Note.Visible := False;
  FParts.Note.Align := alTop;
  FParts.Note.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Note, cPartGap, 0, cPartGap, cMargin);
  FParts.Note.StyleElements := FParts.Note.StyleElements - [seFont];
  FParts.Note.Font.Color := TAtlasTrackerIssuesText.cYellowColor;
  FParts.Note.Parent := AHost;
end;

destructor TAtlasIssuesPickBar.Destroy;
begin
  // Die Steuerelemente gehören der Ansicht (Owner).
  FSelection.OnChange := nil;
  FSelectionRef := nil;
  inherited Destroy;
end;

function TAtlasIssuesPickBar.NewPart(const AHint: string; const AClick: TNotifyEvent): TLabel;
begin
  Result := TLabel.Create(FHost);
  Result.ShowAccelChar := False;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, cPartGap, cMargin, cPartGap, cMargin);
  Result.ShowHint := AHint <> '';
  Result.Hint := AHint;
  Result.OnClick := AClick;
  if Assigned(AClick) then
  begin
    Result.Cursor := crHandPoint;
    TAtlasUiTheme.UseFontColor(Result, clHotLight);
  end;
end;

/// <summary>Kennung der gewählten Abfrage von AView; '' ohne.</summary>
function QueryKeyOf(const AView: TAtlasIssuesView): string;
begin
  Result := '';
  if (AView.QueryIndex >= 0) and (AView.QueryIndex <= High(AView.Queries)) then
  begin
    Result := AView.Queries[AView.QueryIndex].Key;
  end;
end;

class function TAtlasIssuesPickBar.ContextOf(const AView: TAtlasIssuesView): string;
var
  mProject, mQuery, mExtra: string;
begin
  mProject := '';
  mQuery := '';
  mExtra := '';
  if (AView.ProjectKey <> cAllTrackerProjects) and (AView.ProjectKey <> cAllTrackersTogether) then
  begin
    mProject := AView.Project;
    mExtra := AView.Extra;
    mQuery := QueryKeyOf(AView);
  end;
  Result := string.Join(cContextSeparator, TArray<string>.Create(mProject, AView.ProjectKey, mQuery, mExtra,
    AView.Filter, AView.Together.Filter.LabelName, BoolToStr(AView.Together.Filter.OpenOnly),
    BoolToStr(AView.Together.Filter.MineOnly)));
end;

function TAtlasIssuesPickBar.Selectable: Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to FSelection.RowCount - 1 do
  begin
    Result := Result or FSelection.KnowsCommands(mIndex);
  end;
end;

procedure TAtlasIssuesPickBar.Update(const AView: TAtlasIssuesView);
var
  mTools: IAtlasIssuesTools;
  mBulk: IAtlasIssuesBulk;
  mOffered: Boolean;
begin
  FView := AView;
  FHits := TAtlasPickHits.ForView(AView);
  mBulk := nil;
  mTools := FActions.Tools();
  if mTools <> nil then
  begin
    mBulk := mTools.Bulk;
  end;
  mOffered := (mBulk <> nil) and mBulk.Offered;
  if mOffered then
  begin
    FSelection.Show(ContextOf(AView), mBulk.Rows(AView));
  end
  else if FSelection.Active then
  begin
    // Einstellung aus oder Quelle weg. Ohne Meldung: Der Aufrufer ordnet gerade an.
    FSelection.OnChange := nil;
    FSelection.Finish;
    FSelection.OnChange := SelectionChanged;
  end;
  FParts.Choose.Visible := mOffered and not FSelection.Active and Selectable;
  // Die Beschriftung misst ihren Text: erst mit Fenster, deshalb nicht beim Erzeugen.
  FParts.Choose.Caption := TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.Choose);
  if FCanvas <> nil then
  begin
    FCanvas.OnEscape := nil;
    if FSelection.Active then
    begin
      FCanvas.OnEscape := FinishClick;
    end;
  end;
  UpdateParts;
end;

procedure TAtlasIssuesPickBar.UpdateParts;
begin
  FParts.Count.Caption := TAtlasIssuesPickStrings.CountText(Length(FSelection.Issues));
  FParts.All.Caption := TAtlasIssuesPickStrings.AllText(FHits, FSelection.Loading);
  FParts.All.Visible := FHits.Offered and FSelection.KnowsCommands(0) and not FSelection.HasAll;
  FParts.All.Enabled := not FSelection.Loading and not FSelection.Busy;
  FParts.Command.Caption := TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.Command);
  FParts.Command.Enabled := FSelection.CanCommand;
  FParts.Finish.Caption := TAtlasIssuesPickStrings.Text(TAtlasIssuesPickTextId.Finish);
  FParts.Note.Caption := FSelection.Note;
  FParts.Bar.Visible := FSelection.Active;
  FParts.Note.Visible := FSelection.Active and (FSelection.Note <> '');
end;

procedure TAtlasIssuesPickBar.Place(ATop: Integer);
begin
  // Beim Einblenden ordnet die VCL nach Top: unter die Klapplisten, der Hinweis zuletzt.
  if FParts.Bar.Visible then
  begin
    FParts.Bar.Top := ATop;
  end;
  if FParts.Note.Visible then
  begin
    FParts.Note.Top := ATop + FParts.Bar.Height;
  end;
end;

function TAtlasIssuesPickBar.Height: Integer;
begin
  Result := TAtlasControls.OuterHeight(FParts.Bar) + TAtlasControls.OuterHeight(FParts.Note);
end;

procedure TAtlasIssuesPickBar.SelectionChanged;
begin
  if FCommanding and not FSelection.Busy then
  begin
    // Die Kachel hat kein Formular, das den Fokus nach dem Dialog zurückgibt: Ohne ihn geht Esc nicht.
    FCommanding := False;
    TAtlasControls.TakeFocus(FCanvas);
  end;
  FActions.Changed();
end;

procedure TAtlasIssuesPickBar.ChooseClick(Sender: TObject);
begin
  FSelection.Start;
  TAtlasControls.TakeFocus(FCanvas);
end;

procedure TAtlasIssuesPickBar.FinishClick(Sender: TObject);
begin
  FSelection.Finish;
end;

procedure TAtlasIssuesPickBar.AskAll;
var
  mTicket: Integer;
begin
  mTicket := FSelection.AskAll;
  FActions.Later(HitsWork(FSelection, mTicket));
end;

procedure TAtlasIssuesPickBar.AllClick(Sender: TObject);
begin
  if FHits.Asks then
  begin
    AskAll;
  end
  else
  begin
    FSelection.ChooseShown;
  end;
end;

procedure TAtlasIssuesPickBar.CommandClick(Sender: TObject);
var
  mWork: TAtlasIssuesPickWork;
begin
  if not FSelection.CanCommand then
  begin
    Exit;
  end;
  mWork := CommandWork(FSelection, TAtlasIssuesPickStrings.SourceOf(FView));
  FSelection.BeginCommand;
  FCommanding := True;
  FActions.Later(mWork);
end;

function TAtlasIssuesPickBar.Takes(const AHit: TAtlasIssuesHit): Boolean;
begin
  Result := FSelection.Active and (AHit.Index >= 0) and not (AHit.Kind in [TAtlasIssuesHitKind.None,
    TAtlasIssuesHitKind.Start, TAtlasIssuesHitKind.Assign, TAtlasIssuesHitKind.Filter, TAtlasIssuesHitKind.Continue,
    TAtlasIssuesHitKind.Dismiss]);
end;

function TAtlasIssuesPickBar.Click(const AHit: TAtlasIssuesHit; AShift: TShiftState): Boolean;
begin
  Result := Takes(AHit);
  if not Result then
  begin
    Exit;
  end;
  TAtlasControls.TakeFocus(FCanvas);
  if ssShift in AShift then
  begin
    FSelection.ChooseTo(AHit.Index);
  end
  else
  begin
    FSelection.Toggle(AHit.Index);
  end;
end;

function TAtlasIssuesPickBar.LockText(AIndex: Integer): string;
begin
  Result := TAtlasIssuesPickStrings.LockText(FSelection, AIndex);
end;

function TAtlasIssuesPickBar.Inset: Integer;
begin
  Result := 0;
  if FSelection.Active then
  begin
    Result := FHost.ScaleValue(cBoxSize) + FHost.ScaleValue(cBoxGap);
  end;
end;

procedure TAtlasIssuesPickBar.PaintTick(ACanvas: TCanvas; const ABox: TRect);
var
  mIndex, mLeft, mTop: Integer;
begin
  ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FHost, clHighlightText);
  ACanvas.Pen.Width := FHost.ScaleValue(cTickWidth);
  for mIndex := Low(cTick) to High(cTick) do
  begin
    mLeft := ABox.Left + ABox.Width * cTick[mIndex].X div cTickGrid;
    mTop := ABox.Top + ABox.Height * cTick[mIndex].Y div cTickGrid;
    if mIndex = Low(cTick) then
    begin
      ACanvas.MoveTo(mLeft, mTop);
    end
    else
    begin
      ACanvas.LineTo(mLeft, mTop);
    end;
  end;
  ACanvas.Pen.Width := 1;
end;

procedure TAtlasIssuesPickBar.PaintRow(ACanvas: TCanvas; AIndex: Integer; const AArea: TRect; ALeft,
  AMiddle: Integer);
var
  mBox: TRect;
  mSize: Integer;
  mChosen: Boolean;
begin
  if not FSelection.Active then
  begin
    Exit;
  end;
  mChosen := FSelection.IsChosen(AIndex);
  ACanvas.Brush.Style := bsClear;
  if mChosen then
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := TColor(TAtlasUiTheme.Colors.AccentSoft);
    ACanvas.FillRect(AArea);
    ACanvas.Brush.Color := TAtlasUiTheme.SystemColor(FHost, clHighlight);
    ACanvas.Pen.Color := ACanvas.Brush.Color;
  end
  else if FSelection.CanChoose(AIndex) then
  begin
    ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FHost, clWindowText);
  end
  else
  begin
    // Gesperrt: blass wie ein gesperrtes Kästchen; der Hinweis nennt den Grund.
    ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FHost, clBtnFace);
  end;
  mSize := FHost.ScaleValue(cBoxSize);
  mBox := TRect.Create(ALeft, AMiddle - mSize div 2, ALeft + mSize, AMiddle - mSize div 2 + mSize);
  ACanvas.RoundRect(mBox.Left, mBox.Top, mBox.Right, mBox.Bottom, FHost.ScaleValue(cBoxRadius),
    FHost.ScaleValue(cBoxRadius));
  if mChosen then
  begin
    PaintTick(ACanvas, mBox);
  end;
  ACanvas.Brush.Style := bsClear;
end;

function TAtlasIssuesPickBar.FooterText: string;
begin
  Result := '';
  if FView.Notice = '' then
  begin
    Result := TAtlasIssuesPickStrings.FooterText(FSelection);
  end;
end;

end.
