/// <summary>Platzhalter-Modus im Editor: markiert Platzhalter, springt mit Tab und gleicht verknüpfte Platzhalter
/// an.</summary>
/// <remarks>
/// Platzhalter-Modus im Editor nach dem Einsetzen einer Code-Vorlage (#51).
/// Die IDE kennt keine LSP-Snippets; Atlas führt die Platzhalter selbst
/// (Modell: Atlas.IDE.Editor.Completion.Providers.Placeholders).
///   - Der aktuelle Platzhalter ist markiert, Tippen ersetzt die Vorgabe.
///   - Tab springt weiter, Umschalt+Tab zurück, nach dem letzten an die
///     Endposition ($0). Enter beendet und springt an die Endposition, Esc
///     beendet an Ort und Stelle. Die Tasten kommen über den gemeinsamen Hook
///     (Priorität nach Vervollständigung und Parameter-Hint), nur solange der
///     Modus läuft.
///   - Verknüpfte Platzhalter: Nach jeder Änderung im aktuellen Platzhalter
///     gleicht Atlas die übrigen mit derselben Nummer an (gleich danach per
///     ForceQueue, nicht in der Benachrichtigung).
///   - Zeichnen: aktueller Platzhalter durchgezogen umrahmt, verknüpfte
///     gestrichelt, die übrigen gepunktet; hinter der Zeile die Fußzeile
///     „Platzhalter 1 / 3 · Tab weiter · Esc fertig“.
///   - Eine Änderung außerhalb, ein Wechsel der Ansicht oder Esc beendet den Modus.
///   - Ein Undo-Schritt: Endet der Modus regulär (Esc, Enter, Tab nach dem
///     letzten Platzhalter), nimmt Atlas das Einsetzen, alle Eingaben und
///     Angleichungen über IOTAEditBuffer.Undo bis zum Stand vor dem Einsetzen
///     zurück und schreibt das Ergebnis mit einem einzigen Schreiber neu. Ein
///     Strg+Z danach stellt den Stand vor der Vorlage wieder her. Wird der Stand
///     vor dem Einsetzen nicht erreicht (z. B. weil die IDE Schritte
///     zusammengefasst hat), stellt Redo alles wieder her und es bleibt bei
///     mehreren Schritten. Endet der Modus durch eine Änderung außerhalb, bleibt
///     die Undo-Liste unberührt.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.Placeholders;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.ToolsApi.Keys.Hook;

type
  /// <summary>Legt das Modell des Platzhalter-Modus an: ADocument ist der Text nach dem Einsetzen, AOffset der
  /// Anfang der Vorlage darin (Kompositionswurzel).</summary>
  TAtlasPlaceholderSessionFactory = reference to function(const ADocument: string; AOffset: Integer;
    const AExpansion: TAtlasSnippetExpansion): IAtlasPlaceholderSession;

  /// <summary>Platzhalter-Modus einer eingesetzten Vorlage im Editor der IDE.</summary>
  TAtlasEditorPlaceholders = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;

    TKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasEditorPlaceholders;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    public
      /// <summary>Tasten des Modus für AOwner; nach Vervollständigung und Parameter-Hint an der Reihe.</summary>
      constructor Create(AOwner: TAtlasEditorPlaceholders);
    end;
  private
    FNewSession: TAtlasPlaceholderSessionFactory;
    FSession: IAtlasPlaceholderSession;
    FView: IOTAEditView;
    FFileName: string;
    FKeys: TKeys;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FEventsIndex: Integer;
    // Atlas schreibt gerade selbst (verknüpfte Platzhalter): Benachrichtigungen übergehen.
    FApplying: Boolean;
    FMirrorQueued: Boolean;
    // Puffertext vor dem Einsetzen, für den gemeinsamen Undo-Schritt.
    FBefore: string;
    /// <summary>Fasst Einsetzen und Änderungen in den Platzhaltern zu einem Undo-Schritt zusammen.</summary>
    procedure CollapseUndo;
    /// <summary>Markiert den aktuellen Platzhalter bzw. setzt den Cursor in einen leeren.</summary>
    procedure SelectCurrent;
    /// <summary>Setzt den Cursor auf AOffset im Puffer und zeigt die Stelle.</summary>
    procedure MoveTo(AOffset: Integer);
    /// <summary>Beendet den Modus; AToEnd setzt den Cursor an die Endposition.</summary>
    procedure Finish(AToEnd: Boolean);
    /// <summary>Gleicht nach einer Änderung die verknüpften Platzhalter an; beendet den Modus außerhalb der
    /// Platzhalter.</summary>
    procedure ApplyMirrors;
    /// <summary>Offset des Cursors in AText.</summary>
    function CursorOffset(const AText: string): Integer;
    /// <summary>Editorstelle des Offsets AOffset in AText.</summary>
    function EditPos(const AText: string; AOffset: Integer): TOTAEditPos;
    /// <summary>Zeichnet die Rahmen der Platzhalter in der Zeile, außer unter dem mitlaufenden Kopf.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Gehört die Taste dem Modus (vor, zurück, übernehmen, abbrechen; TAtlasPlaceholderPlan.Key)?</summary>
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Springt zum nächsten bzw. vorigen Platzhalter oder beendet den Modus; Fehler beenden ihn
    /// ebenfalls.</summary>
    procedure HandleKey(AKey: Word; AShift: TShiftState);
  public
    /// <summary>ANewSession legt das Modell jedes Modus an.</summary>
    constructor Create(const ANewSession: TAtlasPlaceholderSessionFactory);
    destructor Destroy; override;
    /// <summary>ABefore: Puffertext vor dem Einsetzen, ADocument: Text danach, AOffset: Anfang der Vorlage
    /// darin. Ohne Platzhalter steht nur der Cursor an der Endposition.</summary>
    procedure Start(const AView: IOTAEditView; const ABefore, ADocument: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion); overload;
    /// <summary>Wie oben, mit verknüpften Platzhaltern außerhalb der Vorlage (Offsets in ADocument, #473).</summary>
    procedure Start(const AView: IOTAEditView; const ABefore, ADocument: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion; const ALinked: TArray<TAtlasPlaceholderField>); overload;
    /// <summary>Beendet den Modus ohne den Cursor zu versetzen.</summary>
    procedure Stop;
    /// <summary>Läuft der Platzhalter-Modus?</summary>
    function Active: Boolean;
    /// <summary>Aus EditorViewModified.</summary>
    procedure EditorModified(const AView: IOTAEditView);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  System.Math,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Style.Palette,
  Atlas.Text.Columns,
  Atlas.Text.PathKeys,
  Atlas.IDE.Editor.Completion.Hosting.PlaceholderPlan,
  Atlas.Plugin.Editor.TextOffsets,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Editor.Completion.Hosting.Texts,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.Plugin.Editor.EditSurface,
  Atlas.ToolsApi.Editor.Snapshot;

{ TAtlasEditorPlaceholders.TEvents }

function TAtlasEditorPlaceholders.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasEditorPlaceholders.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasEditorPlaceholders.TKeys }

constructor TAtlasEditorPlaceholders.TKeys.Create(AOwner: TAtlasEditorPlaceholders);
const
  cMaxDepth = 20;
begin
  // Nach Vervollständigung (0) und Parameter-Hint (10): Tab und Esc gehören zuerst deren Fenstern.
  inherited Create(cMaxDepth);
  FOwner := AOwner;
end;

function TAtlasEditorPlaceholders.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := FOwner.WantsKey(AKey, AShift);
end;

procedure TAtlasEditorPlaceholders.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  try
    FOwner.HandleKey(AKey, AShift);
  except
    on E: Exception do
    begin
      FOwner.Stop;
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

{ TAtlasEditorPlaceholders }

constructor TAtlasEditorPlaceholders.Create(const ANewSession: TAtlasPlaceholderSessionFactory);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FNewSession := ANewSession;
  FKeys := TKeys.Create(Self);
  FEventsIndex := -1;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FEventsIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasEditorPlaceholders.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  Stop;
  if (FEventsIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FEventsIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
  end;
  FEventsRef := nil;
  FKeys.Free;
  inherited Destroy;
end;

procedure TAtlasEditorPlaceholders.SelectCurrent;
var
  mField: TAtlasPlaceholderField;
begin
  mField := FSession.Current;
  if mField.Length = 0 then
  begin
    MoveTo(mField.Start);
  end
  else
  begin
    // Wie Auswahl erweitern (#399): Anfang markieren, Cursor ans Ende, Ende markieren. Tippen ersetzt die Vorgabe.
    FView.Block.Style := btNonInclusive;
    FView.CursorPos := EditPos(FSession.Text, mField.Start);
    FView.Block.BeginBlock;
    FView.CursorPos := EditPos(FSession.Text, mField.Stop);
    FView.Block.EndBlock;
    FView.MoveViewToCursor;
    FView.Paint;
  end;
end;

procedure TAtlasEditorPlaceholders.MoveTo(AOffset: Integer);
begin
  FView.Block.Reset;
  FView.CursorPos := EditPos(FSession.Text, AOffset);
  FView.MoveViewToCursor;
  FView.Paint;
end;

procedure TAtlasEditorPlaceholders.Finish(AToEnd: Boolean);
var
  mCursor: Integer;
begin
  if (FSession <> nil) and (FView <> nil) then
  begin
    mCursor := CursorOffset(FSession.Text);
    CollapseUndo;
    if AToEnd then
    begin
      MoveTo(FSession.FinalOffset);
    end
    else
    begin
      FView.CursorPos := EditPos(FSession.Text, mCursor);
      FView.Paint;
    end;
  end;
  Stop;
end;

/// <summary>AEdits (Anfang und Ende als Zeichenversatz) als Ersetzungen für den Puffer.</summary>
function TextEdits(const AEdits: TAtlasPlaceholderEdits): TAtlasTextEdits;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AEdits));
  for mIndex := 0 to High(AEdits) do
  begin
    Result[mIndex] := TAtlasTextEdit.Create(AEdits[mIndex].Start, AEdits[mIndex].Stop - AEdits[mIndex].Start,
      AEdits[mIndex].Text);
  end;
end;

procedure TAtlasEditorPlaceholders.ApplyMirrors;
var
  mEdits: TAtlasPlaceholderEdits;
  mText: string;
  mCursor, mShift: Integer;
begin
  FMirrorQueued := False;
  if not Active or (FView = nil) or (FView.Buffer = nil) then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(FView.Buffer);
  if not FSession.Update(mText) then
  begin
    Stop;
    Exit;
  end;
  mEdits := FSession.MirrorEdits;
  if Length(mEdits) = 0 then
  begin
    Exit;
  end;
  mCursor := CursorOffset(mText);
  mShift := TAtlasPlaceholderPlan.CursorShift(mEdits, mCursor);
  FApplying := True;
  try
    // Die Änderungen sind aufsteigend: ein Rückgängig-Schritt.
    TAtlasEditorSnapshots.WriteEdits(FView.Buffer, mText, TextEdits(mEdits));
  finally
    FApplying := False;
  end;
  FSession.Applied(mEdits);
  // Der Cursor bleibt an seiner Stelle im Text, auch wenn davor ein verknüpfter Platzhalter wuchs.
  FView.CursorPos := EditPos(FSession.Text, mCursor + mShift);
  FView.Paint;
end;

function TAtlasEditorPlaceholders.CursorOffset(const AText: string): Integer;
var
  mCursor: TOTAEditPos;
  mLineText: string;
begin
  mCursor := FView.CursorPos;
  mLineText := TAtlasEditorBuffer.LineText(FView, mCursor.Line);
  Result := TAtlasEditorBuffer.CharOffset(AText, mCursor.Line - 1,
    TLspSession.ColumnToIndex(mLineText, mCursor.Col, TAtlasEditorBuffer.TabWidth(FView.Buffer)));
end;

function TAtlasEditorPlaceholders.EditPos(const AText: string; AOffset: Integer): TOTAEditPos;
var
  mLine, mCharacter: Integer;
begin
  TAtlasPlaceholderPlan.Locate(AText, AOffset, mLine, mCharacter);
  Result.Line := mLine + 1;
  Result.Col := TLspSession.IndexToColumn(TAtlasTextOffsets.LineOf(AText, mLine), mCharacter,
    TAtlasEditorBuffer.TabWidth(FView.Buffer));
end;

function TAtlasEditorPlaceholders.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := TAtlasPlaceholderPlan.Key(AKey, AShift, Active) <> TAtlasPlaceholderKey.None;
end;

procedure TAtlasEditorPlaceholders.HandleKey(AKey: Word; AShift: TShiftState);
begin
  if not Active then
  begin
    Exit;
  end;
  // Vor dem Springen noch ausstehende Angleichungen schreiben.
  ApplyMirrors;
  if not Active then
  begin
    Exit;
  end;
  case TAtlasPlaceholderPlan.Key(AKey, AShift, True) of
    // Kommt nicht vor: WantsKey hat die Taste nicht gewollt.
    TAtlasPlaceholderKey.None:
      Exit;
    TAtlasPlaceholderKey.Previous:
      begin
        FSession.Previous;
        SelectCurrent;
      end;
    TAtlasPlaceholderKey.Next:
      if FSession.Next then
      begin
        SelectCurrent;
      end
      else
      begin
        Finish(True);
      end;
    TAtlasPlaceholderKey.Accept:
      Finish(True);
  else
    Finish(False);
  end;
  if Active then
  begin
    TAtlasIdeEditorRefresh.InvalidateCurrent;
  end;
end;

procedure TAtlasEditorPlaceholders.Start(const AView: IOTAEditView; const ABefore, ADocument: string;
  AOffset: Integer; const AExpansion: TAtlasSnippetExpansion);
begin
  Start(AView, ABefore, ADocument, AOffset, AExpansion, nil);
end;

/// <summary>Macht in ABuffer Schritte rückgängig, bis sein Text ATarget ist; AText ist der Text davor. Wird ATarget
/// nicht erreicht, stellt es alle Schritte wieder her und liefert False.</summary>
function UndoTo(const ABuffer: IOTAEditBuffer; const AText, ATarget: string): Boolean;
const
  // Obergrenze der Undo-Schritte; eine Vorlage braucht selten mehr als ein paar Dutzend.
  cMaxSteps = 1000;
var
  mText: string;
  mSteps, mIndex: Integer;
begin
  mSteps := 0;
  mText := AText;
  while (mText <> ATarget) and (mSteps < cMaxSteps) and ABuffer.Undo do
  begin
    Inc(mSteps);
    mText := TAtlasEditorBuffer.Text(ABuffer);
  end;
  Result := mText = ATarget;
  if not Result then
  begin
    // Stand vor dem Einsetzen nicht erreicht: alles wiederherstellen.
    for mIndex := 1 to mSteps do
    begin
      if not ABuffer.Redo then
      begin
        Break;
      end;
    end;
  end;
end;

procedure TAtlasEditorPlaceholders.CollapseUndo;
var
  mFinal: string;
  mReplacement: TAtlasPlaceholderReplacement;
begin
  if (FSession = nil) or (FView = nil) or (FView.Buffer = nil) or (FBefore = '') then
  begin
    Exit;
  end;
  mFinal := TAtlasEditorBuffer.Text(FView.Buffer);
  if mFinal <> FSession.Text then
  begin
    Exit;
  end;
  FApplying := True;
  try
    if not UndoTo(FView.Buffer, mFinal, FBefore) then
    begin
      Exit;
    end;
    // Gemeinsamer Anfang und gemeinsames Ende; dazwischen ersetzt ein Schreiber.
    mReplacement := TAtlasPlaceholderPlan.Replacement(FBefore, mFinal);
    TAtlasEditorSnapshots.ReplaceText(FView.Buffer, FBefore, mReplacement.Prefix,
      Length(FBefore) - mReplacement.Suffix - mReplacement.Prefix,
      Copy(mFinal, mReplacement.Prefix + 1, Length(mFinal) - mReplacement.Prefix - mReplacement.Suffix));
  finally
    FApplying := False;
  end;
end;

procedure TAtlasEditorPlaceholders.Start(const AView: IOTAEditView; const ABefore, ADocument: string;
  AOffset: Integer; const AExpansion: TAtlasSnippetExpansion; const ALinked: TArray<TAtlasPlaceholderField>);
var
  mField: TAtlasPlaceholderField;
begin
  Stop;
  if (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  FView := AView;
  FFileName := AView.Buffer.FileName;
  FBefore := ABefore;
  FSession := FNewSession(ADocument, AOffset, AExpansion);
  for mField in ALinked do
  begin
    FSession.Link(mField);
  end;
  if not AExpansion.HasPlaceholders then
  begin
    Finish(True);
    Exit;
  end;
  TAtlasKeyHook.Add(FKeys);
  SelectCurrent;
end;

procedure TAtlasEditorPlaceholders.Stop;
var
  mWasActive: Boolean;
begin
  mWasActive := Active;
  TAtlasKeyHook.Remove(FKeys);
  FSession := nil;
  FView := nil;
  FBefore := '';
  FMirrorQueued := False;
  // Rahmen und Fußzeile verschwinden.
  if mWasActive then
  begin
    TAtlasIdeEditorRefresh.InvalidateCurrent;
  end;
end;

function TAtlasEditorPlaceholders.Active: Boolean;
begin
  Result := FSession <> nil;
end;

procedure TAtlasEditorPlaceholders.EditorModified(const AView: IOTAEditView);
begin
  if FApplying or not Active or (AView = nil) or (AView.Buffer = nil) or
    not TPathKeys.Same(AView.Buffer.FileName, FFileName) then
  begin
    Exit;
  end;
  if not FSession.Update(TAtlasEditorBuffer.Text(AView.Buffer)) then
  begin
    Stop;
    Exit;
  end;
  if (Length(FSession.MirrorEdits) > 0) and not FMirrorQueued then
  begin
    FMirrorQueued := True;
    // Nicht im Benachrichtigungsaufruf selbst schreiben, sondern gleich danach.
    TAtlasMainThread.ForceQueue(TAtlasFeature.Completion,
      procedure
      begin
        try
          ApplyMirrors;
        except
          on E: Exception do
          begin
            Stop;
            TAtlasGuard.Report(TAtlasFeature.Completion, E);
          end;
        end;
      end);
  end;
end;

/// <summary>Zeichnet PaintLine für AContext: Modus läuft, Ansicht mit Puffer, Datei des Modus.</summary>
function PaintsLine(const ASession: IAtlasPlaceholderSession; const AFileName: string;
  const AContext: INTACodeEditorPaintContext): Boolean;
begin
  Result := (ASession <> nil) and (AContext <> nil) and (AContext.LineState <> nil) and (AContext.EditView <> nil);
  Result := Result and (AContext.EditView.Buffer <> nil) and TPathKeys.Same(AContext.FileName, AFileName);
end;

type
  /// <summary>Rahmen und Fußzeile der Platzhalter in einer Editorzeile (PaintLine).</summary>
  TPlaceholderPaint = record
    Session: IAtlasPlaceholderSession;
    Context: INTACodeEditorPaintContext;
    Area: TRect;
    Colors: TAtlasColors;
    DC: HDC;
    /// <summary>Zeile (0-basiert) und ihr Text im Modell.</summary>
    Line: Integer;
    Text: string;
    TabWidth: Integer;
    /// <summary>Entspricht die Zeile im Editor dem Stand des Modells?</summary>
    function Matches: Boolean;
    /// <summary>Linker Rand des Zeichens ACharacter (0-basiert) der Zeile in Pixeln.</summary>
    function Pixel(ACharacter: Integer): Integer;
    /// <summary>Aktueller Platzhalter durchgezogen, verknüpfte gestrichelt, die übrigen gepunktet.</summary>
    procedure Frame(const AField, ACurrent: TAtlasPlaceholderField);
    procedure Frames;
    /// <summary>Fußzeile hinter der Zeile des aktuellen Platzhalters.</summary>
    procedure Footer;
  end;

{ TPlaceholderPaint }

function TPlaceholderPaint.Matches: Boolean;
begin
  Result := TTextColumns.SameDisplayLine(Context.LineState.Text, Text, TabWidth);
end;

function TPlaceholderPaint.Pixel(ACharacter: Integer): Integer;
begin
  Result := Context.EditorState.GetCharacterPosPx(TTextColumns.DisplayColumn(Text, ACharacter, TabWidth),
    Context.EditorLineNum).Left;
end;

procedure TPlaceholderPaint.Frame(const AField, ACurrent: TAtlasPlaceholderField);
const
  cPenStyle: array[TAtlasPlaceholderFrame] of Integer = (PS_SOLID, PS_DASH, PS_DOT);
var
  mSpan: TAtlasPlaceholderSpan;
  mFrame: TAtlasPlaceholderFrame;
  mLeft, mRight: Integer;
  mColor: TColor;
  mPen, mOldPen: HGDIOBJ;
begin
  if not TAtlasPlaceholderPlan.SpanOn(Session.Text, AField, Line, Text, mSpan) then
  begin
    Exit;
  end;
  mLeft := Pixel(mSpan.Start) - 1;
  mRight := Max(Pixel(mSpan.Stop) + 1, mLeft + 2);
  mFrame := TAtlasPlaceholderPlan.FrameOf(AField, ACurrent);
  mColor := TColor(Colors.Accent);
  if mFrame = TAtlasPlaceholderFrame.Other then
  begin
    mColor := TColor(Colors.Muted);
  end;
  mPen := CreatePen(cPenStyle[mFrame], 1, ColorToRGB(mColor));
  mOldPen := SelectObject(DC, mPen);
  try
    Winapi.Windows.Rectangle(DC, mLeft, Area.Top, mRight, Area.Bottom);
  finally
    SelectObject(DC, mOldPen);
    DeleteObject(mPen);
  end;
end;

procedure TPlaceholderPaint.Frames;
var
  mField, mCurrent: TAtlasPlaceholderField;
  mOldBrush: HGDIOBJ;
begin
  mCurrent := Session.Current;
  mOldBrush := SelectObject(DC, GetStockObject(NULL_BRUSH));
  for mField in Session.Fields do
  begin
    Frame(mField, mCurrent);
  end;
  SelectObject(DC, mOldBrush);
end;

procedure TPlaceholderPaint.Footer;
var
  mLeft: Integer;
  mHint: string;
  mOldFont: TColor;
  mOldBrushStyle: TBrushStyle;
begin
  if not TAtlasPlaceholderPlan.FooterOn(Session.Text, Session.Current, Line) then
  begin
    Exit;
  end;
  mHint := Format(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.PlaceholderFooter), [Session.Position,
    Session.Count]);
  mLeft := Context.EditorState.GetCharacterPosPx(TAtlasPlaceholderPlan.FooterColumn(Text, TabWidth),
    Context.EditorLineNum).Left;
  mOldFont := Context.Canvas.Font.Color;
  mOldBrushStyle := Context.Canvas.Brush.Style;
  try
    Context.Canvas.Font.Color := TColor(Colors.Muted);
    Context.Canvas.Brush.Style := bsClear;
    Context.Canvas.TextOut(mLeft, Area.Top, mHint);
  finally
    Context.Canvas.Font.Color := mOldFont;
    Context.Canvas.Brush.Style := mOldBrushStyle;
  end;
end;

procedure TAtlasEditorPlaceholders.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mPaint: TPlaceholderPaint;
  mSaved: Integer;
begin
  if BeforeEvent or (Stage <> plsEndPaint) or not PaintsLine(FSession, FFileName, Context) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    mPaint.Session := FSession;
    mPaint.Context := Context;
    mPaint.Area := Rect;
    mPaint.Line := Context.LogicalLineNum - 1;
    mPaint.Text := TAtlasTextOffsets.LineOf(FSession.Text, mPaint.Line);
    mPaint.TabWidth := TAtlasEditorBuffer.TabWidth(Context.EditView.Buffer);
    if not mPaint.Matches then
    begin
      Exit;
    end;
    mPaint.Colors := TAtlasIdeStyle.Colors;
    mPaint.DC := Context.Canvas.Handle;
    mSaved := SaveDC(mPaint.DC);
    try
      // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
      TAtlasEditorCodeClip.Apply(mPaint.DC, Context, Rect);
      mPaint.Frames;
      mPaint.Footer;
    finally
      RestoreDC(mPaint.DC, mSaved);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
  end;
end;

end.
