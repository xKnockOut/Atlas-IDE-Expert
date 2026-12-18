/// <summary>Gezeichnete Elemente im Editor: wer was wo zeichnet, was ausgeblendet ist, und das Ausblenden direkt am
/// Element.</summary>
/// <remarks>
/// Gezeichnete Elemente im Editor (#628): Jeder Zeichner von Atlas meldet,
/// was er wo gezeichnet hat (Painted), und fragt vorher, ob das Element an
/// dieser Stelle ausgeblendet ist (Hidden, FileHidden). Grundlage für
/// „Ausblenden direkt am Element“ (Atlas.IDE.Editor.Hide.Hosting.Service).
/// - Treffer: je Datei und Zeile die Elemente mit Rechteck (Koordinaten des
///   Editors), oberster Zeile der Ansicht und Zeilenhöhe. Jedes Zeichnen des
///   Editors beginnt eine neue Runde (OnEditorBeginPaint); beim Zeichnen einer
///   Zeile fallen die Treffer älterer Runden weg, die der laufenden bleiben.
///   So stimmen die Treffer mit dem, was zu sehen ist, auch wenn Zeichner vor
///   oder nach dieser Unit an die Reihe kommen. Nach Scrollen verschiebt At die
///   Rechtecke um die Zahl der Zeilen.
/// - Ausgeblendet: Einträge "hidden" der Projektdatei .atlas (#486) über
///   TAtlasHiddenIndex; neu aufgebaut, sobald die Projektdatei einen neuen
///   Stand hat (Version und Stand reicht die Shell bei Start herein).
/// - Rechtsklick auf ein überlagertes Element (Code Lens, Inlay-Hint,
///   Blockende-Beschriftung): Atlas schluckt das Loslassen der rechten Taste
///   für dieses Editorfenster (das Kontextmenü der IDE bleibt zu) und ruft
///   OnOverlayMenu mit den Elementen und der Mausposition. Jeder Rechtsklick
///   auf ein Element merkt die Elemente für den Befehl „Element ausblenden …“
///   im Atlas-Untermenü (TakeClick, höchstens ClickMs alt).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Platform.Elements;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.AppEvnts,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Settings.HiddenPlaces,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Projektdatei .atlas: Version zählt jeden neu gelesenen Stand, Current liefert ihn.</summary>
  TAtlasElementsTeamFile = record
    Version: TFunc<Integer>;
    Current: TFunc<TAtlasTeamSettings>;
  end;

  /// <summary>Ein gezeichnetes Element.</summary>
  TAtlasElementHit = record
    Target: TAtlasHideTarget;
    /// <summary>Koordinaten des Editors beim Zeichnen.</summary>
    Rect: TRect;
    TopRow: Integer;
    LineHeight: Integer;
    Round: Cardinal;
  end;

  TAtlasIdeElements = class
  public const
    /// <summary>So lange gilt ein Rechtsklick auf ein Element für „Element ausblenden …“.</summary>
    cClickMs = 60000;
    /// <summary>So lange nach dem Drücken wird das Loslassen der rechten Taste geschluckt.</summary>
    cRightUpMs = 5000;
    /// <summary>Mehr gemerkte Zeilen: alle vergessen (der Editor zeichnet sie ohnehin neu).</summary>
    cMaxLines = 5000;
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private class var
    FInstance: TAtlasIdeElements;
    FOnOverlayMenu: TAtlasOverlayMenuProc;
    FTeamFile: TAtlasElementsTeamFile;
  private
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FAppEvents: TApplicationEvents;
    FHits: TDictionary<string, TArray<TAtlasElementHit>>;
    FRound: Cardinal;
    FHidden: TAtlasHiddenIndex;
    FHiddenVersion: Integer;
    FClickFile: string;
    FClickTargets: TArray<TAtlasHideTarget>;
    FClickAt: UInt64;
    FPendingWnd: HWND;
    FPendingAt: UInt64;
    FPendingTargets: TArray<TAtlasHideTarget>;
    /// <summary>Schlüssel für Zeile ALine der Datei AFileName.</summary>
    class function KeyOf(const AFileName: string; ALine: Integer): string; static;
    /// <summary>True, wenn A und B dieselbe Datei nennen.</summary>
    class function SameFile(const A, B: string): Boolean; static;
    /// <summary>Ausgeblendete Elemente aus der Projektdatei .atlas, neu gebaut, wenn sie sich geändert hat.</summary>
    function Index: TAtlasHiddenIndex;
    /// <summary>Beginn des Zeichnens: neue Runde für die gemerkten Treffer.</summary>
    procedure BeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
    /// <summary>Vergisst für die gezeichnete Zeile die Treffer früherer Runden.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Rechtsklick im Editor: merkt die Elemente unter der Maus; über einem überlagerten Element ersetzt das
    /// eigene Menü das der IDE.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Schluckt das Loslassen der rechten Taste nach einem Klick auf ein überlagertes Element und öffnet das
    /// eigene Menü.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Behält zu AKey nur die Treffer der laufenden Runde.</summary>
    procedure DropOld(const AKey: string);
    /// <summary>Elemente an der Mausstelle AX, AY in der Datei AFileName ab Zeile ATopRow.</summary>
    function HitsAt(const AFileName: string; ATopRow, AX, AY: Integer): TArray<TAtlasHideTarget>;
  public
    /// <summary>Leere Ablage der Treffer.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Startet das Merken mit dem Zugang ATeamFile zur Projektdatei .atlas.</summary>
    class procedure Start(const ATeamFile: TAtlasElementsTeamFile); static;
    /// <summary>Beendet das Merken und vergisst die Haken.</summary>
    class procedure Stop; static;
    /// <summary>AElement an ALine (0-basiert) von AFileName gezeichnet; ARect in Koordinaten des Editors,
    /// ATopRow die oberste Zeile der Ansicht, ALineHeight die Zeilenhöhe in Pixeln.</summary>
    class procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
      static;
    /// <summary>Ziel für Painted: AElement an ALine (0-basiert) von AFileName mit dem Rohtext AAnchor.</summary>
    class function Target(AElement: TAtlasDrawnElement; const AFileName: string; ALine: Integer;
      const AAnchor: string): TAtlasHideTarget; static;
    /// <summary>Element an AAnchor (Rohtext, wird normalisiert) per .atlas ausgeblendet?</summary>
    class function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean; static;
    /// <summary>Element in der ganzen Datei per .atlas ausgeblendet?</summary>
    class function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean; static;
    /// <summary>Zuletzt an ALine (0-basiert) gezeichnete Elemente, je Element einmal.</summary>
    class function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>; static;
    /// <summary>Elemente unter X, Y (Koordinaten des Editors) bei oberster Zeile ATopRow.</summary>
    class function At(const AFileName: string; ATopRow, AX, AY: Integer): TArray<TAtlasHideTarget>; static;
    /// <summary>Elemente des letzten Rechtsklicks in AFileName (höchstens ClickMs alt); vergisst ihn.</summary>
    class function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean; static;
    /// <summary>Alle Treffer vergessen und den Editor neu zeichnen lassen (nach dem Ausblenden).</summary>
    class procedure Reset; static;
    /// <summary>Öffnet das Menü zu überlagerten Elementen am Bildschirmpunkt.</summary>
    class property OnOverlayMenu: TAtlasOverlayMenuProc read FOnOverlayMenu write FOnOverlayMenu;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.Editor.Refresh;

{ TAtlasIdeElements.TEvents }

function TAtlasIdeElements.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevBeginEndPaintEvents, cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasIdeElements.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [Low(TPaintLineStage)];
end;

{ TAtlasIdeElements }

constructor TAtlasIdeElements.Create;
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FIndex := -1;
  FHiddenVersion := -1;
  FHits := TDictionary<string, TArray<TAtlasElementHit>>.Create;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorBeginPaint := BeginPaint;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FAppEvents := TApplicationEvents.Create(nil);
  FAppEvents.OnMessage := AppMessage;
end;

destructor TAtlasIdeElements.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  if FAppEvents <> nil then
  begin
    FAppEvents.OnMessage := nil;
    FAppEvents.Free;
  end;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorBeginPaint := nil;
  FEvents.OnEditorPaintLine := nil;
  FEvents.OnEditorMouseDown := nil;
  FEventsRef := nil;
  FHidden.Free;
  FHits.Free;
  inherited Destroy;
end;

class function TAtlasIdeElements.KeyOf(const AFileName: string; ALine: Integer): string;
begin
  Result := AnsiLowerCase(AFileName) + '|' + IntToStr(ALine);
end;

class function TAtlasIdeElements.SameFile(const A, B: string): Boolean;
begin
  Result := AnsiSameText(A, B);
end;

function TAtlasIdeElements.Index: TAtlasHiddenIndex;
var
  mTeam: TAtlasTeamSettings;
  mVersion: Integer;
begin
  mVersion := 0;
  if Assigned(FTeamFile.Version) then
  begin
    mVersion := FTeamFile.Version();
  end;
  if (FHidden = nil) or (FHiddenVersion <> mVersion) then
  begin
    FreeAndNil(FHidden);
    FHiddenVersion := mVersion;
    mTeam := Default(TAtlasTeamSettings);
    if Assigned(FTeamFile.Current) then
    begin
      mTeam := FTeamFile.Current();
    end;
    if mTeam.Valid then
    begin
      FHidden := TAtlasHiddenIndex.Create(mTeam.Hidden, mTeam.Folder);
    end
    else
    begin
      FHidden := TAtlasHiddenIndex.Create(nil, '');
    end;
  end;
  Result := FHidden;
end;

procedure TAtlasIdeElements.BeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
begin
  Inc(FRound);
end;

procedure TAtlasIdeElements.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
begin
  if (Context = nil) or (FHits.Count = 0) then
  begin
    Exit;
  end;
  try
    DropOld(KeyOf(Context.FileName, Context.LogicalLineNum - 1));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hide, E);
  end;
end;

procedure TAtlasIdeElements.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
  mTargets, mOverlays: TArray<TAtlasHideTarget>;
  mTarget: TAtlasHideTarget;
begin
  try
    FPendingWnd := 0;
    if Button <> mbRight then
    begin
      FClickTargets := nil;
      Exit;
    end;
    mView := nil;
    if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
    begin
      mView := mEditors.TopView;
    end;
    if (mView = nil) or (mView.Buffer = nil) then
    begin
      Exit;
    end;
    mTargets := HitsAt(mView.Buffer.FileName, mView.TopRow, X, Y);
    FClickTargets := mTargets;
    FClickFile := mView.Buffer.FileName;
    FClickAt := TThread.GetTickCount64;
    // Nur auf überlagerten Elementen ersetzt das eigene Menü das der IDE; im Text bleibt es beim Kontextmenü.
    mOverlays := nil;
    for mTarget in mTargets do
    begin
      if TAtlasDrawnElements.Info(mTarget.Element).Overlay then
      begin
        mOverlays := mOverlays + [mTarget];
      end;
    end;
    if (Length(mOverlays) > 0) and Assigned(FOnOverlayMenu) and (Editor <> nil) and Editor.HandleAllocated then
    begin
      FPendingWnd := Editor.Handle;
      FPendingAt := TThread.GetTickCount64;
      FPendingTargets := mOverlays;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hide, E);
  end;
end;

procedure TAtlasIdeElements.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  mTargets: TArray<TAtlasHideTarget>;
  mWhere: TPoint;
begin
  if (FPendingWnd = 0) or (Msg.hwnd <> FPendingWnd) then
  begin
    Exit;
  end;
  try
    if Msg.message = WM_RBUTTONUP then
    begin
      FPendingWnd := 0;
      if TThread.GetTickCount64 - FPendingAt > cRightUpMs then
      begin
        Exit;
      end;
      // Loslassen schlucken: ohne es öffnet die IDE ihr Kontextmenü nicht.
      Handled := True;
      if GetCapture = Msg.hwnd then
      begin
        ReleaseCapture;
      end;
      mTargets := FPendingTargets;
      FPendingTargets := nil;
      mWhere := Mouse.CursorPos;
      TAtlasMainThread.ForceQueue(TAtlasFeature.Hide,
        procedure
        begin
          if (FInstance <> nil) and Assigned(FOnOverlayMenu) then
          begin
            FOnOverlayMenu(mTargets, mWhere);
          end;
        end);
    end
    else if Msg.message = WM_LBUTTONDOWN then
    begin
      FPendingWnd := 0;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hide, E);
  end;
end;

procedure TAtlasIdeElements.DropOld(const AKey: string);
var
  mHits, mKept: TArray<TAtlasElementHit>;
  mHit: TAtlasElementHit;
begin
  if not FHits.TryGetValue(AKey, mHits) then
  begin
    Exit;
  end;
  mKept := nil;
  for mHit in mHits do
  begin
    if mHit.Round = FRound then
    begin
      mKept := mKept + [mHit];
    end;
  end;
  if Length(mKept) = 0 then
  begin
    FHits.Remove(AKey);
  end
  else if Length(mKept) <> Length(mHits) then
  begin
    FHits[AKey] := mKept;
  end;
end;

function TAtlasIdeElements.HitsAt(const AFileName: string; ATopRow, AX, AY: Integer): TArray<TAtlasHideTarget>;
var
  mPair: TPair<string, TArray<TAtlasElementHit>>;
  mHit: TAtlasElementHit;
  mShifted: TRect;
begin
  Result := nil;
  for mPair in FHits do
  begin
    for mHit in mPair.Value do
    begin
      if not SameFile(mHit.Target.FileName, AFileName) then
      begin
        Break;
      end;
      mShifted := mHit.Rect;
      // Gescrollt, ohne dass die Zeile neu gezeichnet wurde: um die Zeilen verschieben.
      if (mHit.TopRow <> ATopRow) and (mHit.LineHeight > 0) then
      begin
        mShifted.Offset(0, (mHit.TopRow - ATopRow) * mHit.LineHeight);
      end;
      if PtInRect(mShifted, Point(AX, AY)) then
      begin
        Result := Result + [mHit.Target];
      end;
    end;
  end;
end;

class procedure TAtlasIdeElements.Start(const ATeamFile: TAtlasElementsTeamFile);
begin
  FTeamFile := ATeamFile;
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeElements.Create;
  end;
end;

class procedure TAtlasIdeElements.Stop;
begin
  FreeAndNil(FInstance);
  FOnOverlayMenu := nil;
  FTeamFile := Default(TAtlasElementsTeamFile);
end;

class procedure TAtlasIdeElements.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
var
  mKey: string;
  mHits: TArray<TAtlasElementHit>;
  mHit: TAtlasElementHit;
  mIndex: Integer;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mKey := KeyOf(ATarget.FileName, ATarget.Line);
  FInstance.DropOld(mKey);
  if not FInstance.FHits.TryGetValue(mKey, mHits) then
  begin
    if FInstance.FHits.Count >= cMaxLines then
    begin
      FInstance.FHits.Clear;
    end;
    mHits := nil;
  end;
  // Dasselbe Element mehrmals in einer Zeile (Läufe, mehrere Befunde): Rechtecke zusammenfassen.
  for mIndex := 0 to High(mHits) do
  begin
    if (mHits[mIndex].Target.Element = ATarget.Element) and (mHits[mIndex].Target.RuleId = ATarget.RuleId) then
    begin
      mHits[mIndex].Rect.Union(ARect);
      FInstance.FHits.AddOrSetValue(mKey, mHits);
      Exit;
    end;
  end;
  mHit.Target := ATarget;
  mHit.Rect := ARect;
  mHit.TopRow := ATopRow;
  mHit.LineHeight := ALineHeight;
  mHit.Round := FInstance.FRound;
  FInstance.FHits.AddOrSetValue(mKey, mHits + [mHit]);
end;

class function TAtlasIdeElements.Target(AElement: TAtlasDrawnElement; const AFileName: string; ALine: Integer;
  const AAnchor: string): TAtlasHideTarget;
begin
  Result := TAtlasHideTarget.Create(AElement, AFileName, ALine, AAnchor);
end;

class function TAtlasIdeElements.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
var
  mPlaces: TAtlasHiddenIndex;
begin
  if FInstance = nil then
  begin
    Exit(False);
  end;
  mPlaces := FInstance.Index;
  Result := not mPlaces.IsEmpty and mPlaces.Hidden(TAtlasDrawnElements.SettingKey(AElement), AFileName,
    TAtlasDrawnElements.Anchor(AAnchor));
end;

class function TAtlasIdeElements.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
var
  mPlaces: TAtlasHiddenIndex;
begin
  if FInstance = nil then
  begin
    Exit(False);
  end;
  mPlaces := FInstance.Index;
  Result := not mPlaces.IsEmpty and mPlaces.FileHidden(TAtlasDrawnElements.SettingKey(AElement), AFileName);
end;

class function TAtlasIdeElements.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
var
  mHits: TArray<TAtlasElementHit>;
  mHit: TAtlasElementHit;
begin
  Result := nil;
  if (FInstance = nil) or not FInstance.FHits.TryGetValue(KeyOf(AFileName, ALine), mHits) then
  begin
    Exit;
  end;
  for mHit in mHits do
  begin
    Result := Result + [mHit.Target];
  end;
end;

class function TAtlasIdeElements.At(const AFileName: string; ATopRow, AX, AY: Integer): TArray<TAtlasHideTarget>;
begin
  if FInstance = nil then
  begin
    Exit(nil);
  end;
  Result := FInstance.HitsAt(AFileName, ATopRow, AX, AY);
end;

class function TAtlasIdeElements.TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  ATargets := nil;
  Result := False;
  if FInstance = nil then
  begin
    Exit;
  end;
  Result := (Length(FInstance.FClickTargets) > 0) and SameFile(FInstance.FClickFile, AFileName) and
    (TThread.GetTickCount64 - FInstance.FClickAt <= cClickMs);
  if Result then
  begin
    ATargets := FInstance.FClickTargets;
  end;
  FInstance.FClickTargets := nil;
  FInstance.FClickFile := '';
end;

class procedure TAtlasIdeElements.Reset;
var
  mServices: INTACodeEditorServices;
begin
  if FInstance <> nil then
  begin
    FInstance.FHits.Clear;
    // .atlas wurde eben geschrieben: beim nächsten Zeichnen neu lesen.
    FInstance.FHiddenVersion := -1;
  end;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    TAtlasIdeEditorRefresh.InvalidateTop(mServices);
  end;
end;

end.
