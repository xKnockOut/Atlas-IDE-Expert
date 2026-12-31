/// <summary>Marken an den Reitern eines Editorfensters: Haken am Steuerelement, der Streifen zeichnet und den Hinweis
/// ergänzt.</summary>
/// <remarks>
/// Marken an den Reitern eines Editorfensters (#563), ein Haken je Steuerelement der Reiter:
///   - Nach jedem Zeichnen der IDE (WM_PAINT) legt der Haken einen schmalen Streifen an den unteren Rand jedes Reiters
///     mit Befunden: rot bei Fehlern, gelb bei Warnungen ohne Fehler. Die IDE zeichnet ihre Reiter unverändert; fällt
///     der Haken weg, bleibt sie, wie sie war.
///   - Zeigt die IDE einen Hinweis zum Reiter (CM_HINTSHOW), hängt der Haken die Zahlen an: „Fehler: 2, Warnungen: 3“.
///   - Die Zahlen je Reiter merkt der Haken sich (Recount); neu zählt er, wenn sich der Stand der Befunde, die
///     Einstellung oder die Reiter ändern (Sync und beim Zeichnen). Die Quelle der Zahlen reicht die Shell herein
///     (TAtlasTabMarkerServices).
///   - Scheitert das Zeichnen (ItemRect wirft mehrmals hintereinander), schaltet sich der Haken ab und schreibt das
///     einmal ins Protokoll. Nach einem Fehler am Reiter-Steuerelement gibt es keine Marken, aber auch keinen Absturz.
/// Der Haken hängt über TAtlasWndProcHook (Kettenprüfung beim Aushängen, #1976); gibt die IDE das Steuerelement frei,
/// meldet FreeNotification das (Gone), und der Dienst räumt den Haken ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.TabMarkers.Hosting.Hook;

interface

uses
  System.Classes,
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Vcl.Controls.WndProcHook,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Contract,
  Atlas.IDE.Build.TabMarkers.Hosting.Strip;

type
  TAtlasTabMarkerHook = class(TComponent)
  public const
    /// <summary>Höhe des Streifens und Abstand zum Rand des Reiters in Pixeln bei 96 dpi.</summary>
    cStripHeight = 3;
    cInset = 2;
    cDesignPpi = 96;
    /// <summary>Fehlschläge von ItemRect hintereinander, ab denen der Haken aufgibt.</summary>
    cMaxFailures = 3;
    /// <summary>Stand der Zählung vor dem ersten Zählen (unterscheidet sich von jedem echten Stand).</summary>
    cNoVersion = -2;
    cItemRectFailed = 'ItemRect failed, ';
    /// <summary>Rot (220, 50, 47) und Gelb (232, 160, 20), auf hellen wie dunklen Reitern gut zu sehen.</summary>
    cErrorColor = TColor($002F32DC);
    cWarningColor = TColor($0014A0E8);
  private
    FStrip: TAtlasTabStrip;
    FServices: TAtlasTabMarkerServices;
    FHook: TAtlasWndProcHook;
    FGone: Boolean;
    FFailed: Boolean;
    FCaptions: TArray<string>;
    FCounts: TArray<TAtlasTabCounts>;
    FMode: TAtlasTabMarkMode;
    FVersion: Integer;
    /// <summary>Fensterprozedur des Hakens: ruft die der IDE und zeichnet danach bzw. ergänzt den Hinweis; nach einem
    /// Fehler nur noch die der IDE.</summary>
    procedure ControlProc(var AMessage: TMessage);
    /// <summary>Zeichnet die Streifen an die Reiter mit Befunden; zählt vorher neu, wenn sich Reiter oder Einstellung
    /// geändert haben.</summary>
    procedure Paint;
    /// <summary>Hängt die Zahlen der Befunde an den Hinweis des Reiters unter der Maus.</summary>
    procedure ExtendHint(const AMessage: TMessage);
    /// <summary>Zahlen neu zählen: für die Reiter, die jetzt da sind, nach AMode.</summary>
    procedure Recount(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode);
    /// <summary>Schaltet den Haken mit dem Grund AReason im Protokoll ab (einmal).</summary>
    procedure Fail(const AReason: string);
    /// <summary>Haben sich Beschriftungen ACaptions oder Einstellung AMode seit der letzten Zählung geändert?</summary>
    function Stale(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode): Boolean;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>Der Haken besitzt AStrip und hängt sich erst mit Attach ein.</summary>
    constructor CreateHook(const AStrip: TAtlasTabStrip; const AServices: TAtlasTabMarkerServices);
    destructor Destroy; override;
    /// <summary>In die Kette des Steuerelements einhängen und neu zeichnen lassen.</summary>
    procedure Attach;
    /// <summary>Aushängen und die Marken wegzeichnen; danach ohne Wirkung.</summary>
    procedure Detach;
    /// <summary>Stand der Befunde (AVersion) oder Einstellung (AMode) hat sich geändert: neu zählen und zeichnen.
    /// </summary>
    procedure Sync(AVersion: Integer; AMode: TAtlasTabMarkMode);
    /// <summary>Marke des Reiters AIndex nach dem letzten Zählen; keine ohne Zahlen oder außerhalb.</summary>
    function MarkAt(AIndex: Integer): TAtlasTabMark;
    /// <summary>Farbe des Streifens für die Marke AMark (Fehler rot, Warnung gelb, sonst keine).</summary>
    class function ColorOf(AMark: TAtlasTabMark): TColor; static;
    /// <summary>Hat die IDE das Steuerelement freigegeben?</summary>
    property Gone: Boolean read FGone;
    /// <summary>Hat der Haken aufgegeben?</summary>
    property Failed: Boolean read FFailed;
    /// <summary>Zugriff auf das Steuerelement der Reiter.</summary>
    property Strip: TAtlasTabStrip read FStrip;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Winapi.Windows,
  Atlas.IDE.Build.TabMarkers.Hosting.Marks,
  Atlas.IDE.Build.TabMarkers.Hosting.Texts;

{ TAtlasTabMarkerHook }

constructor TAtlasTabMarkerHook.CreateHook(const AStrip: TAtlasTabStrip; const AServices: TAtlasTabMarkerServices);
begin
  inherited Create(nil);
  FStrip := AStrip;
  FServices := AServices;
  FVersion := cNoVersion;
end;

procedure TAtlasTabMarkerHook.Attach;
begin
  if (FHook <> nil) or FGone then
  begin
    Exit;
  end;
  FStrip.Control.FreeNotification(Self);
  FHook := TAtlasWndProcHook.Create(FStrip.Control, ControlProc);
  FStrip.Control.Invalidate;
end;

destructor TAtlasTabMarkerHook.Destroy;
begin
  Detach;
  // Detach hat den Haken schon ausgehängt; nach dem Freigeben des Steuerelements bleibt nur das Vergessen.
  TAtlasWndProcHook.Unhook(FHook);
  FreeAndNil(FStrip);
  inherited Destroy;
end;

class function TAtlasTabMarkerHook.ColorOf(AMark: TAtlasTabMark): TColor;
begin
  Result := clNone;
  if AMark = TAtlasTabMark.Error then
  begin
    Result := cErrorColor;
  end
  else if AMark = TAtlasTabMark.Warning then
  begin
    Result := cWarningColor;
  end;
end;

procedure TAtlasTabMarkerHook.Detach;
begin
  if FHook = nil then
  begin
    Exit;
  end;
  TAtlasWndProcHook.Unhook(FHook);
  if not FGone and (FStrip <> nil) then
  begin
    FStrip.Control.RemoveFreeNotification(Self);
    // Die IDE zeichnet ohne unsere Streifen neu.
    FStrip.Control.Invalidate;
  end;
end;

procedure TAtlasTabMarkerHook.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (FStrip <> nil) and (AComponent = FStrip.Control) then
  begin
    // Das Steuerelement ist schon freigegeben: nur die Kette vergessen. Der Dienst räumt den Haken beim nächsten
    // Takt ab.
    FGone := True;
    TAtlasWndProcHook.Forget(FHook);
  end;
end;

procedure TAtlasTabMarkerHook.ControlProc(var AMessage: TMessage);
begin
  FHook.CallOld(AMessage);
  if FGone or FFailed then
  begin
    Exit;
  end;
  // Ein Fehler beim Zeichnen darf die IDE nicht stören: der Haken gibt auf und sagt es einmal.
  try
    if AMessage.Msg = WM_PAINT then
    begin
      Paint;
    end
    else if AMessage.Msg = CM_HINTSHOW then
    begin
      ExtendHint(AMessage);
    end;
  except
    on E: Exception do
    begin
      Fail(E.ClassName + ': ' + E.Message);
    end;
  end;
end;

procedure TAtlasTabMarkerHook.Fail(const AReason: string);
begin
  if FFailed then
  begin
    Exit;
  end;
  FFailed := True;
  if Assigned(FServices.Log) then
  begin
    FServices.Log('tab markers: switched off, ' + AReason);
  end;
end;

function TAtlasTabMarkerHook.Stale(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode): Boolean;
var
  mIndex: Integer;
begin
  Result := (AMode <> FMode) or (Length(ACaptions) <> Length(FCaptions));
  mIndex := 0;
  while not Result and (mIndex < Length(ACaptions)) do
  begin
    Result := ACaptions[mIndex] <> FCaptions[mIndex];
    Inc(mIndex);
  end;
end;

procedure TAtlasTabMarkerHook.Recount(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode);
begin
  FCaptions := ACaptions;
  FMode := AMode;
  FCounts := nil;
  if (AMode <> TAtlasTabMarkMode.Off) and Assigned(FServices.CountsFor) then
  begin
    FCounts := FServices.CountsFor(ACaptions, AMode);
  end;
end;

procedure TAtlasTabMarkerHook.Sync(AVersion: Integer; AMode: TAtlasTabMarkMode);
begin
  if FGone or FFailed or ((AVersion = FVersion) and (AMode = FMode) and not Stale(FStrip.Captions, AMode)) then
  begin
    Exit;
  end;
  FVersion := AVersion;
  Recount(FStrip.Captions, AMode);
  FStrip.Control.Invalidate;
end;

function TAtlasTabMarkerHook.MarkAt(AIndex: Integer): TAtlasTabMark;
begin
  Result := TAtlasTabMark.None;
  if (AIndex >= 0) and (AIndex < Length(FCounts)) then
  begin
    Result := TAtlasTabMarks.MarkOf(FCounts[AIndex]);
  end;
end;

procedure TAtlasTabMarkerHook.Paint;
var
  mCanvas: TControlCanvas;
  mCaptions: TArray<string>;
  mMode: TAtlasTabMarkMode;
  mIndex: Integer;
  mRect, mClient: TRect;
  mMark: TAtlasTabMark;
  mInset, mHeight: Integer;
begin
  mMode := FServices.Mode();
  mCaptions := FStrip.Captions;
  if Stale(mCaptions, mMode) then
  begin
    Recount(mCaptions, mMode);
  end;
  if mMode = TAtlasTabMarkMode.Off then
  begin
    Exit;
  end;
  mClient := FStrip.Control.ClientRect;
  mInset := MulDiv(cInset, FStrip.Control.CurrentPPI, cDesignPpi);
  mHeight := MulDiv(cStripHeight, FStrip.Control.CurrentPPI, cDesignPpi);
  mCanvas := TControlCanvas.Create;
  try
    mCanvas.Control := FStrip.Control;
    for mIndex := 0 to Min(Length(FCounts), Length(mCaptions)) - 1 do
    begin
      mMark := MarkAt(mIndex);
      if mMark = TAtlasTabMark.None then
      begin
        Continue;
      end;
      mRect := FStrip.RectOf(mIndex);
      if FStrip.Failures >= cMaxFailures then
      begin
        Fail(cItemRectFailed + FStrip.LastError);
        Exit;
      end;
      if not mRect.IsEmpty and mRect.IntersectsWith(mClient) then
      begin
        mCanvas.Brush.Color := ColorOf(mMark);
        mCanvas.FillRect(TRect.Create(mRect.Left + mInset, mRect.Bottom - mHeight - mInset, mRect.Right - mInset,
          mRect.Bottom - mInset));
      end;
    end;
  finally
    mCanvas.Free;
  end;
end;

procedure TAtlasTabMarkerHook.ExtendHint(const AMessage: TMessage);
var
  mInfo: PHintInfo;
  mIndex: Integer;
  mTip: string;
begin
  mInfo := PHintInfo(AMessage.LParam);
  if (mInfo = nil) or (FServices.Mode() = TAtlasTabMarkMode.Off) then
  begin
    Exit;
  end;
  mIndex := FStrip.IndexAt(mInfo.CursorPos);
  if (mIndex < 0) or (mIndex >= Length(FCounts)) then
  begin
    Exit;
  end;
  mTip := TAtlasTabMarkStrings.Tip(FCounts[mIndex]);
  if mTip = '' then
  begin
    Exit;
  end;
  if mInfo.HintStr = '' then
  begin
    mInfo.HintStr := mTip;
  end
  else
  begin
    mInfo.HintStr := mInfo.HintStr + sLineBreak + mTip;
  end;
end;

end.
