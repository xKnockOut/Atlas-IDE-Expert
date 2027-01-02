/// <summary>Austrittspunkte im Editor hervorheben: fragen, zeichnen und zwischen den Stellen springen
/// (#698).</summary>
/// <remarks>
/// Welche Stellen zählen, rechnet der Server (atlas.server.exitPoints, Atlas.Common.Semantics.ExitPoints); Antwort
/// lesen, Auslöser und Sprünge rechnet Atlas.Plugin.Editor.ExitPointPlan. Hier bleiben Zeitgeber, Anfrage,
/// Zeichnen und F3.
/// - Ein Zeitgeber (100 ms) liest den Cursor der Ansicht vorn. Steht er auf
///   einem Auslöser (TAtlasExitPoints.Triggers) und ruht zwei Takte, fragt Atlas
///   den laufenden Server im Hintergrund; nur die jüngste Antwort zählt, und
///   nur, solange der Text derselbe ist (TAtlasEditorSnapshots).
/// - Steht der Cursor auf einer markierten Stelle oder dem Routinennamen, bleibt
///   die Hervorhebung (F3 springt so auch auf das end); woanders verschwindet
///   sie, ebenso bei jeder Änderung am Text und mit einer Markierung (dann
///   gehört F3 der Markierungssuche).
/// - PaintLine (plsEndPaint) überzieht jede Stelle halb durchsichtig: Austritte
///   in der Warnfarbe, Austritte ohne Ergebnis und die Quellen einer Exception
///   in der Fehlerfarbe, Zuweisungen an Result in der Farbe für Hinzugefügtes,
///   Schleifen in der Akzentfarbe. Hinter dem Routinenkopf steht die Marke
///   („3 Austritte“, editor.exitPoints.badge); den Platz teilt sie mit den
///   anderen Zeichnern (TAtlasLineTail).
/// - F3/Umschalt+F3 (Atlas.IDE.Base.Commands.Hosting.Bindings) springt reihum, solange die
///   Hervorhebung steht und der Cursor auf einer ihrer Stellen liegt.
/// - editor.exitPoints aus oder Atlas aus: nichts. Je Datei oder überall
///   ausblenden über das Element ExitPoints (#628) an der Marke.
/// Gesichert über TAtlasFeature.ExitPoints (#493). Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.ExitPoints;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.ExitPointPlan,
  Atlas.Plugin.Editor.ExitPointAsk,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Vcl.Theme.EditorFont;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasExitPointsSessionFunc = reference to function: TLspSession;

  TAtlasIdeExitPoints = class
  public const
    cCommand = 'atlas.server.exitPoints';
  private const
    cTickMs = 100;
    /// <summary>So viele Takte ohne Bewegung, bevor Atlas den Server fragt.</summary>
    cIdleTicks = 2;
    cTimeoutMs = 1500;
    /// <summary>Deckkraft der Stellen über dem Text (0–255).</summary>
    cPointAlpha = 70;
    /// <summary>Anteil der Farbe am Hintergrund der Marke.</summary>
    cMarkStrength = 0.16;
    /// <summary>Innenabstand der Marke links und rechts in Pixeln.</summary>
    cMarkPadding = 4;
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private class var
    FInstance: TAtlasIdeExitPoints;
  private
    FSession: TAtlasExitPointsSessionFunc;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FTimer: TTimer;
    FWorkers: TAtlasWorkerSlot;
    FFont: TAtlasEditorFont;
    FRequest: Integer;
    FAsk: TAtlasExitPointAsk;
    // Stand der Hervorhebung: Datei und Pufferstand, Zeilen und Antwort.
    FLoaded: TAtlasEditorSnapshot;
    FLines: TArray<string>;
    FTabWidth: Integer;
    FSet: TAtlasExitPointSet;
    FBadge: Boolean;
    /// <summary>Takt des Zeitgebers: frischt die Hervorhebung auf und fängt Fehler ab.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Prüft Einstellungen und Editor, lädt neuen Text und fragt nach, wenn der Cursor lange genug
    /// ruht.</summary>
    procedure Update;
    /// <summary>Hervorhebung und gemerkten Stand verwerfen.</summary>
    procedure Forget;
    /// <summary>Neuer Text in ASnapshot: Die alte Antwort gilt nicht mehr.</summary>
    procedure Load(const AView: IOTAEditView; const ASnapshot: TAtlasEditorSnapshot);
    /// <summary>Steht die Schreibmarke lange genug auf einem Wort, nach dem noch nicht gefragt wurde?</summary>
    function Due(ALine, ACharacter: Integer; AExceptions, ALoops: Boolean): Boolean;
    /// <summary>Vergisst Antwort, Datei, Stand und Zeilen.</summary>
    procedure Clear;
    /// <summary>Fragt den Server im Hintergrund nach den Austrittspunkten an der Stelle ALine, ACharacter von
    /// AText.</summary>
    procedure Ask(const AText: string; ALine, ACharacter: Integer; AExceptions, ALoops: Boolean);
    /// <summary>Übernimmt die Antwort ASet; nur die jüngste und nur für den Text, nach dem gefragt wurde.</summary>
    procedure Accept(ARequest: Integer; const AFileName: string; AVersion: Cardinal; const ASet: TAtlasExitPointSet);
    /// <summary>Springt zur nächsten bzw. mit ABackward zur vorigen Stelle; False ohne Stellen oder Sprung.</summary>
    function Jump(ABackward: Boolean): Boolean;
    /// <summary>Zeichnet die Stellen der Zeile AText in ARect.</summary>
    procedure PaintPoints(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const AText: string;
      const APoints: TArray<TAtlasExitPoint>; ABack: TAtlasColor);
    /// <summary>Zeichnet die Plakette mit der Zahl der Stellen in die Zeile.</summary>
    procedure PaintBadge(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const AText: string;
      ABack: TAtlasColor);
    /// <summary>Zeichnet Stellen und Plakette in die Zeile, die Context zeichnet.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Lässt den oberen Editor neu zeichnen.</summary>
    class procedure Invalidate; static;
  public
    /// <summary>Hervorhebung, die über ASession beim Server fragt.</summary>
    constructor Create(const ASession: TAtlasExitPointsSessionFunc);
    destructor Destroy; override;
    /// <summary>Legt die Hervorhebung an, falls noch nicht da.</summary>
    class procedure Install(const ASession: TAtlasExitPointsSessionFunc); static;
    /// <summary>Gibt die Hervorhebung frei.</summary>
    class procedure Uninstall; static;
    /// <summary>True, solange die Hervorhebung angelegt ist.</summary>
    class function Installed: Boolean; static;
    /// <summary>F3 (ABackward: Umschalt+F3): zur nächsten Stelle springen, solange die Hervorhebung steht und der
    /// Cursor auf einer ihrer Stellen liegt; sonst False (die Taste geht weiter).</summary>
    class function TryJump(ABackward: Boolean): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.JSON,
  Atlas.Text.Lines,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Elements,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.PaintedLine,
  Atlas.Plugin.Editor.EditorStrings;

{ TAtlasIdeExitPoints.TEvents }

function TAtlasIdeExitPoints.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasIdeExitPoints.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeExitPoints }

constructor TAtlasIdeExitPoints.Create(const ASession: TAtlasExitPointsSessionFunc);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FSession := ASession;
  FIndex := -1;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FFont := TAtlasEditorFont.Create([]);
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeExitPoints.Destroy;
var
  mServices: INTACodeEditorServices;
  mPainted: Boolean;
begin
  FreeAndNil(FTimer);
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
  end;
  FEventsRef := nil;
  // Laufende Anfragen halten die Sitzung als rohen Zeiger: bis zu ihrem Ende abwarten (sie haben eine eigene
  // Zeitgrenze), nicht nur bis cStopMs.
  if FWorkers <> nil then
  begin
    FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  end;
  FreeAndNil(FWorkers);
  mPainted := FSet.Found;
  Clear;
  FreeAndNil(FFont);
  if mPainted then
  begin
    Invalidate;
  end;
  inherited;
end;

procedure TAtlasIdeExitPoints.TimerTick(Sender: TObject);
begin
  try
    Update;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.ExitPoints, E);
  end;
end;

/// <summary>Hervorhebung und gemerkten Stand verwerfen.</summary>
procedure TAtlasIdeExitPoints.Forget;
var
  mHad: Boolean;
begin
  mHad := FSet.Found;
  Clear;
  if mHad then
  begin
    Invalidate;
  end;
end;

/// <summary>Neuer Text in ASnapshot: Die alte Antwort gilt nicht mehr.</summary>
procedure TAtlasIdeExitPoints.Load(const AView: IOTAEditView; const ASnapshot: TAtlasEditorSnapshot);
begin
  if FLoaded.Matches(ASnapshot.FileName, ASnapshot.Version) then
  begin
    Exit;
  end;
  Forget;
  FLoaded := ASnapshot;
  FLines := TTextLines.SplitLines(ASnapshot.Text);
  FTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
end;

/// <summary>Steht die Schreibmarke lange genug auf einem Wort, nach dem noch nicht gefragt wurde?</summary>
function TAtlasIdeExitPoints.Due(ALine, ACharacter: Integer; AExceptions, ALoops: Boolean): Boolean;
var
  mLineText: string;
  mStart, mStop: Integer;
begin
  Result := False;
  mLineText := '';
  if ALine < Length(FLines) then
  begin
    mLineText := FLines[ALine];
  end;
  if not TAtlasExitPoints.Triggers(mLineText, ACharacter) or
    not TAtlasExitPoints.WordAt(mLineText, ACharacter, mStart, mStop) then
  begin
    FAsk.Reset;
    Exit;
  end;
  // Je Wort eine Anfrage: Cursorbewegungen innerhalb des Worts ändern den Schlüssel nicht.
  Result := FAsk.Due(TAtlasExitPointAsk.KeyOf(FLoaded.FileName, FLoaded.Version, ALine, mStart, AExceptions, ALoops),
    cIdleTicks);
end;

procedure ReadCaret(const AView: IOTAEditView; out ALine, ACharacter: Integer);
var
  mCursor: TOTAEditPos;
  mLineText: string;
begin
  mCursor := AView.CursorPos;
  ALine := Max(0, mCursor.Line - 1);
  mLineText := TAtlasEditorBuffer.LineText(AView, ALine + 1);
  ACharacter := Min(TLspSession.ColumnToIndex(mLineText, mCursor.Col, TAtlasEditorBuffer.TabWidth(AView.Buffer)),
    Length(mLineText));
end;

function HasBlock(const AView: IOTAEditView): Boolean;
var
  mBlock: IOTAEditBlock;
begin
  mBlock := AView.Block;
  Result := (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0);
end;

procedure TAtlasIdeExitPoints.Update;
var
  mView: IOTAEditView;
  mSnapshot: TAtlasEditorSnapshot;
  mExceptions, mLoops, mBadge: Boolean;
  mLine, mCharacter: Integer;
begin
  mView := nil;
  mBadge := False;
  if TAtlasEditorSettings.ExitPointsOn(mExceptions, mLoops, mBadge) and
    not TAtlasGuard.Disabled(TAtlasFeature.ExitPoints) then
  begin
    mView := TAtlasEditorBuffer.ActiveView;
  end;
  if (mView = nil) or (mView.Buffer = nil) or not TAtlasExitPoints.Handles(mView.Buffer.FileName) or
    HasBlock(mView) then
  begin
    Forget;
    Exit;
  end;
  if mBadge <> FBadge then
  begin
    FBadge := mBadge;
    if FSet.Found then
    begin
      Invalidate;
    end;
  end;
  mSnapshot := TAtlasEditorSnapshots.Get(mView);
  Load(mView, mSnapshot);
  ReadCaret(mView, mLine, mCharacter);
  if FSet.Holds(mLine, mCharacter) then
  begin
    Exit;
  end;
  if FSet.Found then
  begin
    FSet := Default(TAtlasExitPointSet);
    Invalidate;
  end;
  if Due(mLine, mCharacter, mExceptions, mLoops) then
  begin
    Ask(mSnapshot.Text, mLine, mCharacter, mExceptions, mLoops);
  end;
end;

procedure TAtlasIdeExitPoints.Clear;
begin
  FSet := Default(TAtlasExitPointSet);
  FLoaded := Default(TAtlasEditorSnapshot);
  FLines := nil;
  FAsk.ForgetAsked;
end;

procedure TAtlasIdeExitPoints.Accept(ARequest: Integer; const AFileName: string; AVersion: Cardinal;
  const ASet: TAtlasExitPointSet);
begin
  // Nur die jüngste Antwort und nur für den Text, nach dem gefragt wurde.
  if (ARequest <> FRequest) or not FLoaded.Matches(AFileName, AVersion) then
  begin
    Exit;
  end;
  FSet := ASet;
  if FSet.Found then
  begin
    Invalidate;
  end;
end;

function TAtlasIdeExitPoints.Jump(ABackward: Boolean): Boolean;
var
  mView: IOTAEditView;
  mSnapshot: TAtlasEditorSnapshot;
  mLine, mCharacter: Integer;
  mPoint: TAtlasExitPoint;
  mPosition: TOTAEditPos;
  mLineText: string;
begin
  Result := False;
  if not FSet.Found then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) or HasBlock(mView) then
  begin
    Exit;
  end;
  mSnapshot := TAtlasEditorSnapshots.Get(mView);
  if not FLoaded.Matches(mSnapshot.FileName, mSnapshot.Version) then
  begin
    Exit;
  end;
  ReadCaret(mView, mLine, mCharacter);
  if not FSet.Holds(mLine, mCharacter) or not FSet.Next(mLine, mCharacter, ABackward, mPoint) then
  begin
    Exit;
  end;
  mLineText := '';
  if mPoint.Line < Length(FLines) then
  begin
    mLineText := FLines[mPoint.Line];
  end;
  mPosition.Line := mPoint.Line + 1;
  mPosition.Col := TLspSession.IndexToColumn(mLineText, mPoint.Character, FTabWidth);
  mView.CursorPos := mPosition;
  mView.MoveViewToCursor;
  mView.Paint;
  Result := True;
end;

procedure TAtlasIdeExitPoints.PaintPoints(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AText: string; const APoints: TArray<TAtlasExitPoint>; ABack: TAtlasColor);
var
  mPoint: TAtlasExitPoint;
  mColors: TAtlasColors;
  mFirst, mLast: TRect;
  mDC: HDC;
  mSaved: Integer;
begin
  mColors := TAtlasColors.ForBackground(ABack);
  mDC := AContext.Canvas.Handle;
  mSaved := SaveDC(mDC);
  try
    TAtlasEditorCodeClip.Apply(mDC, AContext, ARect);
    for mPoint in APoints do
    begin
      mFirst := AContext.EditorState.GetCharacterPosPx(TLspSession.IndexToColumn(AText, mPoint.Character, FTabWidth),
        AContext.EditorLineNum);
      mLast := AContext.EditorState.GetCharacterPosPx(TLspSession.IndexToColumn(AText, mPoint.EndCharacter, FTabWidth),
        AContext.EditorLineNum);
      TAtlasIdeStyle.Blend(mDC, TRect.Create(mFirst.Left, ARect.Top, Max(mLast.Left, mFirst.Left + 1), ARect.Bottom),
        COLORREF(ColorToRGB(TColor(TAtlasExitPoints.RoleColor(mColors, mPoint.Role)))), cPointAlpha);
    end;
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

procedure TAtlasIdeExitPoints.PaintBadge(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AText: string; ABack: TAtlasColor);
var
  mCaption, mKey: string;
  mCell, mMark: TRect;
  mColors: TAtlasColors;
  mTone: TAtlasColor;
  mDC: HDC;
  mSaved, X, mTop: Integer;
  mSize: TSize;
  mBrush: HBRUSH;
begin
  mCaption := TAtlasExitPoints.BadgeText(FSet, TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.ExitPointsOne),
    TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.ExitPointsCount),
    TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.ExitPointsResultMissing));
  mCell := AContext.EditorState.GetCharacterPosPx(
    TLspSession.IndexToColumn(AText, Length(TrimRight(AText)), FTabWidth) + 2, AContext.EditorLineNum);
  mKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  X := TAtlasLineTail.Start(Self, mKey, mCell.Left);
  mColors := TAtlasColors.ForBackground(ABack);
  mTone := mColors.Warn;
  if FSet.ResultMissing then
  begin
    mTone := mColors.Error;
  end;
  FFont.Follow(AContext.Canvas.Font);
  mDC := AContext.Canvas.Handle;
  mSaved := SaveDC(mDC);
  mBrush := CreateSolidBrush(COLORREF(ColorToRGB(TColor(TAtlasColorMath.Mix(mTone, ABack, cMarkStrength)))));
  try
    // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
    TAtlasEditorCodeClip.Apply(mDC, AContext, ARect);
    SelectObject(mDC, FFont.Font.Handle);
    GetTextExtentPoint32W(mDC, PChar(mCaption), Length(mCaption), mSize);
    mTop := ARect.Top + Max(0, (ARect.Bottom - ARect.Top - mSize.cy) div 2);
    mMark := TRect.Create(X, ARect.Top + 1, X + mSize.cx + 2 * cMarkPadding, ARect.Bottom - 1);
    FillRect(mDC, mMark, mBrush);
    SetTextColor(mDC, COLORREF(ColorToRGB(TColor(mTone))));
    SetBkMode(mDC, TRANSPARENT);
    TextOutW(mDC, X + cMarkPadding, mTop, PChar(mCaption), Length(mCaption));
  finally
    DeleteObject(mBrush);
    RestoreDC(mDC, mSaved);
  end;
  TAtlasLineTail.Finish(Self, mKey, mMark.Right);
  TAtlasIdeElements.Painted(TAtlasIdeElements.Target(TAtlasDrawnElement.ExitPoints, AContext.FileName,
    FSet.RoutineLine, AText), mMark, AContext.EditView.TopRow, ARect.Height);
end;

/// <summary>Faden, der ASession fragt und die Antwort im Hauptthread an die laufende Hervorhebung gibt.</summary>
function Asker(ASession: TLspSession; const AArguments: string; ARequest: Integer; const AFileName: string;
  AVersion: Cardinal): TThread;
var
  mUse: ILspSessionUse;
begin
  mUse := ASession.Use;
  Result := TThread.CreateAnonymousThread(
    procedure
    var
      mAnswer: TJSONValue;
      mFound: TAtlasExitPointSet;
    begin
      mFound := Default(TAtlasExitPointSet);
      try
        mUse.Enter;
        try
          mAnswer := ASession.RunCommand(TAtlasIdeExitPoints.cCommand, AArguments, TAtlasIdeExitPoints.cTimeoutMs);
        finally
          mUse.Leave;
        end;
        try
          mFound := TAtlasExitPointSet.FromJson(mAnswer);
        finally
          mAnswer.Free;
        end;
      except
        // Server beschäftigt, weg oder zu alt (Befehl unbekannt): keine Hervorhebung, der Editor bleibt frei.
        on ELspClientError do
        begin
          mFound := Default(TAtlasExitPointSet);
        end;
      end;
      // Atlas gehört der Eintrag: beim Entladen verworfen.
      TAtlasMainThread.Queue(TAtlasFeature.ExitPoints,
        procedure
        begin
          if TAtlasIdeExitPoints.FInstance <> nil then
          begin
            TAtlasGuard.Run(TAtlasFeature.ExitPoints,
              procedure
              begin
                if TAtlasIdeExitPoints.FInstance <> nil then
                begin
                  TAtlasIdeExitPoints.FInstance.Accept(ARequest, AFileName, AVersion, mFound);
                end;
              end);
          end;
        end);
    end);
end;

procedure TAtlasIdeExitPoints.Ask(const AText: string; ALine, ACharacter: Integer; AExceptions, ALoops: Boolean);
var
  mSession: TLspSession;
  mWorker: TThread;
begin
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(FLoaded.FileName, AText);
  FWorkers.Prune;
  Inc(FRequest);
  mWorker := Asker(mSession, TAtlasExitPointAsk.Arguments(TLspSession.PathToUri(FLoaded.FileName), ALine, ACharacter,
    AExceptions, ALoops), FRequest, FLoaded.FileName, FLoaded.Version);
  FWorkers.Start(mWorker);
end;

procedure TAtlasIdeExitPoints.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mPoints: TArray<TAtlasExitPoint>;
  mLine: Integer;
  mBadge: Boolean;
  mBack: TAtlasColor;
begin
  if not FSet.Found or TAtlasGuard.Disabled(TAtlasFeature.ExitPoints) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    if not TAtlasPaintedLine.Resolve(Stage, BeforeEvent, Context, FLoaded.FileName, FLines, mLine) or
      TAtlasIdeElements.FileHidden(TAtlasDrawnElement.ExitPoints, Context.FileName) then
    begin
      Exit;
    end;
    mPoints := FSet.PointsAt(mLine);
    mBadge := FBadge and FSet.HasBadge and (mLine = FSet.RoutineLine);
    if (Length(mPoints) = 0) and not mBadge then
    begin
      Exit;
    end;
    mBack := TAtlasIdeStyle.SampleBack(Context.Canvas, Rect.Right - 2, Rect.Top + 1);
    if Length(mPoints) > 0 then
    begin
      PaintPoints(Rect, Context, FLines[mLine], mPoints, mBack);
    end;
    if mBadge then
    begin
      PaintBadge(Rect, Context, FLines[mLine], mBack);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.ExitPoints, E);
  end;
end;

class procedure TAtlasIdeExitPoints.Invalidate;
begin
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

class procedure TAtlasIdeExitPoints.Install(const ASession: TAtlasExitPointsSessionFunc);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeExitPoints.Create(ASession);
  end;
end;

class procedure TAtlasIdeExitPoints.Uninstall;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeExitPoints.Installed: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeExitPoints.TryJump(ABackward: Boolean): Boolean;
begin
  Result := (FInstance <> nil) and not TAtlasGuard.Disabled(TAtlasFeature.ExitPoints) and FInstance.Jump(ABackward);
end;

end.
