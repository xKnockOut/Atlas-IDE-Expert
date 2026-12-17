/// <summary>Typ des markierten Ausdrucks im Editor: Anfrage an den Server, Tasten, Hervorhebung und Sprung zum
/// Typ.</summary>
/// <remarks>
/// Typ des markierten Ausdrucks (#689) im Editor. Den Typ rechnet der Server
/// (atlas.server.expressionType), Antwort, Zeilen und das Erweitern regelt
/// Atlas.IDE.Editor.ExpressionType.Answer, den Tooltip zeichnet
/// Atlas.IDE.Editor.ExpressionType.Hosting.Tip; hier bleiben Anfrage, Tasten, Hervorhebung
/// und der Sprung.
/// - Strg+Umschalt+T (keys.expressionType) schickt den Puffer und die
///   Markierung (ohne Markierung die Schreibmarke) an den Server und zeigt den
///   Tooltip unter der Schreibmarke. Der beschriebene Ausdruck ist im Editor
///   dezent hinterlegt (PaintLine, plsEndPaint).
/// - Erneutes Drücken bei unveränderter Markierung erweitert auf den
///   umschließenden Ausdruck; ohne größeren Ausdruck bleibt der Tooltip.
/// - Klick auf den Typ springt zu seiner Deklaration (TAtlasIdeNavigation).
/// - Wert (#2561): mit hints.expressionType.radix auch hexadezimal und binär;
///   ein Klick auf eine Schreibweise kopiert sie, „Wert einsetzen“ ersetzt den
///   Ausdruck durch den Wert, „Als Kommentar anhängen“ setzt { = Wert }
///   dahinter, beides ein Rückgängig-Schritt und nur, solange der Puffer dem
///   gefragten Stand entspricht.
/// - Esc, jede andere Taste, ein Klick daneben, eine Änderung oder ein Wechsel
///   der Ansicht schließt den Tooltip.
/// - hints.expressionType aus oder Atlas aus: kein Kürzel, kein Menüeintrag;
///   hints.expressionType.conversions bzw. .constValue gehen als Schalter an
///   den Server.
/// Gesichert über TAtlasFeature.ExpressionType (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.ExpressionType.Hosting.Command;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.ExpressionType.Hosting.Tip,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.ToolsApi.Editor.CaretPopup;

type
  /// <summary>Liefert die laufende Sitzung; nil ohne Server.</summary>
  TAtlasExpressionTypeSessionFunc = reference to function: TLspSession;

  /// <summary>Befehl „Typ des Ausdrucks“ am Cursor: fragt, zeigt den Tooltip und hebt den Ausdruck hervor.</summary>
  TAtlasIdeExpressionType = class(TAtlasIdeCaretCommand)
  private const
    /// <summary>Die Namensauflösung kann Units nachladen: etwas länger als eine einfache Anfrage.</summary>
    cTimeoutMs = 10000;
    /// <summary>Deckkraft der Hervorhebung über dem Text (0–255).</summary>
    cMarkAlpha = 48;
  private class var
    FInstance: TAtlasIdeExpressionType;
  private
    FSession: TAtlasExpressionTypeSessionFunc;
    FAnswers: IAtlasExpressionTypeAnswers;
    FMessage: TAtlasMessageSink;
    FHooks: TAtlasIdeCaretPopupHooks;
    FTip: TAtlasExpressionTypeTip;
    // Gezeigter Ausdruck: Stand, Antwort, Zeilen für die Hervorhebung.
    FShown: TAtlasExpressionTypeShown;
    FInfo: TAtlasExpressionTypeInfo;
    FLines: TArray<string>;
    FTabWidth: Integer;
    /// <summary>Taste bei offenem Tooltip: Esc schließt, das eigene Kürzel erweitert, jede andere Taste
    /// schließt.</summary>
    procedure KeyDown(AKey: Word; var AHandled: Boolean);
    /// <summary>Aktive Ansicht mit Pascal-Datei in AView und laufende Sitzung in ASession; ohne Server eine
    /// Meldung.</summary>
    function Ready(out AView: IOTAEditView; out ASession: TLspSession): Boolean;
    /// <summary>Gleicht den Text ab und fragt den Server; AInfo ist die gelesene Antwort, False bei Fehler.</summary>
    function Ask(ASession: TLspSession; const AFileName, AText, AArguments: string;
      out AInfo: TAtlasExpressionTypeInfo): Boolean;
    /// <summary>Zeigt den Tooltip zu AInfo unter der Schreibmarke und merkt den Stand für die Hervorhebung.</summary>
    procedure Show(const AInfo: TAtlasExpressionTypeInfo);
    /// <summary>Schließt den Tooltip und springt zur Deklaration des Typs.</summary>
    procedure Navigate;
    /// <summary>Aktion einer Zeile (#2561): einsetzen bzw. Kommentar anhängen (kopieren erledigt der Tooltip).
    /// </summary>
    procedure RunAction(const ARow: TAtlasExpressionTypeRow);
    /// <summary>Ersetzt [AStart, AStop) des gezeigten Stands durch AText; False, wenn sich der Puffer seither
    /// geändert hat.</summary>
    function ReplaceShown(const AShown: TAtlasExpressionTypeShown; const AStart, AStop: TLspTextPosition;
      const AText: string): Boolean;
    /// <summary>Hebt den gezeigten Ausdruck in der Zeile hervor, wenn sie dem gefragten Stand entspricht.</summary>
    procedure PaintLine(const ARect: TRect; const AStage: TPaintLineStage; ABeforeEvent: Boolean;
      const AContext: INTACodeEditorPaintContext);
    /// <summary>Kürzel des Befehls als Text.</summary>
    class function KeyText: string; static;
  protected
    procedure Execute; override;
    function Allowed: Boolean; override;
    procedure Close; override;
  public
    /// <summary>Befehl über die Sitzung ASession; AMessage schreibt in die Meldungsansicht, AAnswers rechnet.</summary>
    constructor Create(const ASession: TAtlasExpressionTypeSessionFunc; const AMessage: TProc<string>;
      const AAnswers: IAtlasExpressionTypeAnswers);
    destructor Destroy; override;
    /// <summary>ASession liefert die laufende Sitzung (nil ohne), AMessage schreibt eine Zeile in die
    /// Meldungsansicht, AAnswers liest Antworten und rechnet Zeilen und Bereiche.</summary>
    class procedure Install(const ASession: TAtlasExpressionTypeSessionFunc; const AMessage: TProc<string>;
      const AAnswers: IAtlasExpressionTypeAnswers); static;
    /// <summary>Meldet den Befehl ab und gibt ihn frei.</summary>
    class procedure Uninstall; static;
    /// <summary>hints.expressionType an und Atlas an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Steht der Tooltip?</summary>
    class function Active: Boolean; static;
    /// <summary>Typ des markierten Ausdrucks zeigen bzw. erweitern (Befehl Atlas.ExpressionType).</summary>
    class procedure Run; static;
    /// <summary>Tooltip schließen (Ansicht gewechselt).</summary>
    class procedure Dismiss; static;
    /// <summary>Aus EditorViewModified: Jede Änderung schließt den Tooltip.</summary>
    class procedure EditorModified; static;
  end;

implementation

uses
  System.Math,
  System.JSON,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Lines,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.ExpressionType.Hosting.Texts,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.PaintedLine,
  Atlas.ToolsApi.Editor.Caret;

/// <summary>Gedrückte Taste mit Umschalt, Strg und Alt als TShortCut.</summary>
function PressedShortCut(AKey: Word): TShortCut;
var
  mShift: TShiftState;
begin
  mShift := [];
  if GetKeyState(VK_SHIFT) < 0 then
  begin
    Include(mShift, ssShift);
  end;
  if GetKeyState(VK_CONTROL) < 0 then
  begin
    Include(mShift, ssCtrl);
  end;
  if GetKeyState(VK_MENU) < 0 then
  begin
    Include(mShift, ssAlt);
  end;
  Result := ShortCut(AKey, mShift);
end;

{ TAtlasIdeExpressionType }

constructor TAtlasIdeExpressionType.Create(const ASession: TAtlasExpressionTypeSessionFunc;
  const AMessage: TProc<string>; const AAnswers: IAtlasExpressionTypeAnswers);
begin
  inherited Create;
  FSession := ASession;
  FAnswers := AAnswers;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FHooks := TAtlasIdeCaretPopupHooks.Create(TAtlasFeature.ExpressionType, KeyDown, Close, PaintLine);
  FHooks.CloseOnWheel := True;
end;

destructor TAtlasIdeExpressionType.Destroy;
var
  mPainted: Boolean;
begin
  // Erst abmelden, dann freigeben (#493).
  FreeAndNil(FHooks);
  mPainted := FShown.Active;
  FreeAndNil(FTip);
  FShown := Default(TAtlasExpressionTypeShown);
  FInfo := Default(TAtlasExpressionTypeInfo);
  FLines := nil;
  if mPainted then
  begin
    TAtlasIdeCaretPopupHooks.Invalidate;
  end;
  inherited;
end;

procedure TAtlasIdeExpressionType.KeyDown(AKey: Word; var AHandled: Boolean);
begin
  if (AKey = VK_ESCAPE) and (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    Close;
    AHandled := True;
    Exit;
  end;
  // Das eigene Kürzel erweitert (Run); jede andere Taste schließt und geht an den Editor.
  if PressedShortCut(AKey) = TShortCut(TAtlasEditorSettings.Current.ExpressionTypeKey) then
  begin
    Exit;
  end;
  Close;
end;

function TAtlasIdeExpressionType.Ready(out AView: IOTAEditView; out ASession: TLspSession): Boolean;
begin
  ASession := nil;
  AView := TAtlasEditorBuffer.ActiveView;
  Result := (AView <> nil) and (AView.Buffer <> nil) and FAnswers.Handles(AView.Buffer.FileName);
  if Result and Assigned(FSession) then
  begin
    ASession := FSession();
  end;
  if Result and (ASession = nil) then
  begin
    FMessage.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Result := False;
  end;
end;

function TAtlasIdeExpressionType.Ask(ASession: TLspSession; const AFileName, AText, AArguments: string;
  out AInfo: TAtlasExpressionTypeInfo): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  try
    ASession.Sync(AFileName, AText);
    mAnswer := ASession.RunCommand(cAtlasExpressionTypeCommand, AArguments, cTimeoutMs);
    try
      FAnswers.Read(mAnswer, AInfo);
    finally
      mAnswer.Free;
    end;
    Result := AInfo.Usable;
    if not Result then
    begin
      FMessage.Say(TAtlasStrings.Text(TAtlasTextId.ResultsNothing));
    end;
  except
    on E: ELspClientError do
    begin
      FMessage.Say(TAtlasExpressionTypeUiTexts.Fmt(TAtlasExpressionTypeUiTextId.ExpressionTypeFailed, [E.Message]));
    end;
  end;
end;

procedure TAtlasIdeExpressionType.Show(const AInfo: TAtlasExpressionTypeInfo);
var
  mCaret: TRect;
begin
  FInfo := AInfo;
  if FTip = nil then
  begin
    FTip := TAtlasExpressionTypeTip.Create(nil);
    FTip.OnNavigate :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.ExpressionType,
          procedure
          begin
            if FInstance <> nil then
            begin
              FInstance.Navigate;
            end;
          end);
      end;
    FTip.OnAction :=
      procedure(ARow: TAtlasExpressionTypeRow)
      begin
        TAtlasGuard.Run(TAtlasFeature.ExpressionType,
          procedure
          begin
            if FInstance <> nil then
            begin
              FInstance.RunAction(ARow);
            end;
          end);
      end;
    FHooks.Popup := FTip;
  end;
  // Farben, Editorschrift und Zoom wie der Editor; unter der Zeile der Schreibmarke.
  mCaret := TAtlasIdeCaret.Area;
  TAtlasIdeStyle.Apply(FTip, mCaret);
  FTip.ShowFor(FAnswers.Rows(AInfo, TAtlasExpressionTypeTip.Texts(KeyText),
    TAtlasEditorSettings.Current.ExpressionTypeRadix), TPoint.Create(mCaret.Left, mCaret.Bottom));
  FShown.Active := True;
  TAtlasIdeCaretPopupHooks.Invalidate;
end;

procedure TAtlasIdeExpressionType.Navigate;
var
  mTarget: TAtlasExpressionTypeInfo;
begin
  mTarget := FInfo;
  Close;
  if mTarget.HasLocation then
  begin
    TAtlasIdeNavigation.GoToLocation(mTarget.FileName, mTarget.Line, mTarget.Character);
  end;
end;

function TAtlasIdeExpressionType.ReplaceShown(const AShown: TAtlasExpressionTypeShown; const AStart,
  AStop: TLspTextPosition; const AText: string): Boolean;
var
  mView: IOTAEditView;
  mStart: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and SameText(mView.Buffer.FileName, AShown.FileName) and
    (TAtlasEditorBuffer.Text(mView.Buffer) = AShown.Text);
  if not Result then
  begin
    Exit;
  end;
  // Ein Rückgängig-Schritt über den einen Schreibweg in den Puffer.
  mStart := TAtlasEditorBuffer.CharOffset(AShown.Text, AStart.Line, AStart.Character);
  TAtlasEditorSnapshots.ReplaceText(mView.Buffer, AShown.Text, mStart,
    TAtlasEditorBuffer.CharOffset(AShown.Text, AStop.Line, AStop.Character) - mStart, AText);
  mView.Paint;
end;

procedure TAtlasIdeExpressionType.RunAction(const ARow: TAtlasExpressionTypeRow);
var
  mShown: TAtlasExpressionTypeShown;
  mRange: TLspRange;
begin
  mShown := FShown;
  mRange := FInfo.Range;
  Close;
  case ARow.Action of
    TAtlasExpressionTypeAction.Insert:
      ReplaceShown(mShown, mRange.StartPos, mRange.EndPos, ARow.Payload);
    TAtlasExpressionTypeAction.Comment:
      ReplaceShown(mShown, mRange.EndPos, mRange.EndPos, ' ' + ARow.Payload);
    // Kopieren erledigt der Tooltip selbst; ohne Aktion gibt es nichts zu tun.
    TAtlasExpressionTypeAction.None, TAtlasExpressionTypeAction.Copy:
      ;
  end;
end;

procedure TAtlasIdeExpressionType.Close;
var
  mPainted: Boolean;
begin
  mPainted := FShown.Active;
  FShown.Active := False;
  if (FTip <> nil) and FTip.IsShown then
  begin
    FTip.Dismiss;
  end;
  if mPainted then
  begin
    TAtlasIdeCaretPopupHooks.Invalidate;
  end;
end;

class function TAtlasIdeExpressionType.KeyText: string;
begin
  Result := ShortCutToText(TShortCut(TAtlasEditorSettings.Current.ExpressionTypeKey));
end;

class procedure TAtlasIdeExpressionType.Install(const ASession: TAtlasExpressionTypeSessionFunc;
  const AMessage: TProc<string>; const AAnswers: IAtlasExpressionTypeAnswers);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeExpressionType.Create(ASession, AMessage, AAnswers);
  end;
end;

function PositionIn(const ALines: TArray<string>; ARow, AColumn, ATabWidth: Integer): TLspTextPosition;
var
  mLineText: string;
begin
  mLineText := '';
  if (ARow >= 1) and (ARow <= Length(ALines)) then
  begin
    mLineText := ALines[ARow - 1];
  end;
  Result := TLspTextPosition.Create(ARow - 1, Min(TLspSession.ColumnToIndex(mLineText, AColumn, ATabWidth),
    Length(mLineText)));
end;

/// <summary>Markierung in AView, ohne sie die Schreibmarke, als Bereich in ALines.</summary>
function SelectionOf(const AView: IOTAEditView; const ALines: TArray<string>; ATabWidth: Integer): TLspRange;
var
  mBlock: IOTAEditBlock;
  mCursor: TOTAEditPos;
begin
  mCursor := AView.CursorPos;
  Result.StartPos := PositionIn(ALines, mCursor.Line, mCursor.Col, ATabWidth);
  Result.EndPos := Result.StartPos;
  mBlock := AView.Block;
  if (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) then
  begin
    Result.StartPos := PositionIn(ALines, mBlock.StartingRow, mBlock.StartingColumn, ATabWidth);
    Result.EndPos := PositionIn(ALines, mBlock.EndingRow, mBlock.EndingColumn, ATabWidth);
  end;
end;

/// <summary>Argumente der Anfrage nach den Einstellungen.</summary>
function ArgumentsFor(const AAnswers: IAtlasExpressionTypeAnswers; const AFileName: string; const ARange: TLspRange;
  AExpand: Boolean): string;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := AAnswers.Arguments(TLspSession.PathToUri(AFileName), ARange, AExpand,
    mSettings.ExpressionTypeConversions, mSettings.ExpressionTypeConstValue);
end;

procedure TAtlasIdeExpressionType.Execute;
var
  mView: IOTAEditView;
  mSession: TLspSession;
  mFileName, mText: string;
  mLines: TArray<string>;
  mTabWidth: Integer;
  mSelection, mRange: TLspRange;
  mExpand: Boolean;
  mInfo: TAtlasExpressionTypeInfo;
begin
  if not Ready(mView, mSession) then
  begin
    Close;
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  mTabWidth := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  mSelection := SelectionOf(mView, mLines, mTabWidth);
  // Steht der Tooltip noch für diesen Stand, geht es eine Stufe hinaus.
  FShown.Active := FShown.Active and Active;
  FAnswers.NextRequest(FShown, mFileName, mText, mSelection, mRange, mExpand);
  if not Ask(mSession, mFileName, mText, ArgumentsFor(FAnswers, mFileName, mRange, mExpand), mInfo) then
  begin
    Close;
    Exit;
  end;
  // Schon der äußerste Ausdruck: Tooltip und Hervorhebung bleiben.
  if FAnswers.KeepShown(mExpand, mInfo) then
  begin
    Exit;
  end;
  FShown.FileName := mFileName;
  FShown.Text := mText;
  FShown.Selection := mSelection;
  FShown.Range := mInfo.Range;
  FLines := mLines;
  FTabWidth := mTabWidth;
  Show(mInfo);
end;

class procedure TAtlasIdeExpressionType.Uninstall;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeExpressionType.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := mSettings.Enabled and mSettings.ExpressionType;
end;

class function TAtlasIdeExpressionType.Active: Boolean;
begin
  Result := (FInstance <> nil) and (FInstance.FTip <> nil) and FInstance.FTip.IsShown;
end;

function TAtlasIdeExpressionType.Allowed: Boolean;
begin
  Result := Enabled;
end;

class procedure TAtlasIdeExpressionType.Run;
begin
  RunCommand(FInstance);
end;

class procedure TAtlasIdeExpressionType.Dismiss;
begin
  CloseCommand(FInstance);
end;

class procedure TAtlasIdeExpressionType.EditorModified;
begin
  Dismiss;
end;

/// <summary>Hinterlegt ASpan in der Zeile AText von AContext.</summary>
procedure PaintSpan(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const AText: string;
  const ASpan: TAtlasExpressionTypeSpan; ATabWidth: Integer);
var
  mFirst, mLast, mArea: TRect;
  mColors: TAtlasColors;
  mDC: HDC;
  mSaved: Integer;
begin
  mColors := TAtlasColors.ForBackground(TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Right - 2, ARect.Top + 1));
  mDC := AContext.Canvas.Handle;
  mFirst := AContext.EditorState.GetCharacterPosPx(TLspSession.IndexToColumn(AText, ASpan.Start, ATabWidth),
    AContext.EditorLineNum);
  mLast := AContext.EditorState.GetCharacterPosPx(TLspSession.IndexToColumn(AText, ASpan.Stop, ATabWidth),
    AContext.EditorLineNum);
  mArea := TRect.Create(mFirst.Left, ARect.Top, Max(mLast.Left, mFirst.Left + 1), ARect.Bottom);
  mSaved := SaveDC(mDC);
  try
    TAtlasIdeStyle.Blend(mDC, mArea, COLORREF(ColorToRGB(TColor(mColors.Accent))), TAtlasIdeExpressionType.cMarkAlpha);
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

procedure TAtlasIdeExpressionType.PaintLine(const ARect: TRect; const AStage: TPaintLineStage;
  ABeforeEvent: Boolean; const AContext: INTACodeEditorPaintContext);
var
  mSpan: TAtlasExpressionTypeSpan;
  mLine: Integer;
begin
  // Nur, wenn die Zeile im Editor dem gefragten Stand entspricht.
  if FShown.Active and TAtlasPaintedLine.Resolve(AStage, ABeforeEvent, AContext, FShown.FileName, FLines, mLine) and
    FAnswers.SpanOnLine(FShown.Range, mLine, Length(FLines[mLine]), mSpan) then
  begin
    PaintSpan(ARect, AContext, FLines[mLine], mSpan, FTabWidth);
  end;
end;

end.
