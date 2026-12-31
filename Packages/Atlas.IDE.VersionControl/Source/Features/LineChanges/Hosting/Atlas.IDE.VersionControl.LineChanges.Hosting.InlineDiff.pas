/// <summary>Inline-Diff der Änderungsmarken (#898): alter Stand eines Blocks an seiner Stelle im Editor, mit den
/// Befehlen dazu.</summary>
/// <remarks>
/// Ein Klick auf eine Marke oder der Befehl am Cursor klappt den Block auf: Der alte Stand steht in einem Fenster am
/// Block (TAtlasInlineDiffWindow), die neuen Zeilen sind im Editor hinterlegt, geänderte Wörter auf beiden Seiten
/// kräftiger. Es ist höchstens ein Block offen; er bleibt es beim Bildlauf und beim Sprung zur nächsten Änderung.
/// Das Fenster folgt dem Block je Takt und nach jedem Zeichnen seiner Zeilen. Solange der Block nicht im Bild ist, die
/// IDE im Hintergrund steht oder ein Dialog offen ist, ist es versteckt. Zu geht es mit Esc im Editor, mit einem Klick
/// auf dieselbe Marke, mit jedem Befehl außer „Vorige“ und „Nächste“ und sobald der Vergleich nicht mehr zum Text
/// passt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.InlineDiff;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  ToolsAPI.Editor,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Editor.LineChanges.Words,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Data,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlineView,
  Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows;

type
  /// <summary>Woran der Inline-Diff hängt; alles gehört dem Aufrufer und lebt länger.</summary>
  TAtlasInlineDiffParts = record
    /// <summary>Stand der beobachteten Datei.</summary>
    Data: TAtlasIdeLineChangesData;
    /// <summary>Befehle zu einem Block.</summary>
    Actions: TAtlasLineActions;
    /// <summary>Gezeichnete Marken.</summary>
    Rows: TAtlasLineMarkRows;
    /// <summary>Springt vom offenen Block zur nächsten (True) bzw. vorigen Änderung.</summary>
    Go: TProc<Boolean>;
  end;

  /// <summary>Hält den aufgeklappten Block.</summary>
  TAtlasInlineDiff = class
  private type
    /// <summary>Esc im Editor schließt den Inline-Diff.</summary>
    TEscape = class(TAtlasKeyClient)
    private
      FOwner: TAtlasInlineDiff;
    protected
      /// <inheritdoc/>
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      /// <inheritdoc/>
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    end;

{$SCOPEDENUMS ON}
    /// <summary>Befehle der Kopfzeile hinter denen zum Block.</summary>
    TStep = (Previous, Next, Close);
{$SCOPEDENUMS OFF}

    /// <summary>Wo das Fenster zuletzt am Block stand.</summary>
    TSpot = record
      Block: TAtlasMarkBlock;
      /// <summary>Codefläche des Editors in Bildschirmkoordinaten.</summary>
      Area: TRect;
      /// <summary>Oberste Zeile des Editors.</summary>
      TopRow: Integer;
      /// <summary>Zeigt die eben gezeichnete Marke ARow, dass der Editor gerollt ist? Derselbe Block in einem anderen
      /// Editor zählt nicht.</summary>
      function ScrolledAt(const ARow: TAtlasMarkRow): Boolean;
    end;
  private
    FParts: TAtlasInlineDiffParts;
    FWindow: TAtlasInlineDiffWindow;
    FEscape: TEscape;
    /// <summary>Offener Block; -1 ohne.</summary>
    FIndex: Integer;
    FChange: TAtlasLineChange;
    /// <summary>Vergleich, aus dem FChange stammt.</summary>
    FChanges: TAtlasLineChangeList;
    FWords: TAtlasWordChanges;
    FTabWidth: Integer;
    /// <summary>Befehle der Kopfzeile: erst die zum Block, dann FSteps.</summary>
    FActions: TAtlasLineActionList;
    FSteps: TArray<TStep>;
    FSpot: TSpot;
    /// <summary>Nach dem Zeichnen ist das Nachrücken des Fensters schon eingereiht.</summary>
    FQueued: Boolean;
    /// <summary>Was das Fenster zum offenen Block zeigt.</summary>
    function Content: TAtlasInlineContent;
    /// <summary>Gibt es den offenen Block im Vergleich noch? Schließt ihn sonst; nach einem neuen Vergleich wird er
    /// neu geladen.</summary>
    function StillThere: Boolean;
    /// <summary>Sichtbare Stelle des Blocks; False, solange das Fenster nicht zu sehen sein soll.</summary>
    function FindSpot(out ASpot: TSpot): Boolean;
    /// <summary>Stellt das Fenster an ASpot.</summary>
    procedure Place(const ASpot: TSpot);
    /// <summary>Hinterlegt die neue Zeile ALine von AContext und ihre geänderten Wörter.</summary>
    procedure Highlight(const ARect: TRect; const AContext: INTACodeEditorPaintContext; ALine: Integer);
    /// <summary>Klick auf den Teil APart der Kopfzeile, nach dem Mausereignis.</summary>
    procedure PartClicked(APart: Integer);
    /// <summary>Führt den Teil APart der Kopfzeile aus.</summary>
    procedure Run(APart: Integer);
  public
    /// <summary>Geschlossen; an AParts gebunden.</summary>
    constructor Create(const AParts: TAtlasInlineDiffParts);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Klappt den Block AChange auf; ein anderer schließt sich.</summary>
    procedure Open(AChange: Integer);
    /// <summary>Klappt den Block AChange auf oder, wenn er offen ist, zu.</summary>
    procedure Toggle(AChange: Integer);
    /// <summary>Klappt den offenen Block zu.</summary>
    procedure Close;
    /// <summary>Ist ein Block offen?</summary>
    function IsOpen: Boolean;
    /// <summary>Je Takt: Fenster an den Block rücken, zeigen oder verstecken.</summary>
    procedure Follow;
    /// <summary>Die Marke ARow ist gezeichnet: Steht der offene Block jetzt woanders, rückt das Fenster gleich nach.
    /// </summary>
    procedure RowPainted(const ARow: TAtlasMarkRow);
    /// <summary>Hinterlegt die Zeile von AContext nach dem Zeichnen, wenn sie zum offenen Block gehört.</summary>
    procedure PaintLine(const ARect: TRect; AStage: TPaintLineStage; ABeforeEvent: Boolean;
      const AContext: INTACodeEditorPaintContext);
    /// <summary>Erste Zeile des offenen Blocks; -1 ohne.</summary>
    function Line: Integer;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  ToolsAPI,
  Atlas.Text.Arrays,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.PaintedLine,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseCommand,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Paint,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

const
  /// <summary>Nach Vorschlagsliste und Parameter-Hint, vor den Leisten im Editor.</summary>
  cKeyPriority = 25;
  /// <summary>Deckkraft über den neuen Zeilen und über ihren geänderten Wörtern.</summary>
  cLineAlpha = 30;
  cWordAlpha = 70;

{ TAtlasInlineDiff.TEscape }

function TAtlasInlineDiff.TEscape.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (AKey = VK_ESCAPE) and (AShift = []) and FOwner.IsOpen and FOwner.FWindow.IsShown and
    (GetFocus = FOwner.FSpot.Block.Wnd);
end;

procedure TAtlasInlineDiff.TEscape.HandleKey(AKey: Word; AShift: TShiftState);
begin
  FOwner.Close;
end;

{ TAtlasInlineDiff.TSpot }

function TAtlasInlineDiff.TSpot.ScrolledAt(const ARow: TAtlasMarkRow): Boolean;
begin
  Result := (ARow.TopRow <> TopRow) and ((Block.Wnd = 0) or (ARow.Wnd = Block.Wnd));
end;

{ TAtlasInlineDiff }

constructor TAtlasInlineDiff.Create(const AParts: TAtlasInlineDiffParts);
begin
  inherited Create;
  FParts := AParts;
  FIndex := -1;
  FWindow := TAtlasInlineDiffWindow.Create(nil);
  FWindow.OnPart := PartClicked;
  FEscape := TEscape.Create(cKeyPriority);
  FEscape.FOwner := Self;
end;

destructor TAtlasInlineDiff.Destroy;
begin
  if TAtlasKeyHook.Contains(FEscape) then
  begin
    TAtlasKeyHook.Remove(FEscape);
  end;
  FEscape.Free;
  FWindow.OnPart := nil;
  FWindow.Free;
  inherited Destroy;
end;

function TAtlasInlineDiff.IsOpen: Boolean;
begin
  Result := FIndex >= 0;
end;

function TAtlasInlineDiff.Line: Integer;
begin
  Result := -1;
  if IsOpen then
  begin
    Result := FChange.Line;
  end;
end;

procedure TAtlasInlineDiff.Open(AChange: Integer);
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or (AChange < 0) or (AChange > High(FParts.Data.Changes)) then
  begin
    Exit;
  end;
  FIndex := AChange;
  FChanges := FParts.Data.Changes;
  FChange := FChanges[AChange];
  FWords := TAtlasWordDiff.Compare(FChange.OldLines, Copy(FParts.Data.Lines, FChange.Line, FChange.Count));
  FTabWidth := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  FActions := FParts.Actions.Available(AChange);
  FSpot := Default(TSpot);
  FWindow.Load(Content);
  if not TAtlasKeyHook.Contains(FEscape) then
  begin
    TAtlasKeyHook.Add(FEscape);
  end;
  Follow;
  TAtlasLineChangesPaint.Invalidate;
end;

procedure TAtlasInlineDiff.Toggle(AChange: Integer);
begin
  if AChange = FIndex then
  begin
    Close;
  end
  else
  begin
    Open(AChange);
  end;
end;

procedure TAtlasInlineDiff.Close;
begin
  // Was noch eingereiht ist, gilt einem geschlossenen Block.
  FQueued := False;
  if not IsOpen then
  begin
    Exit;
  end;
  FIndex := -1;
  if TAtlasKeyHook.Contains(FEscape) then
  begin
    TAtlasKeyHook.Remove(FEscape);
  end;
  FWindow.HidePopup;
  TAtlasLineChangesPaint.Invalidate;
end;

function TAtlasInlineDiff.Content: TAtlasInlineContent;
const
  cStepTexts: array[TStep] of TAtlasVcsLineChangesTextId = (TAtlasVcsLineChangesTextId.InlinePrevious,
    TAtlasVcsLineChangesTextId.InlineNext, TAtlasVcsLineChangesTextId.InlineClose);
var
  mSteps: TArray<string>;
  mCount, mIndex: Integer;
begin
  mCount := Length(FParts.Data.Changes);
  FSteps := TArray<TStep>.Create(TStep.Close);
  if mCount > 1 then
  begin
    FSteps := TArray<TStep>.Create(TStep.Previous, TStep.Next, TStep.Close);
  end;
  mSteps := nil;
  SetLength(mSteps, Length(FSteps));
  for mIndex := 0 to High(FSteps) do
  begin
    mSteps[mIndex] := TAtlasVcsLineChangesTexts.Text(cStepTexts[FSteps[mIndex]]);
  end;
  Result.Title := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.InlineTitle, [FIndex + 1, mCount]);
  Result.Base := FParts.Data.Head.Title;
  Result.Commands := TAtlasLineActions.Captions(FActions) + mSteps;
  Result.Lines := TAtlasInlineDiffPlan.Lines(FChange.OldLines, FWords.Old, FTabWidth);
end;

function TAtlasInlineDiff.StillThere: Boolean;
var
  mChange: TAtlasLineChange;
begin
  Result := False;
  if not IsOpen then
  begin
    Exit;
  end;
  // Nur der Vergleich läuft neu, etwa nach dem Speichern: Bis dahin gilt, was offen ist.
  if FParts.Data.Pending then
  begin
    Result := True;
    Exit;
  end;
  if FParts.Data.Fresh and (FIndex <= High(FParts.Data.Changes)) then
  begin
    mChange := FParts.Data.Changes[FIndex];
    Result := (mChange.Line = FChange.Line) and (mChange.Count = FChange.Count);
    // Derselbe Vergleich hat dasselbe Array; erst nach einem neuen sind die Zeilen zu vergleichen.
    if Result and (Pointer(FParts.Data.Changes) <> Pointer(FChanges)) then
    begin
      Result := TTextArrays.SameTexts(mChange.OldLines, FChange.OldLines);
      if Result then
      begin
        FChanges := FParts.Data.Changes;
        FChange := mChange;
        FActions := FParts.Actions.Available(FIndex);
        FSpot := Default(TSpot);
        FWindow.Load(Content);
      end;
    end;
  end;
  if not Result then
  begin
    Close;
  end;
end;

function TAtlasInlineDiff.FindSpot(out ASpot: TSpot): Boolean;
var
  mView: IOTAEditView;
  mEditor: TWinControl;
  mWnd: THandle;
  mClient: TRect;
begin
  ASpot := Default(TSpot);
  Result := False;
  mView := TAtlasEditorBuffer.TopView;
  // Nicht über anderen Programmen und Dialogen.
  if (mView = nil) or not Application.Active or (Application.ModalLevel > 0) then
  begin
    Exit;
  end;
  mWnd := 0;
  mEditor := TAtlasIdeEditorWindows.TopEditor;
  if (mEditor <> nil) and mEditor.HandleAllocated then
  begin
    mWnd := mEditor.Handle;
  end;
  ASpot.TopRow := mView.TopRow;
  // Vor dem Code steht vielleicht der Formular-Editor.
  Result := FParts.Rows.Block(mWnd, FIndex, ASpot.TopRow, ASpot.Block) and IsWindowVisible(ASpot.Block.Wnd) and
    GetClientRect(ASpot.Block.Wnd, mClient) and (ASpot.Block.Top < mClient.Bottom);
  if Result then
  begin
    // Der Editor ist vielleicht kleiner geworden, seit er die unteren Zeilen gezeichnet hat.
    ASpot.Block.Bottom := Min(ASpot.Block.Bottom, mClient.Bottom);
    ASpot.Area := mClient;
    ASpot.Area.Left := ASpot.Block.CodeLeft;
    ASpot.Area.Right := Min(mClient.Right, ASpot.Block.CodeRight);
    MapWindowPoints(ASpot.Block.Wnd, 0, ASpot.Area, 2);
  end;
end;

procedure TAtlasInlineDiff.Follow;
var
  mSpot: TSpot;
begin
  FQueued := False;
  if not StillThere then
  begin
    Exit;
  end;
  if not FindSpot(mSpot) then
  begin
    FSpot := Default(TSpot);
    FWindow.HidePopup;
  end
  else if not mSpot.Block.SameAs(FSpot.Block) or (mSpot.Area <> FSpot.Area) or not FWindow.IsShown then
  begin
    Place(mSpot);
  end;
end;

procedure TAtlasInlineDiff.Place(const ASpot: TSpot);
var
  mRoom: TAtlasInlineRoom;
  mRow: TRect;
begin
  FSpot := ASpot;
  mRow := ASpot.Area;
  mRow.Top := mRow.Top + ASpot.Block.Top;
  mRow.Bottom := mRow.Top + ASpot.Block.RowHeight;
  TAtlasIdeStyle.Apply(FWindow, mRow);
  mRoom.Area := ASpot.Area;
  mRoom.BlockTop := mRow.Top;
  mRoom.BlockBottom := ASpot.Area.Top + ASpot.Block.Bottom;
  mRoom.AtEnd := (FChange.Count = 0) and (FChange.Line >= Length(FParts.Data.Lines));
  mRoom.RowHeight := ASpot.Block.RowHeight;
  mRoom.HeaderHeight := FWindow.HeaderHeight;
  mRoom.HeaderWidth := FWindow.HeaderWidth;
  mRoom.Rows := Length(FChange.OldLines);
  FWindow.ShowPlaced(TAtlasInlineDiffPlan.Place(mRoom), mRoom.RowHeight,
    ASpot.Block.TextLeft - ASpot.Block.CodeLeft);
end;

procedure TAtlasInlineDiff.RowPainted(const ARow: TAtlasMarkRow);
var
  mGen: Integer;
begin
  if FQueued or not IsOpen or (ARow.Change <> FIndex) or not FSpot.ScrolledAt(ARow) then
  begin
    Exit;
  end;
  FQueued := True;
  mGen := TAtlasIdeLineChangesData.Generation;
  TAtlasMainThread.ForceQueue(TAtlasFeature.LineChanges,
    procedure
    begin
      // Gleiche Generation: Der Stand lebt noch und mit ihm der Inline-Diff.
      if mGen = TAtlasIdeLineChangesData.Generation then
      begin
        Follow;
      end;
    end);
end;

procedure TAtlasInlineDiff.PaintLine(const ARect: TRect; AStage: TPaintLineStage; ABeforeEvent: Boolean;
  const AContext: INTACodeEditorPaintContext);
var
  mLine: Integer;
begin
  if IsOpen and TAtlasPaintedLine.Resolve(AStage, ABeforeEvent, AContext, FParts.Data.FileName, FParts.Data.Lines,
    mLine) and InRange(mLine, FChange.Line, FChange.Line + FChange.Count - 1) then
  begin
    Highlight(ARect, AContext, mLine);
  end;
end;

procedure TAtlasInlineDiff.Highlight(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  ALine: Integer);
var
  mClip: TAtlasEditorCodeClip;
  mColor: COLORREF;
  mSpan: TPoint;
  mWord: TRect;
begin
  mColor := ColorToRGB(TColor(TAtlasColors.ForBackground(
    TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Right - 2, ARect.Top + 1)).Add));
  mClip := TAtlasEditorCodeClip.Enter(AContext, ARect);
  try
    TAtlasIdeStyle.Blend(AContext.Canvas.Handle, ARect, mColor, cLineAlpha);
    for mSpan in TAtlasInlineDiffPlan.Spans(FParts.Data.Lines[ALine], FWords.New, ALine - FChange.Line, FTabWidth) do
    begin
      mWord := AContext.EditorState.GetCharacterPosPx(mSpan.X + 1, AContext.EditorLineNum);
      mWord.Right := AContext.EditorState.GetCharacterPosPx(mSpan.Y + 1, AContext.EditorLineNum).Left;
      TAtlasIdeStyle.Blend(AContext.Canvas.Handle, mWord, mColor, cWordAlpha);
    end;
  finally
    mClip.Leave;
  end;
end;

procedure TAtlasInlineDiff.PartClicked(APart: Integer);
var
  mGen: Integer;
begin
  mGen := TAtlasIdeLineChangesData.Generation;
  // Erst nach dem Mausereignis: Befehle verstecken das Fenster oder öffnen einen Dialog.
  TAtlasMainThread.ForceQueue(TAtlasFeature.LineChanges,
    procedure
    begin
      if mGen = TAtlasIdeLineChangesData.Generation then
      begin
        Run(APart);
      end;
    end);
end;

procedure TAtlasInlineDiff.Run(APart: Integer);
var
  mIndex, mChange: Integer;
  mAction: TAtlasLineAction;
begin
  mIndex := APart - TAtlasInlineDiffWindow.cFirstCommand;
  if not IsOpen or (mIndex > High(FActions) + Length(FSteps)) then
  begin
    Exit;
  end;
  if APart = TAtlasInlineDiffWindow.cBasePart then
  begin
    TAtlasIdeLineBase.Choose;
  end
  else if mIndex <= High(FActions) then
  begin
    mChange := FIndex;
    mAction := FActions[mIndex];
    Close;
    FParts.Actions.Run(mAction, mChange);
  end
  else
  begin
    case FSteps[mIndex - Length(FActions)] of
      TStep.Previous:
        FParts.Go(False);
      TStep.Next:
        FParts.Go(True);
      TStep.Close:
        Close;
    end;
  end;
end;

end.
