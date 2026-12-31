/// <summary>„Regel erklären“: Katalogtext einer Prüfregel mit Beschreibung und Beispielen falsch und richtig.</summary>
/// <remarks>
/// „Regel erklären“ (#909): Katalogtext einer Prüfregel aus dem Fenster
/// „Atlas-Prüfung“. Oben Name und Kennung, bei experimentellen Regeln die
/// Marke „Experimentell“ (#834), darunter die Beschreibung und die Beispiele
/// falsch und richtig in Festbreitenschrift. Esc oder „Schließen“ schließt.
/// Compilermeldungen (#54): Titel „Meldung E2003“, nach der Beschreibung die
/// typische Ursache, unten links „Im DocWiki öffnen“.
/// Aufbau:
/// - Die Knöpfe stehen in einer eigenen Leiste am unteren Rand (alBottom, Knöpfe
///   alLeft/alRight); der Text kann sie nicht überdecken.
/// - Der Inhalt liegt in einer Rollfläche (alClient, nur senkrecht rollbar). Ihre
///   Elemente stapeln mit alTop; jedes bekommt vor Align und Parent eine Oberkante
///   unter dem bisher untersten, sonst ordnet die VCL gleiche Oberkanten beliebig
///   (die Überschrift „Richtig:“ fehlte).
/// - Texte brechen über TAtlasWrapLabel bei jeder Breite neu um; ein TLabel
///   behielte die Höhe der Anfangsbreite und liefe unten aus dem Fenster.
/// - Die Beispiele sind so hoch wie ihre Zeilen und rollen nur waagrecht, wenn
///   die längste Zeile nicht passt. Breite, DPI-Wechsel und Ziehen rechnen das
///   in ContentResize neu.
/// - Die Anfangsgröße folgt dem Inhalt: breiter für lange Codezeilen, so hoch
///   wie der Text, höchstens ein Anteil des Arbeitsbereichs des Monitors.
/// Erklären an der Stelle (#2618): Mit Angaben zur Stelle (TAtlasRuleExplanation.HasLocation) steht über der
/// allgemeinen Erklärung „Wahrscheinlich hier“ (Datei, Zeile, Codezeile, Falle mit Korrektur), die sichere Korrektur
/// mit „Korrigieren …“, „Weitere Ursachen“ und je Atlas-Regel, die die Meldung schon beim Tippen bringt, „Zur Regel“.
/// Reine VCL; den Katalog, das Öffnen von Links, die Korrektur und den Sprung zur Regel liefert der Aufrufer.</remarks>
unit Atlas.Vcl.Problems.Explain;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Katalogtext einer Regel (Atlas.Plugin.Problems.Explanation).</summary>
  TAtlasRuleExplanation = Atlas.Plugin.Problems.Explanation.TAtlasRuleExplanation;

  TAtlasRuleExplainDialog = class;

  /// <summary>Abschnitte zur Stelle der Meldung in der Erklärung (#2618): Hinweis auf Folgefehler und verschobene
  /// Zeile, „Wahrscheinlich hier“ mit Fallen, sichere Korrektur, weitere Ursachen, Atlas-Regeln und Hinweise zum
  /// Katalog. Die Bausteine legt der Dialog (AddText); die Korrektur und der Sprung zur Regel liefert der Aufrufer.
  /// </summary>
  TAtlasExplainLocation = class(TComponent)
  private
    FDialog: TAtlasRuleExplainDialog;
    FLikely: TLabel;
    FSource: TLabel;
    FFix: TButton;
    FRuleButtons: TArray<TButton>;
    FOnFix: TProc;
    FOnOpenRule: TProc<string>;
    /// <summary>Zeile mit einem Knopf links (alTop) unter dem bisher untersten Element; der Knopf ruft AClick.
    /// </summary>
    function AddButtonRow(const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Eine Falle: Titel, Grund und Korrektur.</summary>
    procedure AddTrap(const ATrap: TAtlasExplainTrap);
    /// <summary>Fügt die weiteren markierten Ursachen aus AExplanation hinzu.</summary>
    procedure AddOtherCauses(const AExplanation: TAtlasRuleExplanation);
    /// <summary>Fügt je Regel aus AExplanation einen Text und einen Knopf zur Regel hinzu.</summary>
    procedure AddRules(const AExplanation: TAtlasRuleExplanation);
    /// <summary>Knopf „Korrigieren …“: ruft OnFix und schließt den Dialog, denn die Erklärung ist danach
    /// veraltet.</summary>
    procedure FixClick(Sender: TObject);
    /// <summary>Knopf „Zur Regel“: reicht die Kennung der Regel an OnOpenRule.</summary>
    procedure RuleClick(Sender: TObject);
  public
    /// <summary>Abschnitte zur Stelle für den Dialog ADialog.</summary>
    constructor CreateFor(ADialog: TAtlasRuleExplainDialog);
    /// <summary>Abschnitte anlegen, nur mit Angaben zur Stelle.</summary>
    procedure Build(const AExplanation: TAtlasRuleExplanation);
    /// <summary>„Korrigieren …“: zeigt die Vorschau und wendet die Korrektur an; ohne Zuweisung tut der Knopf nichts.
    /// </summary>
    property OnFix: TProc read FOnFix write FOnFix;
    /// <summary>„Zur Regel“: zeigt die Erklärung der Regel mit der übergebenen Kennung.</summary>
    property OnOpenRule: TProc<string> read FOnOpenRule write FOnOpenRule;
    /// <summary>„Wahrscheinlich hier“; nil ohne Falle mit Merkmal.</summary>
    property LikelyLabel: TLabel read FLikely;
    /// <summary>Datei, Zeile und Codezeile der Meldung; nil ohne.</summary>
    property SourceLabel: TLabel read FSource;
    /// <summary>„Korrigieren …“; nil ohne sichere Korrektur.</summary>
    property FixButton: TButton read FFix;
    /// <summary>„Zur Regel“ je Atlas-Regel.</summary>
    property RuleButtons: TArray<TButton> read FRuleButtons;
  end;

  TAtlasRuleExplainDialog = class(TAtlasDialog)
  private
    FContent: TScrollBox;
    FButtons: TPanel;
    FTitle: TLabel;
    FMark: TLabel;
    FDescription: TLabel;
    FCause: TLabel;
    FDocWiki: TButton;
    FOpenUrl: TProc<string>;
    FBadHeading: TLabel;
    FBad: TMemo;
    FGoodHeading: TLabel;
    FGood: TMemo;
    FClose: TButton;
    FFitting: Boolean;
    FLocation: TAtlasExplainLocation;
    /// <summary>Überschrift AHeading in AColor und darunter das Beispiel AText.</summary>
    function AddExample(const AHeading: string; AColor: TColor; const AText: string; out AHeadingLabel: TLabel): TMemo;
    /// <summary>Leiste am unteren Rand: „Schließen“ rechts, „Im DocWiki öffnen“ links (#54, nur mit AUrl); die
    /// Adresse hält der Knopf im Hint.</summary>
    procedure AddButtonBar(const AUrl: string);
    /// <summary>Knopf „Im DocWiki öffnen“: öffnet den Link über OpenUrl.</summary>
    procedure DocWikiClick(Sender: TObject);
    /// <summary>Größe der Rollfläche geändert: passt die Höhe der Beispiele an die Breite an.</summary>
    procedure ContentResize(Sender: TObject);
    /// <summary>Anfangsgröße nach dem Inhalt, begrenzt auf den Arbeitsbereich; kleinste Größe festlegen.</summary>
    procedure FitToContent;
    /// <summary>Überschrift „Typische Ursache“ und ACause (#54), nur mit Ursache.</summary>
    procedure AddCause(const ACause: string);
  protected
    /// <summary>Mausrad über dem ganzen Fenster rollt den Inhalt, auch wenn ein Knopf den Fokus hat.</summary>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    /// <summary>Dialog zur Erklärung AExplanation.</summary>
    constructor CreateDialog(AOwner: TComponent; const AExplanation: TAtlasRuleExplanation);
    /// <summary>Beschriftung unter dem bisher Untersten der Rollfläche; bricht mit der Breite um.</summary>
    function AddText(const ACaption: string): TLabel;
    /// <summary>Oberkante unter dem bisher untersten Element der Rollfläche.</summary>
    function ContentBottom: Integer;
    /// <summary>Dialog zeigen; AOpenUrl öffnet den DocWiki-Link (#54).</summary>
    class procedure Execute(const AExplanation: TAtlasRuleExplanation; const AOpenUrl: TProc<string>); overload; static;
    /// <summary>Wie oben; AOnFix („Korrigieren …“) und AOnOpenRule („Zur Regel“) gehören zur Erklärung an der Stelle
    /// (#2618); nil = ohne Knopf.</summary>
    class procedure Execute(const AExplanation: TAtlasRuleExplanation; const AOpenUrl: TProc<string>;
      const AOnFix: TProc; const AOnOpenRule: TProc<string>); overload; static;
    /// <summary>Name und Kennung der Regel.</summary>
    property TitleLabel: TLabel read FTitle;
    /// <summary>Marke für experimentelle Regeln.</summary>
    property MarkLabel: TLabel read FMark;
    /// <summary>Beschreibung der Regel.</summary>
    property DescriptionLabel: TLabel read FDescription;
    /// <summary>Typische Ursache einer Compilermeldung (#54); nil ohne.</summary>
    property CauseLabel: TLabel read FCause;
    /// <summary>„Im DocWiki öffnen“ (#54); nil ohne Link.</summary>
    property DocWikiButton: TButton read FDocWiki;
    /// <summary>Öffnet den DocWiki-Link (#54); ohne Zuweisung tut der Knopf nichts.</summary>
    property OpenUrl: TProc<string> read FOpenUrl write FOpenUrl;
    /// <summary>Abschnitte zur Stelle (#2618) mit „Korrigieren …“ und „Zur Regel“.</summary>
    property Location: TAtlasExplainLocation read FLocation;
    /// <summary>Rollfläche mit Text und Beispielen.</summary>
    property Content: TScrollBox read FContent;
    /// <summary>Leiste mit „Schließen“ (und „Im DocWiki öffnen“) am unteren Rand.</summary>
    property ButtonBar: TPanel read FButtons;
    /// <summary>Überschrift des falschen Beispiels.</summary>
    property BadHeading: TLabel read FBadHeading;
    /// <summary>Falsches Beispiel in Festbreitenschrift.</summary>
    property BadMemo: TMemo read FBad;
    /// <summary>Überschrift des richtigen Beispiels.</summary>
    property GoodHeading: TLabel read FGoodHeading;
    /// <summary>Richtiges Beispiel in Festbreitenschrift.</summary>
    property GoodMemo: TMemo read FGood;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Graphics,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Plugin.Diagnostics.GridLayout,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Problems.Texts;

const
  cGap = 8;
  cDialogWidth = 560;
  cDialogHeight = 420;
  cDialogMinWidth = 360;
  cDialogMinHeight = 220;
  cButtonBarHeight = 44;
  cCloseWidth = 90;
  cDocWikiWidth = 140;
  cRowHeight = 32;
  cRowButtonWidth = 130;
  cCodeFont = 'Consolas';
  cCodeFontSize = 9;
  /// <summary>Rand und Innenabstand eines Beispiels oben und unten bzw. links und rechts, logische Pixel.</summary>
  cMemoChrome = 10;
  /// <summary>Zeilen je Rastung des Mausrads.</summary>
  cWheelLines = 3;
  cBadColor = $003C3CD8;
  cGoodColor = $0050A030;
  cMarkColor = $000080C0;

/// <summary>Breite der längsten Zeile und Zeilenhöhe eines Beispiels in Gerätepixeln (0 ohne Beispiel).</summary>
procedure MeasureCode(AMemo: TMemo; out AWidth, ALineHeight: Integer);
var
  mDC: HDC;
  mCanvas: TCanvas;
  mIndex: Integer;
begin
  AWidth := 0;
  ALineHeight := 0;
  if AMemo = nil then
  begin
    Exit;
  end;
  mDC := GetDC(0);
  mCanvas := TCanvas.Create;
  try
    mCanvas.Handle := mDC;
    mCanvas.Font := AMemo.Font;
    ALineHeight := mCanvas.TextHeight('Wg');
    for mIndex := 0 to AMemo.Lines.Count - 1 do
    begin
      AWidth := Max(AWidth, mCanvas.TextWidth(AMemo.Lines[mIndex]));
    end;
  finally
    mCanvas.Handle := 0;
    mCanvas.Free;
    ReleaseDC(0, mDC);
  end;
end;

/// <summary>Höhe und waagrechte Rollleiste eines Beispiels nach Zeilen, längster Zeile und Breite.</summary>
procedure FitCode(AMemo: TMemo);
var
  mWidth, mLineHeight, mHeight, mChrome: Integer;
  // Vcl.StdCtrls.TScrollStyle ist veraltet (W1000): der Typ aus System.UITypes.
  mScrollBars: System.UITypes.TScrollStyle;
begin
  if AMemo = nil then
  begin
    Exit;
  end;
  MeasureCode(AMemo, mWidth, mLineHeight);
  mChrome := MulDiv(cMemoChrome, AMemo.CurrentPPI, 96);
  mHeight := Max(1, AMemo.Lines.Count) * mLineHeight + mChrome;
  mScrollBars := ssNone;
  if mWidth > AMemo.Width - mChrome then
  begin
    mScrollBars := ssHorizontal;
    mHeight := mHeight + MulDiv(GetSystemMetrics(SM_CYHSCROLL), AMemo.CurrentPPI, Screen.PixelsPerInch);
  end;
  if AMemo.ScrollBars <> mScrollBars then
  begin
    AMemo.ScrollBars := mScrollBars;
  end;
  AMemo.Height := mHeight;
end;

/// <summary>Titel „Regel …“ bzw. „Meldung …“ (Compilermeldungen tragen einen DocWiki-Link, #54).</summary>
function TitleOf(const AExplanation: TAtlasRuleExplanation): string;
begin
  if AExplanation.DocWiki <> '' then
  begin
    Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainMessageTitle, [AExplanation.Id]);
  end
  else
  begin
    Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainTitle, [AExplanation.Id]);
  end;
end;

type
  /// <summary>Rollfläche des Dialogs, die auch Bruchteile einer Raste des Mausrads sammelt (Touchpad).</summary>
  TRuleContentBox = class(TScrollBox)
  private
    /// <summary>Teil der Drehung, der noch nicht gerollt ist.</summary>
    FWheelRest: Integer;
  public
    /// <summary>Rollt um die Drehung AWheelDelta, je Raste cWheelLines Zeilen der Höhe ALineHeight.</summary>
    procedure Roll(AWheelDelta, ALineHeight: Integer);
  end;

{ TRuleContentBox }

procedure TRuleContentBox.Roll(AWheelDelta, ALineHeight: Integer);
begin
  VertScrollBar.Position := VertScrollBar.Position + TAtlasGridLayout.WheelPixels(FWheelRest, AWheelDelta, cWheelLines,
    ALineHeight, Height);
end;

{ TAtlasRuleExplainDialog }

constructor TAtlasRuleExplainDialog.CreateDialog(AOwner: TComponent; const AExplanation: TAtlasRuleExplanation);
begin
  inherited CreateDialog(AOwner, TitleOf(AExplanation), cDialogWidth);
  BorderStyle := bsSizeToolWin;
  BorderIcons := [biSystemMenu];
  KeyPreview := True;
  ClientHeight := ScaleValue(cDialogHeight);
  AddButtonBar(AExplanation.DocWiki);

  FContent := TRuleContentBox.Create(Self);
  FContent.BorderStyle := bsNone;
  FContent.ParentColor := True;
  FContent.HorzScrollBar.Visible := False;
  FContent.VertScrollBar.Tracking := True;
  FContent.Align := alClient;
  FContent.Parent := Self;

  FTitle := AddText(AExplanation.Name);
  FTitle.Font.Style := [fsBold];
  if AExplanation.Name = '' then
  begin
    FTitle.Caption := AExplanation.Id;
  end;
  FMark := AddText(TAtlasStrings.Text(TAtlasTextId.ProblemsExperimental));
  FMark.Font.Color := cMarkColor;
  FMark.Visible := AExplanation.Experimental;
  FLocation := TAtlasExplainLocation.CreateFor(Self);
  FLocation.Build(AExplanation);
  FDescription := AddText(AExplanation.Description);
  AddCause(AExplanation.Cause);
  if AExplanation.Bad <> '' then
  begin
    FBad := AddExample(TAtlasStrings.Text(TAtlasTextId.ProblemsExplainBad), cBadColor, AExplanation.Bad, FBadHeading);
  end;
  if AExplanation.Good <> '' then
  begin
    FGood := AddExample(TAtlasStrings.Text(TAtlasTextId.ProblemsExplainGood), cGoodColor, AExplanation.Good,
      FGoodHeading);
  end;
  FContent.OnResize := ContentResize;
  FitToContent;
  ActiveControl := FClose;
end;

procedure TAtlasRuleExplainDialog.AddButtonBar(const AUrl: string);
begin
  FButtons := TPanel.Create(Self);
  // Lage vor Align und Parent, siehe AddText.
  FButtons.Top := ClientHeight;
  FButtons.Height := ScaleValue(cButtonBarHeight);
  FButtons.BevelOuter := bvNone;
  FButtons.ShowCaption := False;
  FButtons.Align := alBottom;
  FButtons.Parent := Self;
  FClose := TButton.Create(Self);
  FClose.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainClose);
  FClose.Width := ScaleValue(cCloseWidth);
  FClose.AlignWithMargins := True;
  FClose.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap));
  FClose.Align := alRight;
  FClose.Parent := FButtons;
  FClose.Cancel := True;
  FClose.Default := True;
  FClose.ModalResult := mrOk;
  if AUrl = '' then
  begin
    Exit;
  end;
  FDocWiki := TButton.Create(Self);
  FDocWiki.Hint := AUrl;
  FDocWiki.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainDocWiki);
  FDocWiki.Width := ScaleValue(cDocWikiWidth);
  FDocWiki.AlignWithMargins := True;
  FDocWiki.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap));
  FDocWiki.Align := alLeft;
  FDocWiki.Parent := FButtons;
  FDocWiki.OnClick := DocWikiClick;
end;

function TAtlasRuleExplainDialog.ContentBottom: Integer;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := 0;
  for mIndex := 0 to FContent.ControlCount - 1 do
  begin
    mControl := FContent.Controls[mIndex];
    Result := Max(Result, mControl.Top + mControl.Height + mControl.Margins.Bottom + 1);
  end;
end;

function TAtlasRuleExplainDialog.AddText(const ACaption: string): TLabel;
begin
  Result := TAtlasWrapLabel.Create(Self);
  // Lage vor Align und Parent: alTop ordnet nach der Oberkante, gleiche Oberkanten in beliebiger Reihenfolge.
  Result.Top := ContentBottom;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cGap div 2), ScaleValue(cGap), 0);
  Result.Caption := ACaption;
  Result.Align := alTop;
  Result.Parent := FContent;
end;

function TAtlasRuleExplainDialog.AddExample(const AHeading: string; AColor: TColor; const AText: string;
  out AHeadingLabel: TLabel): TMemo;
begin
  AHeadingLabel := AddText(AHeading);
  AHeadingLabel.Font.Color := AColor;
  Result := TMemo.Create(Self);
  Result.Top := ContentBottom;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cGap), ScaleValue(2), ScaleValue(cGap), 0);
  Result.ReadOnly := True;
  Result.ScrollBars := ssNone;
  Result.WordWrap := False;
  Result.Font.Name := cCodeFont;
  Result.Font.Size := cCodeFontSize;
  Result.Align := alTop;
  Result.Parent := FContent;
  Result.Lines.Text := AText;
  FitCode(Result);
end;

procedure TAtlasRuleExplainDialog.ContentResize(Sender: TObject);
begin
  // Neue Höhe der Beispiele kann die senkrechte Rollleiste ein- oder ausblenden und damit die Breite wieder ändern.
  if FFitting then
  begin
    Exit;
  end;
  FFitting := True;
  try
    FitCode(FBad);
    FitCode(FGood);
  finally
    FFitting := False;
  end;
end;

procedure TAtlasRuleExplainDialog.FitToContent;
var
  mLimit: TSize;
  mBad, mGood, mLineHeight, mCodeWidth, mWidth, mHeight, mPass: Integer;
begin
  mLimit := MaxInitialSize;
  // Breiter, damit die längste Codezeile ohne Rollen passt; Rand, Rollleiste und Rahmen dazu.
  MeasureCode(FBad, mBad, mLineHeight);
  MeasureCode(FGood, mGood, mLineHeight);
  mCodeWidth := Max(mBad, mGood) + ScaleValue(2 * cGap + cMemoChrome) +
    MulDiv(GetSystemMetrics(SM_CXVSCROLL), CurrentPPI, Screen.PixelsPerInch);
  mWidth := Min(Max(ClientWidth, mCodeWidth), mLimit.cx);
  ClientWidth := Max(mWidth, ScaleValue(cDialogMinWidth));
  // Ohne Fenster ordnet die VCL nicht an: Breiten und damit Umbruch und Höhen wären die vorläufigen.
  HandleNeeded;
  Realign;
  ContentResize(nil);
  // Zweimal: Fällt mit der neuen Höhe die Rollleiste weg, wird der Inhalt breiter und damit niedriger.
  for mPass := 1 to 2 do
  begin
    mHeight := ContentBottom + ScaleValue(cGap) + FButtons.Height;
    ClientHeight := Max(Min(mHeight, mLimit.cy), ScaleValue(cDialogMinHeight));
  end;
  Constraints.MinWidth := Width - ClientWidth + ScaleValue(cDialogMinWidth);
  Constraints.MinHeight := Height - ClientHeight + ScaleValue(cDialogMinHeight);
end;

function TAtlasRuleExplainDialog.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result or (FContent = nil) then
  begin
    Exit;
  end;
  TRuleContentBox(FContent).Roll(WheelDelta, Canvas.TextHeight('Wg'));
  Result := True;
end;

procedure TAtlasRuleExplainDialog.DocWikiClick(Sender: TObject);
begin
  if Assigned(FOpenUrl) then
  begin
    FOpenUrl(FDocWiki.Hint);
  end;
end;

procedure TAtlasRuleExplainDialog.AddCause(const ACause: string);
var
  mHeading: TLabel;
begin
  if ACause = '' then
  begin
    Exit;
  end;
  mHeading := AddText(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainCause));
  mHeading.Font.Style := [fsBold];
  FCause := AddText(ACause);
end;

class procedure TAtlasRuleExplainDialog.Execute(const AExplanation: TAtlasRuleExplanation;
  const AOpenUrl: TProc<string>);
begin
  Execute(AExplanation, AOpenUrl, nil, nil);
end;

class procedure TAtlasRuleExplainDialog.Execute(const AExplanation: TAtlasRuleExplanation;
  const AOpenUrl: TProc<string>; const AOnFix: TProc; const AOnOpenRule: TProc<string>);
var
  mDialog: TAtlasRuleExplainDialog;
begin
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, AExplanation);
  mDialog.OpenUrl := AOpenUrl;
  mDialog.Location.OnFix := AOnFix;
  mDialog.Location.OnOpenRule := AOnOpenRule;
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasExplainLocation }

constructor TAtlasExplainLocation.CreateFor(ADialog: TAtlasRuleExplainDialog);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
end;

function TAtlasExplainLocation.AddButtonRow(const ACaption: string; AClick: TNotifyEvent): TButton;
var
  mRow: TPanel;
begin
  mRow := TPanel.Create(FDialog);
  // Lage vor Align und Parent, siehe AddText.
  mRow.Top := FDialog.ContentBottom;
  mRow.Height := FDialog.ScaleValue(cRowHeight);
  mRow.BevelOuter := bvNone;
  mRow.ShowCaption := False;
  mRow.ParentColor := True;
  mRow.ParentBackground := True;
  mRow.Align := alTop;
  mRow.Parent := FDialog.Content;
  Result := TButton.Create(FDialog);
  Result.Caption := ACaption;
  Result.Width := FDialog.ScaleValue(cRowButtonWidth);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(FDialog.ScaleValue(cGap), FDialog.ScaleValue(2), FDialog.ScaleValue(cGap),
    FDialog.ScaleValue(2));
  Result.Align := alLeft;
  Result.Parent := mRow;
  Result.OnClick := AClick;
end;

procedure TAtlasExplainLocation.AddTrap(const ATrap: TAtlasExplainTrap);
var
  mTitle: string;
begin
  mTitle := ATrap.Title;
  if ATrap.FromProject then
  begin
    mTitle := mTitle + ' (' + TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainProjectTrap) + ')';
  end;
  FDialog.AddText(mTitle).Font.Style := [fsBold];
  if ATrap.Reason <> '' then
  begin
    FDialog.AddText(ATrap.Reason);
  end;
  if ATrap.Fix <> '' then
  begin
    FDialog.AddText(ATrap.Fix);
  end;
end;

procedure TAtlasExplainLocation.Build(const AExplanation: TAtlasRuleExplanation);
var
  mTrap: TAtlasExplainTrap;
  mNote: string;
begin
  if not AExplanation.HasLocation and (AExplanation.Notes = nil) then
  begin
    Exit;
  end;
  if AExplanation.FollowUpOf <> '' then
  begin
    FDialog.AddText(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainFollowUp,
      [AExplanation.FollowUpOf]));
  end;
  if AExplanation.LineNow > 0 then
  begin
    FDialog.AddText(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainMoved, [AExplanation.LineNow]));
  end;
  if AExplanation.HasMarked then
  begin
    FLikely := FDialog.AddText(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainLikely));
    FLikely.Font.Style := [fsBold];
    if AExplanation.SourceLine <> '' then
    begin
      FSource := FDialog.AddText(Format('%s:%d   %s', [ExtractFileName(AExplanation.FileName), AExplanation.Line,
        AExplanation.SourceLine]));
      FSource.Font.Name := cCodeFont;
      FSource.Font.Size := cCodeFontSize;
    end;
    for mTrap in AExplanation.Traps do
    begin
      if mTrap.Marked then
      begin
        AddTrap(mTrap);
      end;
    end;
  end;
  if AExplanation.HasFix then
  begin
    FDialog.AddText(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainSafeFix,
      [AExplanation.FixTitle]));
    FFix := AddButtonRow(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainFix), FixClick);
  end;
  AddOtherCauses(AExplanation);
  AddRules(AExplanation);
  for mNote in AExplanation.Notes do
  begin
    FDialog.AddText(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainNotes, [mNote]));
  end;
end;

procedure TAtlasExplainLocation.AddOtherCauses(const AExplanation: TAtlasRuleExplanation);
var
  mTrap: TAtlasExplainTrap;
  mHeading: TLabel;
begin
  mHeading := nil;
  for mTrap in AExplanation.Traps do
  begin
    if mTrap.Marked then
    begin
      Continue;
    end;
    if mHeading = nil then
    begin
      mHeading := FDialog.AddText(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainOther));
      mHeading.Font.Style := [fsBold];
    end;
    FDialog.AddText(#$00B7 + ' ' + mTrap.Title);
  end;
end;

procedure TAtlasExplainLocation.AddRules(const AExplanation: TAtlasRuleExplanation);
var
  mRule: string;
  mButton: TButton;
begin
  for mRule in AExplanation.Rules do
  begin
    FDialog.AddText(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainRule, [mRule]));
    mButton := AddButtonRow(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsExplainGoToRule), RuleClick);
    // Die Kennung der Regel steht im Hinweistext des Knopfes (ShowHint bleibt aus).
    mButton.Hint := mRule;
    FRuleButtons := FRuleButtons + [mButton];
  end;
end;

procedure TAtlasExplainLocation.FixClick(Sender: TObject);
begin
  if Assigned(FOnFix) then
  begin
    FOnFix();
    // Nach der Korrektur ist die Erklärung veraltet.
    FDialog.ModalResult := mrOk;
  end;
end;

procedure TAtlasExplainLocation.RuleClick(Sender: TObject);
begin
  if Assigned(FOnOpenRule) and (Sender is TButton) then
  begin
    FOnOpenRule(TButton(Sender).Hint);
  end;
end;

end.
