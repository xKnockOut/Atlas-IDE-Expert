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
/// - Minimap der IDE: Hinweis „Zwei Minimaps sichtbar“ über
///   Atlas.IDE.Editor.Overview.Hosting.MinimapNotice.
/// - Anlegen je Editorfenster, Wächter, Freigabe nach der Sperre durch die
///   IDE und Abbau übernimmt TAtlasEditorBarHost (#1248).
/// editor.minimap oder experimental.enabled aus: alle Streifen weg, kein
/// Zeichen-Ereignis. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Minimap;

interface

uses
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan;

type
  TAtlasIdeMinimap = class
  private class var
    FState: TObject;
    /// <summary>Rechnung für jeden neu angelegten Zustand.</summary>
    FPlan: IAtlasMinimapPlan;
    /// <summary>Streifen nach den Einstellungen anlegen, anpassen oder entfernen.</summary>
    class procedure Refresh; static;
  public
    /// <summary>Meldet die Minimap an, wenn sie eingeschaltet ist; APlan rechnet aus Quelltext und
    /// Gliederung.</summary>
    class procedure Install(const APlan: IAtlasMinimapPlan); static;
    /// <summary>Meldet die Minimap ab und entfernt ihre Streifen.</summary>
    class procedure Uninstall; static;
    /// <summary>Geänderte Einstellungen auf die Streifen anwenden. Legt sie auch ohne Install an (minimaler
    /// abgesicherter Start), dann rechnet APlan.</summary>
    class procedure ApplySettings(const APlan: IAtlasMinimapPlan); static;
    /// <summary>Thema der IDE geändert: Streifen neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Minimap an: editor.minimap (wirksam nur mit experimental.enabled) und Sicherung.</summary>
    class function Active: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.IDE.Editor.Overview.Hosting.MinimapModel,
  Atlas.IDE.Editor.Overview.Hosting.MinimapView,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Editor.Overview.Hosting.Marks,
  Atlas.IDE.Editor.Overview.Hosting.MinimapFolds,
  Atlas.IDE.Editor.Overview.Hosting.MinimapNotice,
  Atlas.IDE.Editor.Overview.Hosting.Settings;

const
  cTickMs = 100;
  /// <summary>Tipp-Pause, bevor der Text neu zerlegt wird.</summary>
  cQuietMs = 300;

type
  /// <summary>Treffer des markierten Texts.</summary>
  TMinimapTerm = record
    Text: string;
    /// <summary>Stand des Inhalts, in dem Lines gesucht wurde; 0: neu suchen.</summary>
    Version: Cardinal;
    Lines: TArray<Integer>;
  end;

  TMinimapState = class
  private
    FPlan: IAtlasMinimapPlan;
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    FFolds: TAtlasIdeMinimapFolds;
    FOptions: TAtlasMinimapOptions;
    FColorsSet: Boolean;
    // Inhalt der Ansicht vorn.
    FFileName: string;
    FVersion: Cardinal;
    FChangedAt: UInt64;
    FAppliedVersion: Cardinal;
    /// <summary>Für die Datei liegt schon ein zerlegter Stand vor.</summary>
    FHasContent: Boolean;
    FLines: TArray<string>;
    FRuns: TAtlasMinimapLines;
    FTabWidth: Integer;
    FWorker: TThread;
    FWorking: Boolean;
    FRequest: Integer;
    FStamp: Cardinal;
    /// <summary>Streifen, der den Inhalt zuletzt bekam (Fensterwechsel).</summary>
    FContentView: TAtlasMinimapView;
    FTerm: TMinimapTerm;
    // Hinweis bei sichtbarer IDE-Minimap.
    FNotice: TAtlasIdeMinimapNotice;
    procedure Tick(Sender: TObject);
    function ActiveMinimap: TAtlasMinimapView;
    function CreateView: TAtlasMinimapView;
    procedure Place(AView: TAtlasMinimapView; AParent: TWinControl);
    procedure Update;
    procedure UpdateContent(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
    procedure StartWorker(const AText: string; AVersion: Cardinal; AMaxColumn, ATabWidth: Integer);
    procedure Accept(ARequest: Integer; const AFileName: string; AVersion: Cardinal; const ALines: TArray<string>;
      const ARuns: TAtlasMinimapLines);
    procedure UpdateMarks(const AView: IOTAEditView; AMinimap: TAtlasMinimapView; ALineCount: Integer);
    procedure Scroll(AMinimap: TAtlasMinimapView; ATopLine: Integer);
    procedure Jump(AMinimap: TAtlasMinimapView; ALine: Integer);
    procedure UpdateOutline(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
    procedure HideIdeMinimap;
  public
    constructor Create(const APlan: IAtlasMinimapPlan);
    destructor Destroy; override;
    procedure Removed(AView: TControl);
    procedure ApplySettings;
    procedure ApplyTheme;
  end;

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

/// <summary>Atlas-Minimap ausschalten (Knopf im Hinweis).</summary>
procedure TurnOff;
var
  mSettings: TAtlasOverviewValues;
begin
  mSettings := TAtlasOverviewSettings.Stored;
  mSettings.Minimap := False;
  TAtlasOverviewSettings.Update(mSettings);
  // Nach dem laufenden Ereignis: der Zustand gibt sich dabei selbst frei.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap,
    procedure
    begin
      TAtlasIdeMinimap.Refresh;
    end);
end;

/// <summary>Knöpfe des Hinweises; sie wirken nur, solange die Minimap läuft.</summary>
function HideIdeAction: TProc;
begin
  Result :=
    procedure
    begin
      if TAtlasIdeMinimap.FState <> nil then
      begin
        TMinimapState(TAtlasIdeMinimap.FState).HideIdeMinimap;
      end;
    end;
end;

function TurnOffAction: TProc;
begin
  Result :=
    procedure
    begin
      if TAtlasIdeMinimap.FState <> nil then
      begin
        TurnOff;
      end;
    end;
end;

{ TMinimapState }

constructor TMinimapState.Create(const APlan: IAtlasMinimapPlan);
const
  cDefaultTabWidth = 4;
begin
  inherited Create;
  FPlan := APlan;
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
  FNotice := TAtlasIdeMinimapNotice.Create(HideIdeAction(), TurnOffAction());
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TMinimapState.Destroy;
begin
  FTimer.Free;
  // Erst abmelden, dann freigeben (#493).
  FreeAndNil(FFolds);
  // Ein laufender Zerleger meldet sich über die Warteschlange; Inc verwirft sein Ergebnis.
  Inc(FRequest);
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FreeAndNil(FNotice);
  FHost.Free;
  inherited Destroy;
end;

procedure TMinimapState.Tick(Sender: TObject);
begin
  // Schnellschalter, Hauptschalter und Sicherung wirken ohne eigenes Ereignis.
  if not TAtlasIdeMinimap.Active then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap,
      procedure
      begin
        TAtlasIdeMinimap.Refresh;
      end);
    FTimer.Enabled := False;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Minimap,
    procedure
    begin
      Update;
    end);
end;

function TMinimapState.ActiveMinimap: TAtlasMinimapView;
begin
  Result := TAtlasMinimapView(FHost.ActiveBar);
end;

/// <summary>Eigene Methode: Jeder Streifen braucht seine eigene gefangene Variable.</summary>
function TMinimapState.CreateView: TAtlasMinimapView;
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

procedure TMinimapState.Place(AView: TAtlasMinimapView; AParent: TWinControl);
begin
  if AView.Parent = AParent then
  begin
    Exit;
  end;
  AView.Parent := AParent;
  PlaceView(AView, FOptions.Side);
end;

procedure TMinimapState.Update;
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
    mMinimap.SetContent(FLines, FRuns, FTabWidth);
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

procedure TMinimapState.UpdateContent(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
var
  mSnapshot: TAtlasEditorSnapshot;
  mFirst: Boolean;
begin
  mSnapshot := TAtlasEditorSnapshots.Get(AView);
  mFirst := not TPathKeys.Same(mSnapshot.FileName, FFileName);
  if mFirst then
  begin
    FFileName := mSnapshot.FileName;
    FHasContent := False;
    FVersion := mSnapshot.Version;
    FLines := nil;
    FRuns := nil;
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
  if not FWorking and (not FHasContent or ((FAppliedVersion <> FVersion) and
    (TThread.GetTickCount64 - FChangedAt >= cQuietMs))) then
  begin
    FTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
    StartWorker(mSnapshot.Text, FVersion, FOptions.MaxColumn, FTabWidth);
  end;
end;

procedure TMinimapState.StartWorker(const AText: string; AVersion: Cardinal; AMaxColumn, ATabWidth: Integer);
var
  mRequest: Integer;
  mFileName: string;
  mPlan: IAtlasMinimapPlan;
begin
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  Inc(FRequest);
  mRequest := FRequest;
  mFileName := FFileName;
  mPlan := FPlan;
  FWorking := True;
  FWorker := TThread.CreateAnonymousThread(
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
          if TAtlasIdeMinimap.FState <> nil then
          begin
            TAtlasGuard.Run(TAtlasFeature.Minimap,
              procedure
              begin
                if TAtlasIdeMinimap.FState <> nil then
                begin
                  TMinimapState(TAtlasIdeMinimap.FState).Accept(mRequest, mFileName, AVersion, Lines, Runs);
                end;
              end);
          end;
        end);
    end);
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
end;

procedure TMinimapState.Accept(ARequest: Integer; const AFileName: string; AVersion: Cardinal;
  const ALines: TArray<string>; const ARuns: TAtlasMinimapLines);
var
  mMinimap: TAtlasMinimapView;
begin
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  FWorking := False;
  if not TPathKeys.Same(AFileName, FFileName) then
  begin
    Exit;
  end;
  FLines := ALines;
  FRuns := ARuns;
  FAppliedVersion := AVersion;
  FHasContent := True;
  // Neue Treffer zum neuen Text.
  FTerm.Version := 0;
  mMinimap := ActiveMinimap;
  if mMinimap <> nil then
  begin
    mMinimap.SetContent(FLines, FRuns, FTabWidth);
    FContentView := mMinimap;
  end;
end;

procedure TMinimapState.UpdateMarks(const AView: IOTAEditView; AMinimap: TAtlasMinimapView; ALineCount: Integer);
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
  else if (mTerm <> FTerm.Text) or (FTerm.Version <> FAppliedVersion) then
  begin
    FTerm.Lines := TAtlasOverview.Occurrences(FLines, mTerm);
  end;
  FTerm.Text := mTerm;
  FTerm.Version := FAppliedVersion;
  AMinimap.SetMarks(TAtlasIdeOverviewMarks.Collect(AView, ALineCount, TAtlasMinimap.MarkerKinds, FTerm.Text,
    FTerm.Lines));
end;

procedure TMinimapState.Scroll(AMinimap: TAtlasMinimapView; ATopLine: Integer);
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

procedure TMinimapState.Jump(AMinimap: TAtlasMinimapView; ALine: Integer);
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
procedure TMinimapState.UpdateOutline(const AView: IOTAEditView; AMinimap: TAtlasMinimapView);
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

procedure TMinimapState.HideIdeMinimap;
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

procedure TMinimapState.Removed(AView: TControl);
begin
  if FContentView = AView then
  begin
    FContentView := nil;
  end;
end;

procedure TMinimapState.ApplySettings;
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
    FHasContent := False;
  end;
  FOptions := mOptions;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasMinimapView(ABar).SetOptions(FOptions);
      PlaceView(TAtlasMinimapView(ABar), FOptions.Side);
    end);
end;

procedure TMinimapState.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasMinimapView(ABar).SetColors(TAtlasIdeStyle.Colors);
    end);
end;

{ TAtlasIdeMinimap }

class procedure TAtlasIdeMinimap.Install(const APlan: IAtlasMinimapPlan);
begin
  FreeAndNil(FState);
  FPlan := APlan;
  if Active then
  begin
    FState := TMinimapState.Create(FPlan);
  end;
end;

class procedure TAtlasIdeMinimap.Uninstall;
begin
  FreeAndNil(FState);
  FPlan := nil;
end;

class procedure TAtlasIdeMinimap.ApplySettings(const APlan: IAtlasMinimapPlan);
begin
  FPlan := APlan;
  Refresh;
end;

class procedure TAtlasIdeMinimap.Refresh;
begin
  // Aus: alle Streifen weg, der Editor bekommt seine Breite zurück.
  if not Active then
  begin
    FreeAndNil(FState);
    Exit;
  end;
  if FState = nil then
  begin
    FState := TMinimapState.Create(FPlan);
  end
  else
  begin
    TMinimapState(FState).ApplySettings;
  end;
end;

class procedure TAtlasIdeMinimap.ThemeChanged;
begin
  if FState <> nil then
  begin
    TMinimapState(FState).ApplyTheme;
  end;
end;

class function TAtlasIdeMinimap.Active: Boolean;
begin
  Result := TAtlasOverviewSettings.Current.Minimap and not TAtlasGuard.Disabled(TAtlasFeature.Minimap);
end;

end.
