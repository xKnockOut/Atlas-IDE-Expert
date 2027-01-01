/// <summary>Markierung und Hover der Issue-Kennungen im Editor.</summary>
/// <remarks>
/// Markierung und Hover der Issue-Kennungen im Editor (#1265), Teil von
/// Atlas.IDE.Tracker.Issues.Hosting.CodeLinks:
/// - TAtlasCodeLinkPainter unterstreicht die Kennungen einer gezeichneten Zeile
///   gepunktet und liefert, wo sie stehen (TAtlasCodeLinkHit).
/// - TAtlasCodeLinkHover zeigt nach TAtlasCloseRules.cTooltipShowDelayMs die
///   Kurzvorschau: Stand aus dem Zwischenspeicher der Vorschau (Peek), sonst
///   „Wird geladen …“ und eine Kurzabfrage im Hintergrund (Lookup); ein nicht
///   mehr frischer Stand (IAtlasIssueLookups.Fresh) wird dabei aufgefrischt.
/// Gesichert über TAtlasFeature.IssueLinks (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CodeLinkMarks;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  ToolsAPI.Editor,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip,
  Atlas.Plugin.Diagnostics.MainThread;

type
  /// <summary>Gezeichnete Kennung (Koordinaten des Editors).</summary>
  TAtlasCodeLinkHit = record
    Wnd: HWND;
    FileName: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
    TopRow: Integer;
    Rect: TRect;
    Match: TAtlasIssueKeyMatch;
    /// <summary>Kennung AMatch in der gerade gezeichneten Zeile von AContext, gezeichnet in ARect. Getroffen wird
    /// nur der sichtbare Teil: Bei waagrechtem Bildlauf liegt der Rest unter Zeilennummern und Rinne.</summary>
    class function Create(const AContext: INTACodeEditorPaintContext; const ARect: TRect;
      const AMatch: TAtlasIssueKeyMatch): TAtlasCodeLinkHit; static;
  end;

  /// <summary>Unterstreicht die Kennungen einer Zeile des Editors.</summary>
  TAtlasCodeLinkPainter = class
  public const
    /// <summary>Anteil der Akzentfarbe an der Unterstreichung (Rest: Hintergrund).</summary>
    cLineStrength = 0.75;
  public
    /// <summary>AText: Zeile des Stands; ATabWidth: Tabulatorweite des Puffers. Ergebnis: die gezeichneten
    /// Kennungen.</summary>
    class function Paint(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const AText: string;
      const AMatches: TArray<TAtlasIssueKeyMatch>; ATabWidth: Integer): TArray<TAtlasCodeLinkHit>; static;
  end;

  /// <summary>Kurzvorschau über einer Kennung.</summary>
  TAtlasCodeLinkHover = class
  private
    FLookups: TFunc<IAtlasIssueLookups>;
    FPreviewActive: TFunc<Boolean>;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    FTip: TAtlasTitledTip;
    FHit: TAtlasCodeLinkHit;
    FOn: Boolean;
    FSince: UInt64;
    FScreen: TRect;
    FTipKey: string;
    FTarget: TAtlasTrackerTarget;
    /// <summary>Abfragen beim Tracker; nil ohne.</summary>
    function Lookups: IAtlasIssueLookups;
    /// <summary>Tooltip zur Kennung unter der Maus zeigen.</summary>
    procedure ShowTip;
    /// <summary>Tooltip der Kennung AKey mit Zustand AState und Einzelheiten ADetails füllen.</summary>
    procedure ShowState(const AKey: string; AState: TAtlasIssueTipState; const ADetails: TAtlasTrackerDetails;
      AError: TAtlasCiFetchError);
    /// <summary>Antwort zur Kennung AKey übernehmen, solange der Tooltip sie noch zeigt.</summary>
    procedure LookedUp(const AKey: string; ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails;
      AError: TAtlasCiFetchError);
  public
    /// <summary>ALookups: Kurzabfrage (Zwischenspeicher der Vorschau); liefert nil ohne. APreviewActive:
    /// issues.preview an (Fußzeile des Hovers).</summary>
    constructor Create(const ALookups: TFunc<IAtlasIssueLookups>; const APreviewActive: TFunc<Boolean>);
    destructor Destroy; override;
    /// <summary>Maus über AHit (AOn) bzw. über keiner Kennung; eine andere Kennung schließt den Tooltip.</summary>
    procedure SetHit(const AHit: TAtlasCodeLinkHit; AOn: Boolean);
    /// <summary>Lage der Kennung auf dem Bildschirm.</summary>
    procedure SetScreen(const ARect: TRect);
    /// <summary>Takt: Tooltip zeigen, wenn die Maus lange genug da ist, schließen, wenn sie weg ist.
    /// ATarget: Tracker des Stands.</summary>
    procedure Check(AShown: Boolean; const ATarget: TAtlasTrackerTarget);
    /// <summary>Tooltip ausblenden.</summary>
    procedure Hide;
    /// <summary>Liegt APoint (Bildschirm) über dem offenen Tooltip?</summary>
    function Over(const APoint: TPoint): Boolean;
    /// <summary>Prüfung, ob dieses Objekt noch lebt; gilt auch danach (Nachgereichtes des Besitzers).</summary>
    function AliveCheck: TFunc<Boolean>;
    /// <summary>Steht die Maus über einer Kennung?</summary>
    property Hovering: Boolean read FOn;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.DateUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Refresh;

{ TAtlasCodeLinkHit }

class function TAtlasCodeLinkHit.Create(const AContext: INTACodeEditorPaintContext; const ARect: TRect;
  const AMatch: TAtlasIssueKeyMatch): TAtlasCodeLinkHit;
begin
  Result.Wnd := AContext.EditControl.Handle;
  Result.FileName := AContext.FileName;
  Result.Line := AContext.LogicalLineNum - 1;
  Result.TopRow := AContext.EditView.TopRow;
  Result.Rect := TAtlasEditorCodeClip.Area(AContext, ARect);
  Result.Match := AMatch;
end;

/// <summary>Gepunktet wie die Links des Editors: jeder zweite Pixel von AFrom bis vor ATo.</summary>
procedure DotLine(ADC: HDC; AFrom, ATo, AY: Integer; AColor: COLORREF);
var
  mX: Integer;
begin
  mX := AFrom;
  while mX < ATo do
  begin
    SetPixel(ADC, mX, AY, AColor);
    Inc(mX, 2);
  end;
end;

{ TAtlasCodeLinkPainter }

class function TAtlasCodeLinkPainter.Paint(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AText: string; const AMatches: TArray<TAtlasIssueKeyMatch>; ATabWidth: Integer): TArray<TAtlasCodeLinkHit>;
var
  mMatch: TAtlasIssueKeyMatch;
  mFirst, mLast: TRect;
  mBack: TAtlasColor;
  mColor: COLORREF;
  mDC: HDC;
  mSaved: Integer;
begin
  Result := nil;
  mBack := TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Right - 2, ARect.Top + 1);
  mColor := COLORREF(ColorToRGB(TColor(TAtlasColorMath.Mix(TAtlasColors.ForBackground(mBack).Accent, mBack,
    cLineStrength))));
  mDC := AContext.Canvas.Handle;
  mSaved := SaveDC(mDC);
  try
    TAtlasEditorCodeClip.Apply(mDC, AContext, ARect);
    for mMatch in AMatches do
    begin
      mFirst := AContext.EditorState.GetCharacterPosPx(TLspSession.IndexToColumn(AText, mMatch.Character, ATabWidth),
        AContext.EditorLineNum);
      mLast := AContext.EditorState.GetCharacterPosPx(
        TLspSession.IndexToColumn(AText, mMatch.Character + mMatch.Length, ATabWidth), AContext.EditorLineNum);
      DotLine(mDC, mFirst.Left, mLast.Left, ARect.Bottom - 2, mColor);
      Result := Result + [TAtlasCodeLinkHit.Create(AContext,
        TRect.Create(mFirst.Left, ARect.Top, Max(mLast.Left, mFirst.Left + 1), ARect.Bottom), mMatch)];
    end;
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

{ TAtlasCodeLinkHover }

function TAtlasCodeLinkHover.AliveCheck: TFunc<Boolean>;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result :=
    function: Boolean
    begin
      Result := mAlive.Alive;
    end;
end;

constructor TAtlasCodeLinkHover.Create(const ALookups: TFunc<IAtlasIssueLookups>;
  const APreviewActive: TFunc<Boolean>);
begin
  inherited Create;
  FLookups := ALookups;
  FPreviewActive := APreviewActive;
  FAlive := TAtlasRequestAlive.Create;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.IssueLinks;
end;

destructor TAtlasCodeLinkHover.Destroy;
begin
  FAlive.Kill;
  FreeAndNil(FTip);
  FHit := Default(TAtlasCodeLinkHit);
  FLookups := nil;
  FPreviewActive := nil;
  FTipKey := '';
  inherited Destroy;
end;

function TAtlasCodeLinkHover.Lookups: IAtlasIssueLookups;
begin
  Result := nil;
  if Assigned(FLookups) then
  begin
    Result := FLookups();
  end;
end;

procedure TAtlasCodeLinkHover.ShowTip;
var
  mLookups: IAtlasIssueLookups;
  mTarget: TAtlasTrackerTarget;
  mDetails: TAtlasTrackerDetails;
  mKey: string;
  mAlive: IAtlasRequestAlive;
  mCached: Boolean;
begin
  mLookups := Lookups;
  if mLookups = nil then
  begin
    Exit;
  end;
  mTarget := FHit.Match.IssueTarget(FTarget);
  mCached := mLookups.Peek(mTarget, FHit.Match.IssueKey, mDetails);
  if mCached then
  begin
    ShowState(FHit.Match.Key, TAtlasIssueTipState.Found, mDetails, TAtlasCiFetchError.None);
  end
  else
  begin
    ShowState(FHit.Match.Key, TAtlasIssueTipState.Loading, mDetails, TAtlasCiFetchError.None);
  end;
  // Erst der Hover fragt; ein frischer Stand braucht keine Abfrage.
  if mCached and mLookups.Fresh(mDetails) then
  begin
    Exit;
  end;
  mAlive := FAlive;
  mKey := FHit.Match.Key;
  mLookups.Lookup(mTarget, FHit.Match.IssueKey,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    begin
      if mAlive.Alive then
      begin
        LookedUp(mKey, ASucceeded, ADetails, AError);
      end;
    end);
end;

procedure TAtlasCodeLinkHover.ShowState(const AKey: string; AState: TAtlasIssueTipState;
  const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError);
var
  mText: string;
begin
  mText := TAtlasIssueTip.Compose(AKey, AState, ADetails, AError, TTimeZone.Local.ToUniversalTime(Now),
    Assigned(FPreviewActive) and FPreviewActive());
  FTipKey := AKey;
  // Farben und Schrift des IDE-Themas, sonst hell im dunklen Editor.
  TAtlasIdeStyle.Apply(FTip, FScreen);
  FTip.ShowNote(AKey, mText, Point(FScreen.Left, FScreen.Bottom + 2));
end;

procedure TAtlasCodeLinkHover.LookedUp(const AKey: string; ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails;
  AError: TAtlasCiFetchError);
var
  mCached: TAtlasTrackerDetails;
  mLookups: IAtlasIssueLookups;
begin
  // Nur, solange der Tooltip noch diese Kennung zeigt.
  if not FOn or not FTip.IsShown or (FTipKey <> AKey) then
  begin
    Exit;
  end;
  if ASucceeded then
  begin
    ShowState(AKey, TAtlasIssueTipState.Found, ADetails, AError);
  end
  else if AError = TAtlasCiFetchError.NotFound then
  begin
    ShowState(AKey, TAtlasIssueTipState.NotFound, ADetails, AError);
  end
  else
  begin
    mLookups := Lookups;
    if not ((mLookups <> nil) and mLookups.Peek(FHit.Match.IssueTarget(FTarget), FHit.Match.IssueKey, mCached)) then
    begin
      // Ohne Netz bleibt ein vorhandener Stand stehen; sonst der Grund.
      ShowState(AKey, TAtlasIssueTipState.Failed, ADetails, AError);
    end;
  end;
end;

procedure TAtlasCodeLinkHover.SetHit(const AHit: TAtlasCodeLinkHit; AOn: Boolean);
var
  mChanged: Boolean;
begin
  mChanged := AOn <> FOn;
  if AOn and FOn then
  begin
    mChanged := (AHit.Wnd <> FHit.Wnd) or (AHit.Line <> FHit.Line) or
      (AHit.Match.Character <> FHit.Match.Character) or not TPathKeys.Same(AHit.FileName, FHit.FileName);
  end;
  if not mChanged then
  begin
    Exit;
  end;
  Hide;
  FOn := AOn;
  FHit := AHit;
  FSince := TThread.GetTickCount64;
end;

procedure TAtlasCodeLinkHover.SetScreen(const ARect: TRect);
begin
  FScreen := ARect;
end;

procedure TAtlasCodeLinkHover.Check(AShown: Boolean; const ATarget: TAtlasTrackerTarget);
begin
  if not FOn then
  begin
    Exit;
  end;
  // Kein Stand mehr, oder die Maus hat die Kennung verlassen, ohne dass der Editor es gemeldet hat (anderes
  // Fenster).
  if not AShown or (not PtInRect(FScreen, Mouse.CursorPos) and not Over(Mouse.CursorPos)) then
  begin
    SetHit(Default(TAtlasCodeLinkHit), False);
  end
  else if not FTip.IsShown and (TThread.GetTickCount64 - FSince >= TAtlasCloseRules.cTooltipShowDelayMs) then
  begin
    FTarget := ATarget;
    ShowTip;
  end;
end;

procedure TAtlasCodeLinkHover.Hide;
begin
  FTipKey := '';
  if (FTip <> nil) and FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
end;

function TAtlasCodeLinkHover.Over(const APoint: TPoint): Boolean;
begin
  Result := (FTip <> nil) and FTip.IsShown and PtInRect(FTip.BoundsRect, APoint);
end;

end.
