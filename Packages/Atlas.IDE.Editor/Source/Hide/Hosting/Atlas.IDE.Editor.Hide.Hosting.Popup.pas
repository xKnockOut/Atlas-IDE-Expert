/// <summary>Fensterteil von „Ausblenden“: Menü zum Element und Hinweis mit „Rückgängig“.</summary>
/// <remarks>
/// „Ausblenden“ direkt am Element (#628), Fensterteil (nur VCL):
/// - TAtlasHideMenu baut das Menü zum Element: „Nur hier ausblenden“, „In
///   dieser Datei ausblenden“, „&lt;Elemente&gt; überall ausblenden“, Trennlinie,
///   „Einstellungen dazu …“. Ein Bereich steht nur da, wenn das Element ihn
///   anbietet (TAtlasHideTarget.Offers). Liegen an der Stelle mehrere Elemente
///   (etwa Befund und Inlay-Hint), bekommt jedes ein Untermenü mit seinem Namen.
///   Ob ein Bereich wirklich geht (Projektordner, .atlas an), prüft erst die
///   Ausführung und meldet den Grund; so bleibt kein Eintrag ohne Erklärung grau.
/// - TAtlasHideNoticeWindow ist der kurze Hinweis danach: „Ausgeblendet ·
///   Rückgängig“ und darunter, was geschehen ist. Er nimmt dem Editor nie den
///   Fokus, steht unter dem Element und verschwindet nach VisibleMs von selbst,
///   solange die Maus nicht darüber steht.
/// Die Namen der Elemente (Einzahl und Mehrzahl) stehen hier, damit Menü,
/// Hinweis und Befehlspalette dieselben verwenden.</remarks>
unit Atlas.IDE.Editor.Hide.Hosting.Popup;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Menus,
  Vcl.ExtCtrls,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.Vcl.Popup.Window;

type
  /// <summary>Gewählter Eintrag: Bereich für ein Element oder „Einstellungen dazu …“.</summary>
  TAtlasHideChoice = record
    Target: TAtlasHideTarget;
    Scope: TAtlasHideScope;
    /// <summary>„Einstellungen dazu …“ statt eines Bereichs.</summary>
    Settings: Boolean;
  end;

  /// <summary>Menü „Ausblenden“ zu den Elementen an einer Stelle.</summary>
  TAtlasHideMenu = class(TComponent)
  private
    FMenu: TPopupMenu;
    FChoices: TArray<TAtlasHideChoice>;
    FOnChoose: TProc<TAtlasHideChoice>;
    /// <summary>Klick auf einen Eintrag: wählt die Wahl mit seiner Nummer; Fehler gehen an die Sicherung.</summary>
    procedure ItemClick(Sender: TObject);
    /// <summary>Neuer Menüeintrag ACaption unter AOwner; „&amp;“ im Namen bleibt sichtbar.</summary>
    function NewItem(AOwner: TMenuItem; const ACaption: string): TMenuItem;
    /// <summary>Neuer Eintrag ACaption unter AParent für die Wahl AChoice.</summary>
    procedure AddChoice(AParent: TMenuItem; const ACaption: string; const AChoice: TAtlasHideChoice);
    /// <summary>Einträge für jeden Bereich, den ATarget anbietet, unter AParent.</summary>
    procedure AddTarget(AParent: TMenuItem; const ATarget: TAtlasHideTarget);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Menü für ATargets neu aufbauen; gleiche Elemente nur einmal (das erste zählt).</summary>
    procedure Build(const ATargets: TArray<TAtlasHideTarget>);
    /// <summary>Wie ein Klick auf den Eintrag mit der Nummer AIndex (Reihenfolge von Choices).</summary>
    procedure Choose(AIndex: Integer);
    /// <summary>Zeigt das Menü an der Bildschirmstelle.</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Name des Elements, Einzahl oder Mehrzahl, wie im Menü.</summary>
    class function ElementName(AElement: TAtlasDrawnElement; APlural: Boolean): string; static;
    /// <summary>Beschriftung des Eintrags für AScope (Überall mit dem Namen in der Mehrzahl).</summary>
    class function ScopeCaption(AElement: TAtlasDrawnElement; AScope: TAtlasHideScope): string; static;
    /// <summary>Das gebaute Kontextmenü.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Alle wählbaren Einträge in der Reihenfolge des Menüs.</summary>
    property Choices: TArray<TAtlasHideChoice> read FChoices;
    /// <summary>Aufruf mit der gewählten Wahl.</summary>
    property OnChoose: TProc<TAtlasHideChoice> read FOnChoose write FOnChoose;
  end;

  /// <summary>Hinweis unter dem Element nach dem Ausblenden, wahlweise mit „Rückgängig“; schließt nach einigen
  /// Sekunden.</summary>
  TAtlasHideNoticeWindow = class(TAtlasLayoutPopupWindow)
  public const
    cVisibleMs = 6000;
    /// <summary>Abstand unter dem Element, logische Pixel.</summary>
    cGap = 4;
  private
    FTitle: string;
    FDetail: string;
    FUndoRect: TRect;
    FUndoHot: Boolean;
    FCanUndo: Boolean;
    FTimer: TTimer;
    FOnUndo: TNotifyEvent;
    /// <summary>Zeit abgelaufen: schließt, außer die Maus steht auf dem Hinweis.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>„  ·  Rückgängig“ ab AX in der Zeile AY (nur mit FCanUndo); merkt FUndoRect.</summary>
    procedure LayoutUndo(ADraw: Boolean; var AX: Integer; AY, ATextHeight: Integer);
    /// <summary>Maus verlässt den Hinweis: „Rückgängig“ nicht mehr hervorheben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    function Layout(ADraw: Boolean): TSize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt den Hinweis unter APoint (Bildschirm): ATitle fett (leer: nur ADetail), dahinter
    /// „Rückgängig“, sofern ACanUndo, darunter ADetail.</summary>
    procedure ShowNotice(const ATitle, ADetail: string; ACanUndo: Boolean; const APoint: TPoint);
    /// <summary>Blendet den Hinweis aus und hält den Zeitgeber an.</summary>
    procedure Dismiss;
    /// <summary>Wie ein Klick auf „Rückgängig“.</summary>
    procedure ClickUndo;
    /// <summary>Fläche von „Rückgängig“ nach dem letzten Layout; leer ohne.</summary>
    function UndoRect: TRect;
    /// <summary>Lage für AWidth × AHeight unter APoint, ganz in AWorkArea.</summary>
    class function PlaceBelow(const APoint: TPoint; AWidth, AHeight, AGap: Integer;
      const AWorkArea: TRect): TRect; static;
    /// <summary>Fette Überschrift; leer ohne.</summary>
    property Title: string read FTitle;
    /// <summary>Text unter der Überschrift.</summary>
    property Detail: string read FDetail;
    /// <summary>Zeigt der Hinweis „Rückgängig“?</summary>
    property CanUndo: Boolean read FCanUndo;
    /// <summary>Zeitgeber, der den Hinweis schließt.</summary>
    property Timer: TTimer read FTimer;
    /// <summary>Klick auf „Rückgängig“.</summary>
    property OnUndo: TNotifyEvent read FOnUndo write FOnUndo;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.Hide.Hosting.Texts,
  Atlas.Vcl.Popup.Accessibility;

const
  cPad = 10;
  cRowGap = 4;

{ TAtlasHideMenu }

constructor TAtlasHideMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMenu := TPopupMenu.Create(Self);
  FMenu.AutoHotkeys := maManual;
end;

procedure TAtlasHideMenu.ItemClick(Sender: TObject);
begin
  try
    Choose(TMenuItem(Sender).Tag);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hide, E);
  end;
end;

function TAtlasHideMenu.NewItem(AOwner: TMenuItem; const ACaption: string): TMenuItem;
begin
  Result := TMenuItem.Create(FMenu);
  // Kein & als Zugriffstaste aus Namen wie „Testunit-Lens“.
  Result.Caption := StringReplace(ACaption, '&', '&&', [rfReplaceAll]);
  AOwner.Add(Result);
end;

procedure TAtlasHideMenu.AddChoice(AParent: TMenuItem; const ACaption: string; const AChoice: TAtlasHideChoice);
var
  mItem: TMenuItem;
begin
  mItem := NewItem(AParent, ACaption);
  mItem.Tag := Length(FChoices);
  mItem.OnClick := ItemClick;
  FChoices := FChoices + [AChoice];
end;

procedure TAtlasHideMenu.AddTarget(AParent: TMenuItem; const ATarget: TAtlasHideTarget);
var
  mScope: TAtlasHideScope;
  mChoice: TAtlasHideChoice;
begin
  for mScope := Low(TAtlasHideScope) to High(TAtlasHideScope) do
  begin
    if ATarget.Offers(mScope) then
    begin
      mChoice := Default(TAtlasHideChoice);
      mChoice.Target := ATarget;
      mChoice.Scope := mScope;
      AddChoice(AParent, ScopeCaption(ATarget.Element, mScope), mChoice);
    end;
  end;
  NewItem(AParent, '-');
  mChoice := Default(TAtlasHideChoice);
  mChoice.Target := ATarget;
  mChoice.Scope := TAtlasHideScope.Everywhere;
  mChoice.Settings := True;
  AddChoice(AParent, TAtlasHideTexts.Text(TAtlasHideTextId.HideSettings), mChoice);
end;

procedure TAtlasHideMenu.Build(const ATargets: TArray<TAtlasHideTarget>);
var
  mTargets: TArray<TAtlasHideTarget>;
  mTarget, mSeen: TAtlasHideTarget;
  mKnown: Boolean;
  mSub: TMenuItem;
begin
  FMenu.Items.Clear;
  FChoices := nil;
  mTargets := nil;
  for mTarget in ATargets do
  begin
    mKnown := False;
    for mSeen in mTargets do
    begin
      if mSeen.Element = mTarget.Element then
      begin
        mKnown := True;
      end;
    end;
    if not mKnown then
    begin
      mTargets := mTargets + [mTarget];
    end;
  end;
  if Length(mTargets) = 1 then
  begin
    AddTarget(FMenu.Items, mTargets[0]);
  end
  else
  begin
    for mTarget in mTargets do
    begin
      mSub := NewItem(FMenu.Items, ElementName(mTarget.Element, False));
      AddTarget(mSub, mTarget);
    end;
  end;
end;

procedure TAtlasHideMenu.Choose(AIndex: Integer);
var
  mChoice: TAtlasHideChoice;
begin
  if (AIndex < 0) or (AIndex > High(FChoices)) then
  begin
    Exit;
  end;
  mChoice := FChoices[AIndex];
  if Assigned(FOnChoose) then
  begin
    FOnChoose(mChoice);
  end;
end;

procedure TAtlasHideMenu.Popup(const APoint: TPoint);
begin
  if FMenu.Items.Count > 0 then
  begin
    FMenu.Popup(APoint.X, APoint.Y);
  end;
end;

class function TAtlasHideMenu.ElementName(AElement: TAtlasDrawnElement; APlural: Boolean): string;
const
  cSingular: array[TAtlasDrawnElement] of TAtlasHideTextId = (TAtlasHideTextId.ElementCodeLensMetrics,
    TAtlasHideTextId.ElementCodeLensTests, TAtlasHideTextId.ElementCodeLensTestUnit,
    TAtlasHideTextId.ElementBlockEndLabels, TAtlasHideTextId.ElementInlayHints, TAtlasHideTextId.ElementProblems,
    TAtlasHideTextId.ElementNotes, TAtlasHideTextId.ElementBookmarks, TAtlasHideTextId.ElementPairColors,
    TAtlasHideTextId.ElementPairGuides, TAtlasHideTextId.ElementPairOwners, TAtlasHideTextId.ElementInactiveDim,
    TAtlasHideTextId.ElementCompletionPreview, TAtlasHideTextId.ElementUnusedUses,
    TAtlasHideTextId.ElementRecursion, TAtlasHideTextId.ElementInlineDiagnostics,
    TAtlasHideTextId.ElementInlayTypeHints, TAtlasHideTextId.ElementGitGutter, TAtlasHideTextId.ElementGitBlame,
    TAtlasHideTextId.ElementPatternPreview, TAtlasHideTextId.ElementGutterColumn,
    TAtlasHideTextId.ElementSelectionMatches, TAtlasHideTextId.ElementInlayDefineHints,
    TAtlasHideTextId.ElementInlayCharHints, TAtlasHideTextId.ElementQuickBookmarks,
    TAtlasHideTextId.ElementInlayMethodHints, TAtlasHideTextId.ElementExitPoints,
    TAtlasHideTextId.ElementReassigned, TAtlasHideTextId.ElementLearnedSuggestions,
    TAtlasHideTextId.ElementCodeLensCoveredBy, TAtlasHideTextId.ElementThreadsInSource,
    TAtlasHideTextId.ElementCodeLensUntested, TAtlasHideTextId.ElementTestCoverage,
    TAtlasHideTextId.ElementOwnershipHints, TAtlasHideTextId.ElementMutationResults,
    TAtlasHideTextId.ElementMovableUses, TAtlasHideTextId.ElementAssistantEdits,
    TAtlasHideTextId.ElementIssueCounts);
  cPlural: array[TAtlasDrawnElement] of TAtlasHideTextId = (TAtlasHideTextId.ElementCodeLensMetricsPlural,
    TAtlasHideTextId.ElementCodeLensTestsPlural, TAtlasHideTextId.ElementCodeLensTestUnitPlural,
    TAtlasHideTextId.ElementBlockEndLabelsPlural, TAtlasHideTextId.ElementInlayHintsPlural,
    TAtlasHideTextId.ElementProblemsPlural, TAtlasHideTextId.ElementNotesPlural,
    TAtlasHideTextId.ElementBookmarksPlural, TAtlasHideTextId.ElementPairColorsPlural,
    TAtlasHideTextId.ElementPairGuidesPlural, TAtlasHideTextId.ElementPairOwnersPlural,
    TAtlasHideTextId.ElementInactiveDimPlural, TAtlasHideTextId.ElementCompletionPreviewPlural,
    TAtlasHideTextId.ElementUnusedUsesPlural, TAtlasHideTextId.ElementRecursionPlural,
    TAtlasHideTextId.ElementInlineDiagnosticsPlural, TAtlasHideTextId.ElementInlayTypeHintsPlural,
    TAtlasHideTextId.ElementGitGutterPlural, TAtlasHideTextId.ElementGitBlamePlural,
    TAtlasHideTextId.ElementPatternPreviewPlural, TAtlasHideTextId.ElementGutterColumnPlural,
    TAtlasHideTextId.ElementSelectionMatchesPlural, TAtlasHideTextId.ElementInlayDefineHintsPlural,
    TAtlasHideTextId.ElementInlayCharHintsPlural, TAtlasHideTextId.ElementQuickBookmarksPlural,
    TAtlasHideTextId.ElementInlayMethodHintsPlural, TAtlasHideTextId.ElementExitPointsPlural,
    TAtlasHideTextId.ElementReassignedPlural, TAtlasHideTextId.ElementLearnedSuggestionsPlural,
    TAtlasHideTextId.ElementCodeLensCoveredByPlural, TAtlasHideTextId.ElementThreadsInSourcePlural,
    TAtlasHideTextId.ElementCodeLensUntestedPlural, TAtlasHideTextId.ElementTestCoveragePlural,
    TAtlasHideTextId.ElementOwnershipHintsPlural, TAtlasHideTextId.ElementMutationResultsPlural,
    TAtlasHideTextId.ElementMovableUsesPlural, TAtlasHideTextId.ElementAssistantEditsPlural,
    TAtlasHideTextId.ElementIssueCountsPlural);
begin
  if APlural then
  begin
    Result := TAtlasHideTexts.Text(cPlural[AElement]);
  end
  else
  begin
    Result := TAtlasHideTexts.Text(cSingular[AElement]);
  end;
end;

class function TAtlasHideMenu.ScopeCaption(AElement: TAtlasDrawnElement; AScope: TAtlasHideScope): string;
begin
  case AScope of
    TAtlasHideScope.Here:
      Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideHere);
    TAtlasHideScope.InFile:
      Result := TAtlasHideTexts.Text(TAtlasHideTextId.HideInFile);
  else
    Result := TAtlasHideTexts.Fmt(TAtlasHideTextId.HideEverywhere, [ElementName(AElement, True)]);
  end;
end;

{ TAtlasHideNoticeWindow }

constructor TAtlasHideNoticeWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.Hide;
  SetAccessible(cUiaToolTipControlType, TAtlasHideTexts.Text(TAtlasHideTextId.HideNotice));
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cVisibleMs;
  FTimer.OnTimer := TimerTick;
end;

procedure TAtlasHideNoticeWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button = mbLeft) and not FUndoRect.IsEmpty and PtInRect(FUndoRect, Point(X, Y)) then
  begin
    ClickUndo;
  end;
end;

procedure TAtlasHideNoticeWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot: Boolean;
begin
  inherited;
  mHot := not FUndoRect.IsEmpty and PtInRect(FUndoRect, Point(X, Y));
  if mHot then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
  if mHot <> FUndoHot then
  begin
    FUndoHot := mHot;
    Invalidate;
  end;
end;

procedure TAtlasHideNoticeWindow.TimerTick(Sender: TObject);
begin
  try
    // Wer auf den Hinweis zeigt, will vielleicht zurücknehmen: noch einmal so lange.
    if IsShown and PtInRect(BoundsRect, Mouse.CursorPos) then
    begin
      Exit;
    end;
    Dismiss;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hide, E);
  end;
end;

function TAtlasHideNoticeWindow.Layout(ADraw: Boolean): TSize;
var
  mX, mY, mTextHeight, mWidth: Integer;
  mDetail: string;
begin
  Canvas.Font := UIFont;
  mTextHeight := Canvas.TextHeight('Wg');
  mX := Scale(cPad);
  mY := Scale(cPad);
  if ADraw then
  begin
    Canvas.Brush.Style := bsClear;
  end;
  // Ohne Überschrift steht der Text in der ersten Zeile, in Textfarbe.
  mDetail := FDetail;
  if FTitle <> '' then
  begin
    Canvas.Font.Style := [fsBold];
    PutRun(ADraw, mX, mY, FTitle, Colors.Text);
    Canvas.Font.Style := [];
  end
  else
  begin
    PutRun(ADraw, mX, mY, mDetail, Colors.Text);
    mDetail := '';
  end;
  LayoutUndo(ADraw, mX, mY, mTextHeight);
  mWidth := mX;
  if mDetail <> '' then
  begin
    mY := mY + mTextHeight + Scale(cRowGap);
    mX := Scale(cPad);
    PutRun(ADraw, mX, mY, mDetail, Colors.Muted);
    mWidth := Max(mWidth, mX);
  end;
  if ADraw then
  begin
    Canvas.Brush.Style := bsSolid;
  end;
  Result.cx := mWidth + Scale(cPad);
  Result.cy := mY + mTextHeight + Scale(cPad);
end;

procedure TAtlasHideNoticeWindow.LayoutUndo(ADraw: Boolean; var AX: Integer; AY, ATextHeight: Integer);
var
  mUndo: string;
begin
  FUndoRect := TRect.Empty;
  if not FCanUndo then
  begin
    Exit;
  end;
  mUndo := TAtlasHideTexts.Text(TAtlasHideTextId.HideUndo);
  PutRun(ADraw, AX, AY, '  ·  ', Colors.Muted);
  FUndoRect := Rect(AX, AY, AX + Canvas.TextWidth(mUndo), AY + ATextHeight);
  if ADraw and FUndoHot then
  begin
    Canvas.Font.Style := [fsUnderline];
  end;
  PutRun(ADraw, AX, AY, mUndo, Colors.Accent);
  Canvas.Font.Style := [];
end;

procedure TAtlasHideNoticeWindow.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if FUndoHot then
  begin
    FUndoHot := False;
    Invalidate;
  end;
end;

procedure TAtlasHideNoticeWindow.ShowNotice(const ATitle, ADetail: string; ACanUndo: Boolean;
  const APoint: TPoint);
var
  mSize: TSize;
begin
  FTitle := ATitle;
  FDetail := ADetail;
  FCanUndo := ACanUndo;
  FUndoHot := False;
  HandleNeeded;
  mSize := Layout(False);
  ShowAt(PlaceBelow(APoint, mSize.cx, mSize.cy, Scale(cGap), WorkAreaAt(APoint)));
  Announce(Trim(ATitle + ' ' + ADetail));
  FTimer.Enabled := False;
  FTimer.Interval := cVisibleMs;
  FTimer.Enabled := True;
end;

procedure TAtlasHideNoticeWindow.Dismiss;
begin
  FTimer.Enabled := False;
  FUndoHot := False;
  HidePopup;
end;

procedure TAtlasHideNoticeWindow.ClickUndo;
begin
  if not FCanUndo then
  begin
    Exit;
  end;
  Dismiss;
  if Assigned(FOnUndo) then
  begin
    FOnUndo(Self);
  end;
end;

function TAtlasHideNoticeWindow.UndoRect: TRect;
begin
  Result := FUndoRect;
end;

class function TAtlasHideNoticeWindow.PlaceBelow(const APoint: TPoint; AWidth, AHeight, AGap: Integer;
  const AWorkArea: TRect): TRect;
var
  mLeft, mTop: Integer;
begin
  mLeft := APoint.X;
  mTop := APoint.Y + AGap;
  // Unten kein Platz: über die Stelle.
  if mTop + AHeight > AWorkArea.Bottom then
  begin
    mTop := APoint.Y - AGap - AHeight;
  end;
  if mLeft + AWidth > AWorkArea.Right then
  begin
    mLeft := AWorkArea.Right - AWidth;
  end;
  mLeft := Max(mLeft, AWorkArea.Left);
  mTop := Max(mTop, AWorkArea.Top);
  Result := Rect(mLeft, mTop, mLeft + AWidth, mTop + AHeight);
end;

end.
