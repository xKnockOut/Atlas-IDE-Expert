/// <summary>Sperrt Steuerelemente mit Grund: grau, Schloss vor der Beschriftung und der Grund als Tooltip (#2437).
/// </summary>
/// <remarks>
/// Windows schickt Mausnachrichten eines gesperrten Fensters an dessen Elternfenster; die VCL zeigt den Hint eines
/// gesperrten Knopfs deshalb nie. TAtlasControlLocks hängt sich in die WindowProc des Elternfensters
/// (TAtlasWndProcHook) und beantwortet dort CM_HINTSHOW über einem gesperrten Kind mit dessen Grund.
/// - Apply sperrt bzw. gibt frei; Beschriftung und Hint kommen beim Freigeben zurück. Wer die Beschriftung selbst
///   ändert, ruft Apply danach noch einmal.
/// - Das Schloss steht nur auf Knöpfen und Kästchen (TButtonControl); bei Feldern wäre es ihr Inhalt.
/// - Ohne Grund ist Apply dasselbe wie Enabled := AEnabled.
/// Einträge in Menüs haben keinen Tooltip: MenuCaption hängt den Grund an die Beschriftung. Nur im Hauptthread.
/// </remarks>
unit Atlas.Vcl.Controls.ControlLocks;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Atlas.Vcl.Controls.WndProcHook;

type
  /// <summary>Sperren der Steuerelemente eines Fensters; gehört dem Fenster (Owner).</summary>
  TAtlasControlLocks = class(TComponent)
  public const
    /// <summary>Schloss vor der Beschriftung.</summary>
    cLock = '🔒';
  strict private type
    /// <summary>Gesperrtes Steuerelement und was beim Freigeben zurückkommt.</summary>
    TEntry = record
      /// <summary>Das Steuerelement.</summary>
      Control: TWinControl;
      /// <summary>Beschriftung ohne Schloss.</summary>
      Caption: string;
      /// <summary>Hint ohne Sperre.</summary>
      Hint: string;
      /// <summary>Grund der Sperre.</summary>
      Reason: string;
    end;
    /// <summary>Haken im Elternfenster gesperrter Steuerelemente.</summary>
    TParentHook = class
    strict private
      /// <summary>Kennt die Gründe.</summary>
      FLocks: TAtlasControlLocks;
      /// <summary>Haken in der WindowProc; nil nach Forget.</summary>
      FHook: TAtlasWndProcHook;
      /// <summary>Reicht jede Nachricht durch und ergänzt bei CM_HINTSHOW den Grund.</summary>
      procedure WndProc(var AMessage: TMessage);
    public
      /// <summary>In AParent einhängen; ALocks kennt die Gründe.</summary>
      constructor Create(ALocks: TAtlasControlLocks; AParent: TWinControl);
      /// <summary>Hängt aus, solange es das Elternfenster noch gibt.</summary>
      destructor Destroy; override;
      /// <summary>Das Elternfenster ist schon freigegeben: nicht mehr anfassen.</summary>
      procedure Forget;
    end;
  strict private
    /// <summary>Gesperrte Steuerelemente.</summary>
    FEntries: TList<TEntry>;
    /// <summary>Haken je Elternfenster.</summary>
    FHooks: TObjectDictionary<TWinControl, TParentHook>;
    /// <summary>Platz von AControl in FEntries; -1 = nicht gesperrt.</summary>
    function IndexOf(AControl: TComponent): Integer;
    /// <summary>Gilt AEntry für AReason noch? Nein bei anderem Grund und bei Knöpfen, die inzwischen selbst neu
    /// beschriftet sind.</summary>
    function IsCurrent(const AEntry: TEntry; const AReason: string): Boolean;
    /// <summary>AControl neu sperren: Beschriftung und Hint merken, Elternfenster einhängen.</summary>
    procedure Add(AControl: TWinControl; const AReason: string);
    /// <summary>Eintrag AIndex freigeben: Beschriftung und Hint zurück.</summary>
    procedure Remove(AIndex: Integer);
    /// <summary>Grund des gesperrten Kinds von AParent unter der Maus in AMessage eintragen.</summary>
    procedure ShowReason(AParent: TWinControl; var AMessage: TMessage);
  protected
    /// <summary>Freigegebene Steuerelemente und Elternfenster vergessen.</summary>
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <summary>Ohne Sperren; AOwner ist das Fenster.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Hängt aus allen Elternfenstern aus; die Steuerelemente bleiben, wie sie sind.</summary>
    destructor Destroy; override;
    /// <summary>AControl mit AReason sperren (grau, Schloss, Tooltip); bei '' gilt AEnabled ohne Schloss.</summary>
    procedure Apply(AControl: TWinControl; AEnabled: Boolean; const AReason: string);
    /// <summary>Grund, mit dem AControl gesperrt ist; '' = nicht gesperrt.</summary>
    function ReasonOf(AControl: TWinControl): string;
    /// <summary>Beschriftung ACaption mit Schloss; ohne AReason unverändert.</summary>
    class function LockedCaption(const ACaption, AReason: string): string; static;
    /// <summary>Beschriftung eines Menüeintrags: mit Schloss und Grund; ohne AReason unverändert.</summary>
    class function MenuCaption(const ACaption, AReason: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.StdCtrls;

type
  /// <summary>Zugriff auf die geschützte Beschriftung.</summary>
  TControlAccess = class(TControl);

{ TAtlasControlLocks.TParentHook }

constructor TAtlasControlLocks.TParentHook.Create(ALocks: TAtlasControlLocks; AParent: TWinControl);
begin
  inherited Create;
  FLocks := ALocks;
  FHook := TAtlasWndProcHook.Create(AParent, WndProc);
end;

destructor TAtlasControlLocks.TParentHook.Destroy;
begin
  TAtlasWndProcHook.Unhook(FHook);
  inherited Destroy;
end;

procedure TAtlasControlLocks.TParentHook.Forget;
begin
  TAtlasWndProcHook.Forget(FHook);
end;

procedure TAtlasControlLocks.TParentHook.WndProc(var AMessage: TMessage);
var
  mParent: TWinControl;
begin
  mParent := FHook.Control as TWinControl;
  FHook.CallOld(AMessage);
  if AMessage.Msg = CM_HINTSHOW then
  begin
    FLocks.ShowReason(mParent, AMessage);
  end;
end;

{ TAtlasControlLocks }

constructor TAtlasControlLocks.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FEntries := TList<TEntry>.Create;
  FHooks := TObjectDictionary<TWinControl, TParentHook>.Create([doOwnsValues]);
end;

destructor TAtlasControlLocks.Destroy;
begin
  FreeAndNil(FHooks);
  FreeAndNil(FEntries);
  inherited Destroy;
end;

function TAtlasControlLocks.IndexOf(AControl: TComponent): Integer;
begin
  for Result := 0 to FEntries.Count - 1 do
  begin
    if FEntries[Result].Control = AControl then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function TAtlasControlLocks.IsCurrent(const AEntry: TEntry; const AReason: string): Boolean;
begin
  Result := (AEntry.Reason = AReason) and (not (AEntry.Control is TButtonControl) or
    (TControlAccess(AEntry.Control).Caption = LockedCaption(AEntry.Caption, AReason)));
end;

procedure TAtlasControlLocks.Add(AControl: TWinControl; const AReason: string);
var
  mEntry: TEntry;
  mParent: TWinControl;
begin
  mEntry.Control := AControl;
  mEntry.Caption := TControlAccess(AControl).Caption;
  mEntry.Hint := AControl.Hint;
  mEntry.Reason := AReason;
  FEntries.Add(mEntry);
  AControl.FreeNotification(Self);
  if AControl is TButtonControl then
  begin
    TControlAccess(AControl).Caption := LockedCaption(mEntry.Caption, AReason);
  end;
  mParent := AControl.Parent;
  if (mParent <> nil) and not FHooks.ContainsKey(mParent) then
  begin
    FHooks.Add(mParent, TParentHook.Create(Self, mParent));
    mParent.FreeNotification(Self);
    // Ohne ShowHint fragt die VCL das Elternfenster nicht nach einem Hinweis.
    mParent.ShowHint := True;
  end;
end;

procedure TAtlasControlLocks.Remove(AIndex: Integer);
var
  mEntry: TEntry;
begin
  mEntry := FEntries[AIndex];
  FEntries.Delete(AIndex);
  mEntry.Control.Hint := mEntry.Hint;
  // Inzwischen selbst beschriftet (kein Schloss mehr): so lassen.
  if (mEntry.Control is TButtonControl) and
    (TControlAccess(mEntry.Control).Caption = LockedCaption(mEntry.Caption, mEntry.Reason)) then
  begin
    TControlAccess(mEntry.Control).Caption := mEntry.Caption;
  end;
end;

procedure TAtlasControlLocks.Apply(AControl: TWinControl; AEnabled: Boolean; const AReason: string);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AControl);
  if (mIndex >= 0) and not IsCurrent(FEntries[mIndex], AReason) then
  begin
    Remove(mIndex);
    mIndex := -1;
  end;
  AControl.Enabled := AEnabled and (AReason = '');
  if AReason = '' then
  begin
    Exit;
  end;
  if mIndex < 0 then
  begin
    Add(AControl, AReason);
  end;
  // Auch für Hilfsprogramme (Bildschirmleser), die den Hint selbst lesen.
  AControl.Hint := AReason;
end;

function TAtlasControlLocks.ReasonOf(AControl: TWinControl): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := IndexOf(AControl);
  if mIndex >= 0 then
  begin
    Result := FEntries[mIndex].Reason;
  end;
end;

procedure TAtlasControlLocks.ShowReason(AParent: TWinControl; var AMessage: TMessage);
var
  mEntry: TEntry;
  mInfo: PHintInfo;
begin
  mInfo := TCMHintShow(AMessage).HintInfo;
  for mEntry in FEntries do
  begin
    if (mEntry.Control.Parent = AParent) and mEntry.Control.Visible and
      PtInRect(mEntry.Control.BoundsRect, mInfo.CursorPos) then
    begin
      mInfo.HintStr := mEntry.Reason;
      mInfo.CursorRect := mEntry.Control.BoundsRect;
      AMessage.Result := 0;
      Exit;
    end;
  end;
  if mInfo.HintStr = '' then
  begin
    // Kein Hinweis für das Elternfenster: Sonst gälte es als gezeigt, und das nächste gesperrte Kind bliebe stumm.
    AMessage.Result := 1;
  end;
end;

procedure TAtlasControlLocks.Notification(AComponent: TComponent; Operation: TOperation);
var
  mIndex: Integer;
  mHook: TParentHook;
begin
  inherited Notification(AComponent, Operation);
  if (Operation <> opRemove) or (FHooks = nil) then
  begin
    Exit;
  end;
  mIndex := IndexOf(AComponent);
  if mIndex >= 0 then
  begin
    FEntries.Delete(mIndex);
  end;
  if (AComponent is TWinControl) and FHooks.TryGetValue(TWinControl(AComponent), mHook) then
  begin
    mHook.Forget;
    FHooks.Remove(TWinControl(AComponent));
  end;
end;

class function TAtlasControlLocks.LockedCaption(const ACaption, AReason: string): string;
begin
  Result := ACaption;
  if AReason <> '' then
  begin
    Result := cLock + ' ' + ACaption;
  end;
end;

class function TAtlasControlLocks.MenuCaption(const ACaption, AReason: string): string;
begin
  Result := LockedCaption(ACaption, AReason);
  if AReason <> '' then
  begin
    // „&“ im Grund wäre eine Zugriffstaste.
    Result := Result + ' – ' + AReason.Replace('&', '&&');
  end;
end;

end.
