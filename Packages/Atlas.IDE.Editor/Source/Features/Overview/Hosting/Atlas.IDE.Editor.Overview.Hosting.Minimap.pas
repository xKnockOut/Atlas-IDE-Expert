/// <summary>Minimap neben der Scrollleiste in der IDE: je Editorfenster ein Streifen mit der verkleinerten
/// Datei.</summary>
/// <remarks>
/// Minimap neben der Scrollleiste (#873, experimentell) in der IDE:
/// - Jedes Editorfenster bekommt neben dem Editor einen Streifen
///   (TAtlasMinimapView, alRight bzw. alLeft nach editor.minimap.side im
///   Eltern-Steuerelement des Editors „Editor“), wie die Übersichtsleiste
///   (#519); beide können nebeneinander stehen.
/// - Ein Zeitgeber (100 ms) führt die Ansicht vorn nach: sichtbarer Bereich
///   und Cursor sofort; den Text aus TAtlasEditorSnapshots (liest den Puffer
///   nur nach Änderungen) erst nach einer Tipp-Pause, zerlegt in Balken im
///   Hintergrund (IAtlasMinimapPlan.Runs), das Ergebnis über TAtlasMainThread.
///   Der Streifen zeichnet danach nur geänderte Zeilen neu.
/// - Gliederung (Überschriften, Routine am Cursor) aus TAtlasIdeOutlineCache
///   (gemeinsam mit Gliederung, Brotkrumen und mitlaufendem Kopf), Marken über
///   TAtlasIdeOverviewMarks.Collect (Befunde, Treffer des markierten Texts,
///   Änderungen).
/// - Faltung: Atlas.IDE.Editor.Overview.Hosting.MinimapFolds (aus den gemalten Zeilen).
/// - Ziehen setzt die oberste Zeile (SetTopLeft), ein Klick springt
///   (TAtlasIdeNavigation) oder scrollt nur (editor.minimap.clickJumps).
/// - Das Objekt lebt nur, solange die Minimap eingeschaltet ist; anlegen und freigeben
///   nach den Einstellungen übernimmt die Composition des Features (TAtlasMinimapHooks.Refresh).
/// - Minimap der IDE: Hinweis „Zwei Minimaps sichtbar“ über
///   Atlas.IDE.Editor.Overview.Hosting.MinimapNotice.
/// - Anlegen je Editorfenster, Wächter, Freigabe nach der Sperre durch die
///   IDE und Abbau übernimmt TAtlasEditorBarHost (#1248).
/// editor.minimap oder experimental.enabled aus: alle Streifen weg, kein
/// Zeichen-Ereignis. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Minimap;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Hosting.Marks,
  Atlas.IDE.Editor.Overview.Hosting.MinimapFolds,
  Atlas.IDE.Editor.Overview.Hosting.MinimapModel,
  Atlas.IDE.Editor.Overview.Hosting.MinimapNotice,
  Atlas.IDE.Editor.Overview.Hosting.MinimapView;

type
  /// <summary>Was die Minimap vom Besitzer braucht. Die Aufrufe können später als die Minimap kommen (Warteschlange,
  /// gesammelter Hinweis); der Besitzer prüft selbst, ob sie noch läuft.</summary>
  TAtlasMinimapHooks = record
    /// <summary>Minimap nach den Einstellungen anpassen oder freigeben.</summary>
    Refresh: TThreadProcedure;
    /// <summary>Knopf „Minimap der IDE ausblenden“ des Hinweises.</summary>
    HideIde: TProc;
    /// <summary>Knopf „Atlas-Minimap ausschalten“ des Hinweises.</summary>
    TurnOff: TProc;
  end;

  /// <summary>Die Minimap, solange sie eingeschaltet ist: hält die Streifen aller Editorfenster und führt sie nach.
  /// Beim Freigeben verschwinden die Streifen, der Editor bekommt seine Breite zurück.</summary>
  TAtlasIdeMinimap = class
  private type
    /// <summary>Treffer des markierten Texts.</summary>
    TTerm = record
      Text: string;
      /// <summary>Stand des Inhalts, in dem Lines gesucht wurde; 0: neu suchen.</summary>
      Version: Cardinal;
      Lines: TArray<Integer>;
    end;
    /// <summary>Zuletzt zerlegter Stand der Datei vorn.</summary>
    TContent = record
      /// <summary>Für die Datei liegt schon ein zerlegter Stand vor.</summary>
      Known: Boolean;
      Version: Cardinal;
      Lines: TArray<string>;
      Runs: TAtlasMinimapLines;
    end;
    /// <summary>Zerleger im Hintergrund.</summary>
    TWorker = record
      Thread: TThread;
      Busy: Boolean;
      /// <summary>Laufende Nummer; ein Ergebnis mit älterer verfällt.</summary>
      Request: Integer;
    end;
  private
    FPlan: IAtlasMinimapPlan;
    FMarks: TAtlasIdeOverviewMarks;
    FHooks: TAtlasMinimapHooks;
    /// <summary>Gilt, solange das Objekt lebt; ein noch eingereihtes Ergebnis des Zerlegers prüft es.</summary>
    FAlive: IAtlasRequestAlive;
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    FFolds: TAtlasIdeMinimapFolds;
    FOptions: TAtlasMinimapOptions;
    FColorsSet: Boolean;
    // Ansicht vorn.
    FFileName: string;
    FVersion: Cardinal;
    FChangedAt: UInt64;
    FContent: TContent;
    FTabWidth: Integer;
    FWorker: TWorker;
    FStamp: Cardinal;
    /// <summary>Streifen, der den Inhalt zuletzt bekam (Fensterwechsel).</summary>
    FContentView: TAtlasMinimapView;
    FTerm: TTerm;
    // Hinweis bei sichtbarer IDE-Minimap.
    FNotice: TAtlasIdeMinimapNotice;
    /// <summary>Takt des Zeitgebers: führt Update in der Sicherung aus; ausgeschaltet bittet er den Besitzer, sie
    /// freizugeben.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Streifen des Editorfensters vorn; nil ohne.</summary>
    function ActiveMinimap: TAtlasMinimapView;
    /// <summary>Neuer Streifen mit Einstellungen, Farben und Rückrufen; er gehört dem Aufrufer.</summary>
    function CreateView: TAtlasMinimapView;
    /// <summary>Streifen AView in das Editorfenster AParent hängen, an der eingestellten Seite.</summary>
    procedure Place(AView: TAtlasMinimapView; AParent: TWinControl);
    /// <summary>Streifen vorn auf den Stand des Editors bringen: Inhalt, Faltungen, Ausschnitt, Gliederung und
    /// Marken.</summary>
    procedure Update;
    /// <summary>Text von AView übernehmen und zerlegen lassen: eine neue Datei sofort, Änderungen nach der
    /// Tipp-Pause.</summary>
    procedure UpdateContent(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
    /// <summary>AText im Hintergrund zerlegen; das Ergebnis kommt mit Accept zurück.</summary>
    procedure StartWorker(const AText: string; AVersion: Cardinal; AMaxColumn, ATabWidth: Integer);
    /// <summary>Ergebnis des Zerlegers übernehmen; verfällt, wenn ARequest veraltet oder eine andere Datei vorn
    /// ist.</summary>
    procedure Accept(ARequest: Integer; const AFileName: string; AVersion: Cardinal; const ALines: TArray<string>;
      const ARuns: TAtlasMinimapLines);
    /// <summary>Marken und Treffer des markierten Texts von AView in den Streifen AMinimap.</summary>
    procedure UpdateMarks(const AView: IOTAEditView; AMinimap: TAtlasMinimapView; ALineCount: Integer);
    /// <summary>Editor auf die oberste Zeile ATopLine (0-basiert) rollen, wenn AMinimap vorn ist.</summary>
    procedure Scroll(AMinimap: TAtlasMinimapView; ATopLine: Integer);
    /// <summary>Zur Zeile ALine (0-basiert) springen, wenn AMinimap vorn ist.</summary>
    procedure Jump(AMinimap: TAtlasMinimapView; ALine: Integer);
    /// <summary>Gliederung von AView in den Streifen AMinimap, nur bei neuem Stand und wenn er sie zeigt.</summary>
    procedure UpdateOutline(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
    /// <summary>Die IDE hat den Streifen AView freigegeben.</summary>
    procedure Removed(AView: TControl);
  public
    /// <summary>Legt Streifen und Takt an. APlan rechnet aus Quelltext und Gliederung, AMarks sammelt die Marken und
    /// gehört dem Aufrufer.</summary>
    constructor Create(const APlan: IAtlasMinimapPlan; AMarks: TAtlasIdeOverviewMarks;
      const AHooks: TAtlasMinimapHooks);
    /// <summary>Wartet einen laufenden Zerleger ab und verwirft sein Ergebnis.</summary>
    destructor Destroy; override;
    /// <summary>Soll die Minimap laufen: editor.minimap (wirksam nur mit experimental.enabled) und Sicherung.
    /// </summary>
    class function Active: Boolean; static;
    /// <summary>Geänderte Einstellungen auf die Streifen anwenden.</summary>
    procedure ApplySettings;
    /// <summary>Thema der IDE geändert: Streifen neu einfärben.</summary>
    procedure ApplyTheme;
    /// <summary>Minimap der IDE für diese Sitzung ausblenden (Knopf im Hinweis).</summary>
    procedure HideIdeMinimap;
    /// <summary>Atlas-Minimap in den Einstellungen ausschalten (Knopf im Hinweis); der Besitzer gibt sie danach
    /// frei.</summary>
    procedure TurnOff;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Math,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Editor.Overview.Hosting.Settings;

const
  cTickMs = 100;
  /// <summary>Tipp-Pause, bevor der Text neu zerlegt wird.</summary>
  cQuietMs = 300;

function CurrentOptions: TAtlasMinimapOptions;
begin
  Result := TAtlasMinimap.Options(TAtlasEditorSettings.Current);
end;

/// <summary>Minimap an den Rand ASide ihres Eltern-Steuerelements.</summary>
procedure PlaceView(AView: TAtlasMinimapView; ASide: TAtlasMinimapSide);
var
  mParent: TWinControl;
begin
  mParent := AView.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  // Zuerst ganz an den Rand, dann ausrichten: so steht die Minimap außen.
  AView.Align := alNone;
  if ASide = TAtlasMinimapSide.Left then
  begin
    AView.Left := -AView.Width;
    AView.Align := alLeft;
  end
  else
  begin
    AView.Left := mParent.ClientWidth;
    AView.Align := alRight;
  end;
end;

{ TAtlasIdeMinimap }

constructor TAtlasIdeMinimap.Create(const APlan: IAtlasMinimapPlan; AMarks: TAtlasIdeOverviewMarks;
  const AHooks: TAtlasMinimapHooks);
const
  cDefaultTabWidth = 4;
begin
  inherited Create;
  FPlan := APlan;
  FMarks := AMarks;
  FHooks := AHooks;
  FAlive := TAtlasRequestAlive.Create;
  FTabWidth := cDefaultTabWidth;
  FHost := TAtlasEditorBarHost.Create('Minimap', TAtlasFeature.Minimap,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateView;
    end,
    procedure(ABar: TControl; AEditorParent: TWinControl)
    begin
      Place(TAtlasMinimapView(ABar), AEditorParent);
    end);
  FHost.OnRemoved :=
    procedure(ABar: TControl)
    begin
      Removed(ABar);
    end;
  FOptions := CurrentOptions;
  FFolds := TAtlasIdeMinimapFolds.Create;
  FNotice := TAtlasIdeMinimapNotice.Create(FHooks.HideIde, FHooks.TurnOff);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeMinimap.Destroy;
begin
  // Ein laufender Zerleger meldet sich über die Warteschlange, auch schon während WaitFor; ab hier verfällt es.
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FreeAndNil(FTimer);
  // Erst abmelden, dann freigeben (#493).
  FreeAndNil(FFolds);
  if FWorker.Thread <> nil then
  begin
    FWorker.Thread.WaitFor;
    FreeAndNil(FWorker.Thread);
  end;
  FreeAndNil(FNotice);
  FreeAndNil(FHost);
  inherited Destroy;
end;

procedure TAtlasIdeMinimap.Tick(Sender: TObject);
begin
  // Schnellschalter, Hauptschalter und Sicherung wirken ohne eigenes Ereignis.
  if not Active then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap, FHooks.Refresh);
    FTimer.Enabled := False;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Minimap,
    procedure
    begin
      Update;
    end);
end;

function TAtlasIdeMinimap.ActiveMinimap: TAtlasMinimapView;
begin
  Result := TAtlasMinimapView(FHost.ActiveBar);
end;

/// <summary>Eigene Methode: Jeder Streifen braucht seine eigene gefangene Variable.</summary>
function TAtlasIdeMinimap.CreateView: TAtlasMinimapView;
var
  mView: TAtlasMinimapView;
begin
  mView := TAtlasMinimapView.Create(nil, FPlan);
  Result := mView;
  mView.SetOptions(FOptions);
  mView.SetColors(TAtlasIdeStyle.Colors);
  mView.OnScroll :=
    procedure(ATopLine: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.Minimap,
        procedure
        begin
          Scroll(mView, ATopLine);
        end);
    end;
  mView.OnJump :=
    procedure(ALine: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.Minimap,
        procedure
        begin
          Jump(mView, ALine);
        end);
    end;
end;

procedure TAtlasIdeMinimap.Place(AView: TAtlasMinimapView; AParent: TWinControl);
begin
  if AView.Parent = AParent then
  begin
    Exit;
  end;
  AView.Parent := AParent;
  PlaceView(AView, FOptions.Side);
end;

procedure TAtlasIdeMinimap.Update;
var
  mMinimap: TAtlasMinimapView;
  mView: IOTAEditView;
  mLineCount: Integer;
begin
  ApplySettings;
  FHost.Ensure;
  mMinimap := ActiveMinimap;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mMinimap = nil) or (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  if not FColorsSet then
  begin
    ApplyTheme;
    FColorsSet := True;
  end;
  mLineCount := mView.Buffer.GetLinesInBuffer;
  // Anderes Editorfenster vorn: Es übernimmt Inhalt und Gliederung.
  if mMinimap <> FContentView then
  begin
    mMinimap.SetContent(FContent.Lines, FContent.Runs, FTabWidth);
    FContentView := mMinimap;
    FStamp := 0;
  end;
  UpdateContent(mView, mMinimap);
  mMinimap.SetFolds(FFolds.Update(FFileName, mLineCount));
  if not mMinimap.SliderDragging then
  begin
    mMinimap.SetView(mView.TopRow - 1, mView.BottomRow - 1, mView.CursorPos.Line - 1);
  end;
  UpdateOutline(mView, mMinimap);
  UpdateMarks(mView, mMinimap, mLineCount);
  FNotice.Check(mMinimap);
end;

procedure TAtlasIdeMinimap.UpdateContent(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
var
  mSnapshot: TAtlasEditorSnapshot;
  mFirst: Boolean;
begin
  mSnapshot := TAtlasEditorSnapshots.Get(AView);
  mFirst := not TPathKeys.Same(mSnapshot.FileName, FFileName);
  if mFirst then
  begin
    FFileName := mSnapshot.FileName;
    FContent.Known := False;
    FVersion := mSnapshot.Version;
    FContent.Lines := nil;
    FContent.Runs := nil;
    FFolds.Reset;
    FTerm.Version := 0;
    FStamp := 0;
    AMinimap.SetFolds(nil);
    AMinimap.SetOutline(nil);
    AMinimap.SetMarks(nil);
    AMinimap.SetContent(nil, nil, FTabWidth);
    FContentView := AMinimap;
  end;
  if mSnapshot.Version <> FVersion then
  begin
    FVersion := mSnapshot.Version;
    FChangedAt := TThread.GetTickCount64;
  end;
  // Erster Stand sofort, Änderungen nach der Tipp-Pause; nie zwei Zerleger zugleich.
  if not FWorker.Busy and (not FContent.Known or ((FContent.Version <> FVersion) and
    (TThread.GetTickCount64 - FChangedAt >= cQuietMs))) then
  begin
    FTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
    StartWorker(mSnapshot.Text, FVersion, FOptions.MaxColumn, FTabWidth);
  end;
end;

procedure TAtlasIdeMinimap.StartWorker(const AText: string; AVersion: Cardinal; AMaxColumn, ATabWidth: Integer);
var
  mRequest: Integer;
  mFileName: string;
  mPlan: IAtlasMinimapPlan;
  mAlive: IAtlasRequestAlive;
begin
  if FWorker.Thread <> nil then
  begin
    FWorker.Thread.WaitFor;
    FreeAndNil(FWorker.Thread);
  end;
  Inc(FWorker.Request);
  mRequest := FWorker.Request;
  mAlive := FAlive;
  mFileName := FFileName;
  mPlan := FPlan;
  FWorker.Busy := True;
  FWorker.Thread := TThread.CreateAnonymousThread(
    procedure
    var
      Lines: TArray<string>;
      Runs: TAtlasMinimapLines;
    begin
      try
        Lines := TTextLines.SplitLines(AText);
        Runs := mPlan.Runs(Lines, AMaxColumn, ATabWidth);
      except
        on E: Exception do
        begin
          TAtlasGuard.Log('Minimap: Zeilen nicht berechnet: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
          Lines := nil;
          Runs := nil;
        end;
      end;
      // Atlas gehört der Eintrag: beim Entladen verworfen.
      TAtlasMainThread.Queue(TAtlasFeature.Minimap,
        procedure
        begin
          if mAlive.Alive then
          begin
            TAtlasGuard.Run(TAtlasFeature.Minimap,
              procedure
              begin
                if mAlive.Alive then
                begin
                  Accept(mRequest, mFileName, AVersion, Lines, Runs);
                end;
              end);
          end;
        end);
    end);
  FWorker.Thread.FreeOnTerminate := False;
  FWorker.Thread.Start;
end;

procedure TAtlasIdeMinimap.Accept(ARequest: Integer; const AFileName: string; AVersion: Cardinal;
  const ALines: TArray<string>; const ARuns: TAtlasMinimapLines);
var
  mMinimap: TAtlasMinimapView;
begin
  if ARequest <> FWorker.Request then
  begin
    Exit;
  end;
  FWorker.Busy := False;
  if not TPathKeys.Same(AFileName, FFileName) then
  begin
    Exit;
  end;
  FContent.Lines := ALines;
  FContent.Runs := ARuns;
  FContent.Version := AVersion;
  FContent.Known := True;
  // Neue Treffer zum neuen Text.
  FTerm.Version := 0;
  mMinimap := ActiveMinimap;
  if mMinimap <> nil then
  begin
    mMinimap.SetContent(FContent.Lines, FContent.Runs, FTabWidth);
    FContentView := mMinimap;
  end;
end;

procedure TAtlasIdeMinimap.UpdateMarks(const AView: IOTAEditView; AMinimap: TAtlasMinimapView; ALineCount: Integer);
var
  mBlock: IOTAEditBlock;
  mTerm: string;
begin
  if not FOptions.Markers then
  begin
    AMinimap.SetMarks(nil);
    Exit;
  end;
  mTerm := '';
  mBlock := AView.Block;
  if (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) and (mBlock.StartingRow = mBlock.EndingRow) then
  begin
    TAtlasOverview.SearchTerm(mBlock.Text, mTerm);
  end;
  if mTerm = '' then
  begin
    FTerm.Lines := nil;
  end
  else if (mTerm <> FTerm.Text) or (FTerm.Version <> FContent.Version) then
  begin
    FTerm.Lines := TAtlasOverview.Occurrences(FContent.Lines, mTerm);
  end;
  FTerm.Text := mTerm;
  FTerm.Version := FContent.Version;
  AMinimap.SetMarks(FMarks.Collect(AView, ALineCount, TAtlasMinimap.MarkerKinds, FTerm.Text,
    FTerm.Lines));
end;

procedure TAtlasIdeMinimap.Scroll(AMinimap: TAtlasMinimapView; ATopLine: Integer);
var
  mView: IOTAEditView;
  mRows: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (AMinimap <> ActiveMinimap) or (mView = nil) or (mView.Buffer = nil) or (ATopLine < 0) then
  begin
    Exit;
  end;
  mRows := mView.BottomRow - mView.TopRow;
  mView.SetTopLeft(ATopLine + 1, mView.LeftColumn);
  mView.Paint;
  // Sofort nachführen, damit das Ziehen flüssig bleibt.
  AMinimap.SetView(ATopLine, ATopLine + mRows, mView.CursorPos.Line - 1);
end;

procedure TAtlasIdeMinimap.Jump(AMinimap: TAtlasMinimapView; ALine: Integer);
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (AMinimap <> ActiveMinimap) or (mView = nil) or (mView.Buffer = nil) or (ALine < 0) then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(mView.Buffer.FileName, ALine, 0);
end;

/// <summary>Überschriften und Routine am Cursor aus der Gliederung, wenn sie neu ist.</summary>
procedure TAtlasIdeMinimap.UpdateOutline(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
var
  mSnapshot: TAtlasOutlineSnapshot;
begin
  if not FOptions.SectionHeaders and not FOptions.HighlightMethod then
  begin
    Exit;
  end;
  mSnapshot := TAtlasIdeOutlineCache.Refresh(AView);
  if (mSnapshot.Status = TAtlasOutlineStatus.Ready) and TPathKeys.Same(mSnapshot.FileName, FFileName) and
    (mSnapshot.Stamp <> FStamp) then
  begin
    FStamp := mSnapshot.Stamp;
    AMinimap.SetOutline(mSnapshot.Nodes);
  end;
end;

procedure TAtlasIdeMinimap.HideIdeMinimap;
begin
  // Für diese Sitzung; die Einstellung der IDE bleibt.
  FNotice.HideIde := True;
  FHost.ForEach(
    procedure(ABar: TControl)
    var
      mIde: TControl;
    begin
      mIde := TAtlasIdeMinimapNotice.IdeMinimap(ABar.Parent);
      if mIde <> nil then
      begin
        mIde.Visible := False;
      end;
    end);
end;

procedure TAtlasIdeMinimap.Removed(AView: TControl);
begin
  if FContentView = AView then
  begin
    FContentView := nil;
  end;
end;

procedure TAtlasIdeMinimap.ApplySettings;
var
  mOptions: TAtlasMinimapOptions;
begin
  mOptions := CurrentOptions;
  if mOptions.Same(FOptions) then
  begin
    Exit;
  end;
  // Andere höchste Spalte: neu zerlegen.
  if mOptions.MaxColumn <> FOptions.MaxColumn then
  begin
    FContent.Known := False;
  end;
  FOptions := mOptions;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasMinimapView(ABar).SetOptions(FOptions);
      PlaceView(TAtlasMinimapView(ABar), FOptions.Side);
    end);
end;

procedure TAtlasIdeMinimap.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasMinimapView(ABar).SetColors(TAtlasIdeStyle.Colors);
    end);
end;

procedure TAtlasIdeMinimap.TurnOff;
var
  mRefresh: TThreadProcedure;
  mSettings: TAtlasOverviewValues;
begin
  // Vor dem Speichern lesen: Das Anwenden der Einstellung kann dieses Objekt schon freigeben.
  mRefresh := FHooks.Refresh;
  mSettings := TAtlasOverviewSettings.Stored;
  mSettings.Minimap := False;
  TAtlasOverviewSettings.Update(mSettings);
  // Nach dem laufenden Ereignis: Der Besitzer gibt das Objekt dabei frei.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap, mRefresh);
end;

class function TAtlasIdeMinimap.Active: Boolean;
begin
  Result := TAtlasOverviewSettings.Current.Minimap and not TAtlasGuard.Disabled(TAtlasFeature.Minimap);
end;

end.
