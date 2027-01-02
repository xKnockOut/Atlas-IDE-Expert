/// <summary>Gegenstück neben dem Editor in der IDE: Leiste je Editorfenster ein- und ausschalten und dem Cursor
/// folgen.</summary>
/// <remarks>
/// Gegenstück neben dem Editor (#2564) in der IDE:
/// - Toggle (Befehl „Gegenstück neben dem Editor“, Palette, Kontextmenü,
///   keys.counterpartView) schaltet die Leiste für das vorderste
///   Editorfenster ein bzw. aus; jedes Fenster merkt sich das selbst, solange
///   es offen ist (eine Leiste je Fenster, angelegt auf Abruf über
///   TAtlasEditorBarHost.EnsureFor, ausgeschaltet mit Release).
/// - Die Leiste (TAtlasCounterpartBar) steht rechts neben bzw. unter dem
///   Editor (editor.counterpartView.position), editor.counterpartView.width
///   Prozent breit bzw. hoch, nur im Code-Editor (nicht im Designer).
/// - Ein Zeitgeber (100 ms, nur solange eine Leiste besteht) liest die
///   Routine am Cursor aus dem gemeinsamen Stand der Gliederung
///   (TAtlasIdeOutlineCache; Caret-Bewegung fragt nie den Server) und zeigt
///   nach der Entprellung (TAtlasCounterpartFollow) ihr Gegenstück. Tippen in
///   derselben Methode lässt die Ansicht stehen; nach einer Tipppause kommt
///   der neue Stand der Gliederung und mit ihm der neue Inhalt.
/// - Außerhalb einer Methode bleibt der letzte Inhalt grau stehen.
/// - Schrift wie der Editor (Editoroptionen), Zoom aus der Caret-Höhe.
/// - Doppelklick in der Leiste springt an die Stelle (TAtlasIdeNavigation).
/// - Das Objekt gehört der Kompositionswurzel; seine Freigabe entfernt alle Leisten.
/// - peek aus: alle Leisten weg. Sicherung TAtlasFeature.Peek.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.CounterpartBars;

interface

uses
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.IDE.Base.Peek.Hosting.Counterpart,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBar;

type
  TAtlasIdeCounterpart = class
  private
    FHost: TAtlasEditorBarHost;
    FTimer: TTimer;
    FFollow: TAtlasCounterpartFollow;
    /// <summary>Leiste, für die FFollow gilt; beim Wechsel des Fensters neu.</summary>
    FFollowed: TControl;
    /// <summary>Takt: führt die Leiste im aktiven Fenster nach; ohne Leisten ruht er.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Führt Schrift, Größe und Inhalt der Leiste im aktiven Fenster nach.</summary>
    procedure Update;
    /// <summary>Gegenstück zur Stelle ASpot in ABar zeigen, sobald die Entprellung es zulässt; ATabs ist die
    /// Tabweite des Puffers.</summary>
    procedure ShowSpot(ABar: TAtlasCounterpartBar; const ASpot: TAtlasCounterpartSpot;
      const ASnapshot: TAtlasOutlineSnapshot; ATabs: Integer);
    /// <summary>Neue Leiste mit Farben und Position.</summary>
    class function CreateBar: TAtlasCounterpartBar; static;
    /// <summary>Springt an APlace; ohne Datei nichts.</summary>
    class procedure Jump(const APlace: TAtlasPeekPlace); static;
    /// <summary>Die Leiste ABar geht: nicht mehr nachführen.</summary>
    procedure Removed(ABar: TControl);
  public
    /// <summary>Noch ohne Leiste; die legt Toggle je Editorfenster an.</summary>
    constructor Create;
    /// <summary>Entfernt alle Leisten.</summary>
    destructor Destroy; override;
    /// <summary>Gegenstück im vordersten Editorfenster ein- bzw. ausschalten; ohne peek nichts.</summary>
    procedure Toggle;
    /// <summary>Steht im vordersten Editorfenster eine Leiste?</summary>
    function Shown: Boolean;
    /// <summary>Übernimmt die Einstellungen in alle Leisten.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt die Farben des IDE-Themas in alle Leisten.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Style.Scaling,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Theme.Style;

const
  cTickMs = 100;
  cDefaultPpi = 96;
  /// <summary>Kleinste Breite bzw. Höhe der Leiste bei 96 dpi.</summary>
  cMinSize = 120;

/// <summary>Position aus editor.counterpartView.position.</summary>
function PositionSetting: TAtlasCounterpartPosition;
begin
  Result := TAtlasCounterpartPosition.Right;
  if SameText(TAtlasSettings.Current.CounterpartPosition, 'bottom') then
  begin
    Result := TAtlasCounterpartPosition.Bottom;
  end;
end;

/// <summary>Breite bzw. Höhe der Leiste nach editor.counterpartView.width.</summary>
function WantedSize(ABar: TAtlasCounterpartBar; AParent: TWinControl): Integer;
var
  mWhole: Integer;
begin
  mWhole := AParent.ClientWidth;
  if ABar.Position = TAtlasCounterpartPosition.Bottom then
  begin
    mWhole := AParent.ClientHeight;
  end;
  Result := Max(MulDiv(cMinSize, Max(ABar.CurrentPPI, cDefaultPpi), cDefaultPpi),
    mWhole * TAtlasSettings.Current.CounterpartWidth div 100);
end;

/// <summary>Leiste an den Rand ihres Eltern-Steuerelements, ganz außen.</summary>
procedure PlaceBar(ABar: TAtlasCounterpartBar; AParent: TWinControl);
begin
  if ABar.Parent <> AParent then
  begin
    ABar.Parent := AParent;
  end;
  ABar.Position := PositionSetting;
  ABar.Align := alNone;
  if ABar.Position = TAtlasCounterpartPosition.Bottom then
  begin
    ABar.Height := WantedSize(ABar, AParent);
    ABar.Top := AParent.ClientHeight;
    ABar.Align := alBottom;
  end
  else
  begin
    ABar.Width := WantedSize(ABar, AParent);
    ABar.Left := AParent.ClientWidth;
    ABar.Align := alRight;
  end;
end;

/// <summary>Breite bzw. Höhe nachführen, wenn sich der Editor in der Größe ändert.</summary>
procedure FollowSize(ABar: TAtlasCounterpartBar);
var
  mWanted: Integer;
begin
  if ABar.Parent = nil then
  begin
    Exit;
  end;
  mWanted := WantedSize(ABar, ABar.Parent);
  if (ABar.Position = TAtlasCounterpartPosition.Right) and (Abs(ABar.Width - mWanted) > 2) then
  begin
    ABar.Width := mWanted;
  end
  else if (ABar.Position = TAtlasCounterpartPosition.Bottom) and (Abs(ABar.Height - mWanted) > 2) then
  begin
    ABar.Height := mWanted;
  end;
end;

/// <summary>Codeschrift wie im Editor, Zoom aus der Caret-Höhe (ohne Caret bleibt der letzte Zoom).</summary>
procedure ApplyFont(ABar: TAtlasCounterpartBar);
var
  mEditor: IOTAEditorServices;
  mCaretWindow: HWND;
  mCaret: TRect;
  mPPI: Integer;
  mZoom: Double;
begin
  if not Supports(BorlandIDEServices, IOTAEditorServices, mEditor) or (mEditor.EditOptions = nil) then
  begin
    Exit;
  end;
  mPPI := Max(ABar.CurrentPPI, cDefaultPpi);
  if not TAtlasIdeCaret.TryFind(mCaretWindow, mCaret) then
  begin
    Exit;
  end;
  mZoom := TAtlasScaling.ZoomFromCaret(mCaret.Height, MulDiv(TAtlasIdeStyle.BaseTextHeight, mPPI, cDefaultPpi));
  ABar.SetCodeFont(mEditor.EditOptions.FontName, mEditor.EditOptions.FontSize, Round(mPPI * mZoom));
end;

{ TAtlasIdeCounterpart }

constructor TAtlasIdeCounterpart.Create;
begin
  inherited Create;
  FHost := TAtlasEditorBarHost.Create('Counterpart', TAtlasFeature.Peek,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end,
    procedure(ABar: TControl; AEditorParent: TWinControl)
    begin
      if ABar.Parent <> AEditorParent then
      begin
        PlaceBar(TAtlasCounterpartBar(ABar), AEditorParent);
      end;
    end);
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  FHost.OnRemoved :=
    procedure(ABar: TControl)
    begin
      Removed(ABar);
    end;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
end;

destructor TAtlasIdeCounterpart.Destroy;
begin
  FTimer.Free;
  FHost.Free;
  inherited Destroy;
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable.</summary>
class function TAtlasIdeCounterpart.CreateBar: TAtlasCounterpartBar;
var
  mBar: TAtlasCounterpartBar;
begin
  mBar := TAtlasCounterpartBar.Create(nil);
  Result := mBar;
  mBar.SetColors(TAtlasIdeStyle.Colors);
  mBar.Position := PositionSetting;
  mBar.OnJump :=
    procedure(APlace: TAtlasPeekPlace)
    begin
      TAtlasGuard.Run(TAtlasFeature.Peek,
        procedure
        begin
          Jump(APlace);
        end);
    end;
end;

procedure TAtlasIdeCounterpart.Removed(ABar: TControl);
begin
  if ABar = FFollowed then
  begin
    FFollowed := nil;
  end;
end;

class procedure TAtlasIdeCounterpart.Jump(const APlace: TAtlasPeekPlace);
begin
  if APlace.FileName <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(APlace.FileName, APlace.Line, APlace.Character);
  end;
end;

procedure TAtlasIdeCounterpart.Tick(Sender: TObject);
begin
  if FHost.Count = 0 then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Peek,
    procedure
    begin
      Update;
    end);
end;

procedure TAtlasIdeCounterpart.Update;
var
  mBar: TAtlasCounterpartBar;
  mView: IOTAEditView;
  mSnapshot: TAtlasOutlineSnapshot;
  mSpot: TAtlasCounterpartSpot;
  mCursor: TOTAEditPos;
  mTabs: Integer;
begin
  if not FHost.Guard then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if mView <> nil then
  begin
    FHost.Enable;
  end;
  mBar := TAtlasCounterpartBar(FHost.ActiveBar);
  if (mBar = nil) or (mView = nil) or (mView.Buffer = nil) or not FHost.Showing(mBar) then
  begin
    Exit;
  end;
  if mBar <> FFollowed then
  begin
    FFollow.Reset;
    FFollowed := mBar;
  end;
  ApplyFont(mBar);
  FollowSize(mBar);
  mSnapshot := TAtlasIdeOutlineCache.Refresh(mView);
  if mSnapshot.Status <> TAtlasOutlineStatus.Ready then
  begin
    Exit;
  end;
  // Die Gliederung zählt Zeichen, der Editor Spalten: Tabs davor umrechnen.
  mTabs := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  mCursor := mView.CursorPos;
  mSpot := TAtlasCounterpart.SpotAt(mSnapshot.Nodes, mCursor.Line - 1,
    TLspSession.ColumnToIndex(TAtlasEditorBuffer.LineText(mView, mCursor.Line), mCursor.Col, mTabs));
  if mSpot.Side = TAtlasCounterpartSide.None then
  begin
    mBar.Stale := True;
    Exit;
  end;
  ShowSpot(mBar, mSpot, mSnapshot, mTabs);
end;

procedure TAtlasIdeCounterpart.ShowSpot(ABar: TAtlasCounterpartBar; const ASpot: TAtlasCounterpartSpot;
  const ASnapshot: TAtlasOutlineSnapshot; ATabs: Integer);
var
  mKey: string;
begin
  // Neuer Stand der Gliederung (nach einer Tipppause) heißt neuer Inhalt, auch in derselben Methode.
  mKey := Format('%d|%s|%s', [ASnapshot.Stamp, ASnapshot.FileName, ASpot.Key]);
  if FFollow.Due(mKey, GetTickCount64) then
  begin
    ABar.SetContent(TAtlasCounterpart.Content(ASpot, ASnapshot.Nodes, ASnapshot.FileName,
      ASnapshot.Text.Split([#13#10, #10]), ATabs));
  end
  else if mKey = FFollow.Shown then
  begin
    ABar.Stale := False;
  end;
end;

procedure TAtlasIdeCounterpart.Toggle;
var
  mWindow: INTAEditWindow;
  mEditor: TWinControl;
  mBar: TControl;
begin
  if not TAtlasSettings.Current.Peek then
  begin
    Exit;
  end;
  mWindow := TAtlasIdeEditorWindows.TopWindow;
  mEditor := nil;
  if mWindow <> nil then
  begin
    mEditor := TAtlasIdeEditorWindows.EditorOf(mWindow);
  end;
  if (mEditor = nil) or (mEditor.Parent = nil) then
  begin
    Exit;
  end;
  mBar := FHost.BarOf(mEditor.Parent);
  if mBar <> nil then
  begin
    Removed(mBar);
    FHost.Release(mBar);
    Exit;
  end;
  if FHost.EnsureFor(mWindow) <> nil then
  begin
    FFollow.Reset;
    FTimer.Enabled := True;
  end;
end;

function TAtlasIdeCounterpart.Shown: Boolean;
var
  mWindow: INTAEditWindow;
  mEditor: TWinControl;
begin
  Result := False;
  mWindow := TAtlasIdeEditorWindows.TopWindow;
  if mWindow = nil then
  begin
    Exit;
  end;
  mEditor := TAtlasIdeEditorWindows.EditorOf(mWindow);
  Result := (mEditor <> nil) and (FHost.BarOf(mEditor.Parent) <> nil);
end;

procedure TAtlasIdeCounterpart.ThemeChanged;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasCounterpartBar(ABar).SetColors(TAtlasIdeStyle.Colors);
    end);
end;

procedure TAtlasIdeCounterpart.ApplySettings;
begin
  if not TAtlasSettings.Current.Peek then
  begin
    FFollowed := nil;
    FHost.Clear;
    FTimer.Enabled := False;
    Exit;
  end;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      if ABar.Parent <> nil then
      begin
        PlaceBar(TAtlasCounterpartBar(ABar), ABar.Parent);
      end;
    end);
end;

end.
