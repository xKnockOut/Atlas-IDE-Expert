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
/// - peek aus: alle Leisten weg. Sicherung TAtlasFeature.Peek.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.CounterpartBars;

interface

type
  TAtlasIdeCounterpart = class
  private class var
    FState: TObject;
  public
    /// <summary>Legt den Zustand an, falls noch nicht da.</summary>
    class procedure Install; static;
    /// <summary>Gibt den Zustand mit allen Leisten frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Gegenstück im vordersten Editorfenster ein- bzw. ausschalten.</summary>
    class procedure Toggle; static;
    /// <summary>Steht im vordersten Editorfenster eine Leiste?</summary>
    class function Shown: Boolean; static;
    /// <summary>Übernimmt die Einstellungen in alle Leisten.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt die Farben des IDE-Themas in alle Leisten.</summary>
    class procedure ThemeChanged; static;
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
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Style.Scaling,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.IDE.Base.Peek.Hosting.Counterpart,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBar;

const
  cTickMs = 100;
  cDefaultPpi = 96;
  /// <summary>Kleinste Breite bzw. Höhe der Leiste bei 96 dpi.</summary>
  cMinSize = 120;

type
  TCounterpartState = class
  private
    FHost: TAtlasEditorBarHost;
    FTimer: TTimer;
    FFollow: TAtlasCounterpartFollow;
    /// <summary>Leiste, für die FFollow gilt; beim Wechsel des Fensters neu.</summary>
    FFollowed: TControl;
    procedure Tick(Sender: TObject);
    procedure Update;
    class function CreateBar: TAtlasCounterpartBar; static;
    class procedure Jump(const APlace: TAtlasPeekPlace); static;
    procedure Removed(ABar: TControl);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Toggle;
    function Shown: Boolean;
    procedure ApplyTheme;
    procedure ApplySettings;
  end;

function State: TCounterpartState;
begin
  Result := TCounterpartState(TAtlasIdeCounterpart.FState);
end;

function TopWindow: INTAEditWindow;
var
  mServices: INTAEditorServices;
begin
  Result := nil;
  if Supports(BorlandIDEServices, INTAEditorServices, mServices) then
  begin
    Result := mServices.TopEditWindow;
  end;
end;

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

{ TCounterpartState }

constructor TCounterpartState.Create;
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

destructor TCounterpartState.Destroy;
begin
  FTimer.Free;
  FHost.Free;
  inherited Destroy;
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable.</summary>
class function TCounterpartState.CreateBar: TAtlasCounterpartBar;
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

procedure TCounterpartState.Removed(ABar: TControl);
begin
  if ABar = FFollowed then
  begin
    FFollowed := nil;
  end;
end;

class procedure TCounterpartState.Jump(const APlace: TAtlasPeekPlace);
begin
  if APlace.FileName <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(APlace.FileName, APlace.Line, APlace.Character);
  end;
end;

procedure TCounterpartState.Tick(Sender: TObject);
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

procedure TCounterpartState.Update;
var
  mBar: TAtlasCounterpartBar;
  mView: IOTAEditView;
  mSnapshot: TAtlasOutlineSnapshot;
  mSpot: TAtlasCounterpartSpot;
  mKey: string;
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
  mSpot := TAtlasCounterpart.SpotAt(mSnapshot.Nodes, mView.CursorPos.Line - 1, mView.CursorPos.Col - 1);
  if mSpot.Side = TAtlasCounterpartSide.None then
  begin
    mBar.Stale := True;
    Exit;
  end;
  // Neuer Stand der Gliederung (nach einer Tipppause) heißt neuer Inhalt, auch in derselben Methode.
  mKey := Format('%d|%s|%s', [mSnapshot.Stamp, mSnapshot.FileName, mSpot.Key]);
  if FFollow.Due(mKey, GetTickCount64) then
  begin
    mBar.SetContent(TAtlasCounterpart.Content(mSpot, mSnapshot.Nodes, mSnapshot.FileName,
      mSnapshot.Text.Split([#13#10, #10]), TAtlasEditorBuffer.TabWidth(mView.Buffer)));
  end
  else if mKey = FFollow.Shown then
  begin
    mBar.Stale := False;
  end;
end;

procedure TCounterpartState.Toggle;
var
  mWindow: INTAEditWindow;
  mEditor: TWinControl;
  mBar: TControl;
begin
  mWindow := TopWindow;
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

function TCounterpartState.Shown: Boolean;
var
  mWindow: INTAEditWindow;
  mEditor: TWinControl;
begin
  Result := False;
  mWindow := TopWindow;
  if mWindow = nil then
  begin
    Exit;
  end;
  mEditor := TAtlasIdeEditorWindows.EditorOf(mWindow);
  Result := (mEditor <> nil) and (FHost.BarOf(mEditor.Parent) <> nil);
end;

procedure TCounterpartState.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasCounterpartBar(ABar).SetColors(TAtlasIdeStyle.Colors);
    end);
end;

procedure TCounterpartState.ApplySettings;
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

{ TAtlasIdeCounterpart }

class procedure TAtlasIdeCounterpart.Install;
begin
  if FState = nil then
  begin
    FState := TCounterpartState.Create;
  end;
end;

class procedure TAtlasIdeCounterpart.Uninstall;
var
  mState: TCounterpartState;
begin
  mState := State;
  FState := nil;
  mState.Free;
end;

class procedure TAtlasIdeCounterpart.Toggle;
begin
  if (State <> nil) and TAtlasSettings.Current.Peek then
  begin
    State.Toggle;
  end;
end;

class function TAtlasIdeCounterpart.Shown: Boolean;
begin
  Result := (State <> nil) and State.Shown;
end;

class procedure TAtlasIdeCounterpart.ApplySettings;
begin
  if State <> nil then
  begin
    State.ApplySettings;
  end;
end;

class procedure TAtlasIdeCounterpart.ThemeChanged;
begin
  if State <> nil then
  begin
    State.ApplyTheme;
  end;
end;

end.
