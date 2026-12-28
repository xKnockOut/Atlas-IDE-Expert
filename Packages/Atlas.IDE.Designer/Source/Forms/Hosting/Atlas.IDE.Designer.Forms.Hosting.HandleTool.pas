/// <summary>Gemeinsamer Teil der Werkzeuge mit Griffen über dem Designer in der IDE.</summary>
/// <remarks>
/// Gemeinsamer Teil der Werkzeuge mit Griffen über dem Designer (#734
/// Abstandsgriffe, #737 gemeinsame Größengriffe) in der IDE:
/// - Ein- und Ausschalten über das Symbol des Knopfs (Active), Menü am Pfeil
///   mit „… zeigen“, den Befehlen des Werkzeugs und „… rückgängig“. Der
///   Zustand gilt über Neustarts hinweg (TAtlasIdeDesignerButtonStates, #2546).
/// - Griff-Fenster TAtlasDesignerHandles; Maus und Doppelklick gehen an die
///   abgeleitete Klasse (Down, Drag, Up, DoubleClick), jeweils unter dem
///   Wächter der Designer-Leiste.
/// - Schritte: BeginStep merkt den Stand (TAtlasDesignerSnapshot), ein
///   Schritt mit Änderung (Changed) wird bei CommitStep zum Stand für
///   „… rückgängig“, sonst verworfen.
/// - Lost bricht einen Schritt ab, wenn das Formular während eines Zugs oder
///   Dialogs nicht mehr dasselbe ist (TAtlasDesignerKept): verwerfen ohne
///   Zurücksetzen, Zug lösen, Meldung.
/// - SelectionChanged (#3504): Die Gruppe der Auswahl bestimmen die Werkzeuge
///   nur nach einer Meldung des Designers (Auswahl, Komponente geändert) neu;
///   im übrigen Takt rücken die Griffe nur an die Lage (Bildlauf). Mit Strg+A
///   über 1 500 Steuerelementen las jedes Werkzeug vorher alle 200 ms die
///   ganze Auswahl.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.HandleTool;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Menus,
  Atlas.IDE.Designer.Forms.Hosting.Handles,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeHandleTool = class(TAtlasIdeDesignerTool)
  private
    FActive: Boolean;
    /// <summary>Kennung des Knopfs, unter der sein Zustand gemerkt wird.</summary>
    FButtonId: string;
    FMenu: TPopupMenu;
    FOverlay: TAtlasDesignerHandles;
    FUndo: TAtlasDesignerSnapshot;
    FStep: TAtlasDesignerSnapshot;
    FChanged: Boolean;
    FSelection: TAtlasDesignerChanges;
    FFound: Boolean;
    /// <summary>Klick im Menü eines Griffs: führt den Befehl geschützt aus.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Führt AAction geschützt aus.</summary>
    class procedure RunGuarded(const AAction: TProc); static;
  protected
    /// <summary>Griff-Fenster anlegen und verdrahten.</summary>
    procedure EnsureOverlay;
    /// <summary>Griff AIndex gedrückt (AShift: Umschalttasten).</summary>
    procedure Down(AIndex: Integer; AShift: TShiftState); virtual; abstract;
    /// <summary>Griff um ADelta gezogen.</summary>
    procedure Drag(const ADelta: TPoint; AShift: TShiftState); virtual; abstract;
    /// <summary>Griff losgelassen.</summary>
    procedure Up; virtual; abstract;
    /// <summary>Doppelklick auf den Griff AIndex.</summary>
    procedure DoubleClick(AIndex: Integer; AShift: TShiftState); virtual;
    /// <summary>Befehle zwischen „… zeigen“ und „… rückgängig“ (Beschriftungen); Klick: Command.</summary>
    function Commands: TArray<string>; virtual;
    /// <summary>Ist der Befehl AIndex des Menüs möglich?</summary>
    function CommandEnabled(AIndex: Integer): Boolean; virtual;
    /// <summary>Führt den Befehl AIndex des Menüs aus.</summary>
    procedure Command(AIndex: Integer); virtual;
    /// <summary>Beschriftung des Befehls zum Zeigen der Griffe.</summary>
    function ShowCaption: string; virtual; abstract;
    /// <summary>Beschriftung des Befehls zum Rückgängigmachen.</summary>
    function UndoCaption: string; virtual; abstract;
    /// <summary>Meldung nach dem Rückgängigmachen.</summary>
    function UndoneText: string; virtual; abstract;
    /// <summary>Stand vor einem Schritt merken.</summary>
    procedure BeginStep;
    /// <summary>Schritt beenden: mit Änderung als Stand für „rückgängig“ (Designer geändert, ADone in die
    /// Meldungen), ohne verwerfen. ARestore: Stand vor dem Schritt wiederherstellen.</summary>
    procedure CommitStep(const ADone: string; ARestore: Boolean);
    /// <summary>Formular nicht mehr dasselbe (neu geladen, Komponente gelöscht): Schritt verwerfen, ohne den alten
    /// Stand zurückzuschreiben, Zug lösen, Griffe ausblenden und melden.</summary>
    procedure Lost;
    /// <summary>Läuft gerade ein Schritt?</summary>
    function InStep: Boolean;
    /// <summary>Seit dem letzten Aufruf anderes Formular, andere Auswahl oder Meldung des Designers: Die Gruppe der
    /// Auswahl ist neu zu bestimmen.</summary>
    function SelectionChanged: Boolean;
    /// <summary>Der nächste Aufruf von SelectionChanged ist wahr (eigene Änderung, Rückgängig).</summary>
    procedure ForgetSelection;
    /// <summary>Fenster mit den Griffen.</summary>
    property Overlay: TAtlasDesignerHandles read FOverlay;
    /// <summary>Wurde im Schritt etwas geändert?</summary>
    property Changed: Boolean read FChanged write FChanged;
    /// <summary>Ergebnis der letzten Suche der Gruppe nach SelectionChanged (Takt der Ableitung).</summary>
    property Found: Boolean read FFound write FFound;
  public
    /// <summary>AButtonId: Kennung des Knopfs; AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AButtonId: string; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Klick auf das Symbol: Griffe ein- oder ausblenden.</summary>
    procedure Toggle;
    /// <summary>Menü am Pfeil an APoint (Bildschirm).</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Takt der Leiste: Griffe der Auswahl folgen.</summary>
    procedure Tick; virtual; abstract;
    /// <summary>Blendet die Griffe aus.</summary>
    procedure Hide; virtual;
    procedure ApplyTheme; override;
    /// <summary>Wird gerade ein Griff gezogen?</summary>
    function Dragging: Boolean;
    /// <summary>Ist das Werkzeug eingeschaltet?</summary>
    property Active: Boolean read FActive;
  end;

implementation

uses
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Surface,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Designer.Forms.Hosting.StateLogic;

{ TAtlasIdeHandleTool }

constructor TAtlasIdeHandleTool.Create(const AButtonId: string; const AOnMessage: TProc<string>);
begin
  inherited Create(AOnMessage);
  FButtonId := AButtonId;
  FActive := TAtlasStateLogic.StoredButtons.Pressed(FButtonId, True);
  FMenu := TPopupMenu.Create(nil);
  FUndo := TAtlasDesignerSnapshot.Create(nil);
  FSelection := TAtlasDesignerChanges.Create;
end;

destructor TAtlasIdeHandleTool.Destroy;
begin
  FOverlay.Free;
  FSelection.Free;
  FStep.Free;
  FUndo.Free;
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasIdeHandleTool.ApplyTheme;
begin
  inherited ApplyTheme;
  ThemeWindow(FOverlay);
end;

procedure TAtlasIdeHandleTool.MenuClick(Sender: TObject);
var
  mTag, mLast: Integer;
begin
  mTag := TMenuItem(Sender).Tag;
  mLast := FMenu.Items.Count - 1;
  RunGuarded(
    procedure
    begin
      if mTag = 0 then
      begin
        Toggle;
      end
      else if mTag = mLast then
      begin
        if UndoBounds(FUndo, UndoneText) then
        begin
          ForgetSelection;
          Tick;
        end;
      end
      else
      begin
        Command(mTag - 1);
      end;
    end);
end;

class procedure TAtlasIdeHandleTool.RunGuarded(const AAction: TProc);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, AAction);
end;

procedure TAtlasIdeHandleTool.EnsureOverlay;
var
  mOwner: TAtlasIdeHandleTool;
begin
  if FOverlay <> nil then
  begin
    Exit;
  end;
  mOwner := Self;
  FOverlay := TAtlasDesignerHandles.CreateHandles(nil, Application.MainFormHandle, TAtlasIdeStyle.Colors);
  FOverlay.OnDown :=
    procedure(AIndex: Integer; AShift: TShiftState)
    begin
      mOwner.RunGuarded(
        procedure
        begin
          mOwner.Down(AIndex, AShift);
        end);
    end;
  FOverlay.OnDrag :=
    procedure(ADelta: TPoint; AShift: TShiftState)
    begin
      mOwner.RunGuarded(
        procedure
        begin
          mOwner.Drag(ADelta, AShift);
        end);
    end;
  FOverlay.OnUp :=
    procedure(AShift: TShiftState)
    begin
      mOwner.RunGuarded(
        procedure
        begin
          mOwner.Up;
        end);
    end;
  FOverlay.OnDoubleClick :=
    procedure(AIndex: Integer; AShift: TShiftState)
    begin
      mOwner.RunGuarded(
        procedure
        begin
          mOwner.DoubleClick(AIndex, AShift);
        end);
    end;
end;

procedure TAtlasIdeHandleTool.DoubleClick(AIndex: Integer; AShift: TShiftState);
begin
  // Ohne Doppelklick-Befehl.
end;

function TAtlasIdeHandleTool.Commands: TArray<string>;
begin
  Result := nil;
end;

function TAtlasIdeHandleTool.CommandEnabled(AIndex: Integer): Boolean;
begin
  Result := True;
end;

procedure TAtlasIdeHandleTool.Command(AIndex: Integer);
begin
  // Ohne eigene Befehle.
end;

procedure TAtlasIdeHandleTool.BeginStep;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  FreeAndNil(FStep);
  FChanged := False;
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    FStep := TAtlasDesignerSnapshot.Create(nil);
    FStep.Take(mRoot);
  end;
end;

procedure TAtlasIdeHandleTool.CommitStep(const ADone: string; ARestore: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  if FStep = nil then
  begin
    Exit;
  end;
  ForgetSelection;
  FStep.Keep;
  if ARestore then
  begin
    FStep.Restore(TAtlasIdeDesignSurfaces.Active);
  end
  else if FChanged then
  begin
    FUndo.Free;
    FUndo := FStep;
    FStep := nil;
    if TAtlasDesignerAccess.Current(mEditor, mRoot) and (TAtlasDesignerAccess.DesignerOf(mEditor) <> nil) then
    begin
      TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
    end;
    Say(ADone);
  end;
  FreeAndNil(FStep);
  FChanged := False;
end;

procedure TAtlasIdeHandleTool.Lost;
begin
  FreeAndNil(FStep);
  FChanged := False;
  ForgetSelection;
  if FOverlay <> nil then
  begin
    FOverlay.CancelDrag;
  end;
  Hide;
  Say(TAtlasDesignerKept.LostText);
end;

function TAtlasIdeHandleTool.InStep: Boolean;
begin
  Result := FStep <> nil;
end;

function TAtlasIdeHandleTool.SelectionChanged: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mKey: string;
begin
  mKey := '';
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    mKey := mEditor.FileName + #1 + mRoot.Name;
  end;
  Result := FSelection.Changed(mKey);
end;

procedure TAtlasIdeHandleTool.ForgetSelection;
begin
  FSelection.Reset;
end;

procedure TAtlasIdeHandleTool.Toggle;
begin
  FActive := not FActive;
  TAtlasStateLogic.StoredButtons.Remember(FButtonId, FActive);
  if FActive then
  begin
    Tick;
  end
  else
  begin
    Hide;
  end;
end;

procedure TAtlasIdeHandleTool.Popup(const APoint: TPoint);
var
  mItem: TMenuItem;
  mCaptions: TArray<string>;
  mIndex: Integer;
begin
  mCaptions := [ShowCaption] + Commands + [UndoCaption];
  FMenu.Items.Clear;
  for mIndex := 0 to High(mCaptions) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := mCaptions[mIndex];
    mItem.Tag := mIndex;
    mItem.OnClick := MenuClick;
    if mIndex = 0 then
    begin
      mItem.Checked := FActive;
    end
    else if mIndex = High(mCaptions) then
    begin
      mItem.Enabled := FUndo.CanRestore(TAtlasIdeDesignSurfaces.Active);
    end
    else
    begin
      mItem.Enabled := CommandEnabled(mIndex - 1);
    end;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeHandleTool.Hide;
begin
  if FOverlay <> nil then
  begin
    FOverlay.HideHandles;
  end;
end;

function TAtlasIdeHandleTool.Dragging: Boolean;
begin
  Result := (FOverlay <> nil) and FOverlay.Dragging;
end;

end.
