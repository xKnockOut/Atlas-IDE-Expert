/// <summary>Leiste oben im Code-Editor, die Esc übernimmt, solange sie im aktiven Fenster steht, und Klicks sicher
/// einreiht.</summary>
/// <remarks>
/// Leiste oben im Code-Editor, der Esc gehört, solange sie im aktiven Fenster steht (Rundgang #2551, Weg zum
/// Befund #2574). Gemeinsam sind: der Leisten-Host (TAtlasEditorBarHost), der Tastenhook für Esc (nur solange die
/// Leiste gezeigt wird; sonst berührt sie keine Taste) und das Einreihen von Klicks. Ein Klick kann die Leiste
/// entfernen, sie steht aber noch in ihrem MouseUp: Post führt ihn nach der Nachrichtenverarbeitung aus und nur,
/// wenn es die Leiste noch gibt. Ohne AOnEscape (nil) bleibt Esc frei: Leisten, die dauerhaft stehen (Befundzahlen
/// der Unit, #2571), schließt nur ihr Knopf. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.EditorBars.Escape;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.ToolsApi.EditorBars.Host;

type
  /// <summary>Lebenszeichen einer Leiste für eingereihte Aufrufe: Nach dem Freigeben der Leiste gilt es nicht
  /// mehr.</summary>
  IAtlasEscapeLife = interface
    ['{0B6F4A1E-6C57-4E6B-9D1B-7A2C5D3E8F41}']
    /// <summary>Lebt die Leiste noch (Die noch nicht aufgerufen)?</summary>
    function Alive: Boolean;
    /// <summary>Die Leiste ist freigegeben; eingereihte Aufrufe sehen danach Alive = False.</summary>
    procedure Die;
  end;

  TAtlasEscapeBar = class
  private type
    TLife = class(TInterfacedObject, IAtlasEscapeLife)
    private
      FAlive: Boolean;
    public
      /// <summary>Lebenszeichen einer gerade angelegten Leiste (Alive = True).</summary>
      constructor Create;
      /// <inheritdoc/>
      function Alive: Boolean;
      /// <inheritdoc/>
      procedure Die;
    end;

    TKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasEscapeBar;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    end;
  private const
    /// <summary>Nach Vervollständigung, Peek und Leisten des Debuggers.</summary>
    cKeyPriority = 60;
  private
    FFeature: TAtlasFeature;
    FHost: TAtlasEditorBarHost;
    FKeys: TKeys;
    FLife: IAtlasEscapeLife;
    FOnEscape: TProc;
    FShown: Boolean;
    /// <summary>Steht eine Leiste des Hosts sichtbar im aktiven Fenster?</summary>
    function InActiveForm: Boolean;
  public
    /// <summary>AName steht im Protokoll; ACreate legt die Leiste je Editorfenster an; AOnEscape läuft im
    /// Hauptthread, wenn Esc gedrückt wird, solange die Leiste im aktiven Fenster steht (nil: Esc bleibt frei).
    /// </summary>
    constructor Create(const AName: string; AFeature: TAtlasFeature; const ACreate: TAtlasEditorBarHost.TCreateBar;
      const AOnEscape: TProc);
    destructor Destroy; override;
    /// <summary>Leisten anlegen bzw. einordnen, AApply auf jede anwenden und Esc übernehmen.</summary>
    procedure Show(const AApply: TProc<TControl>);
    /// <summary>Leisten entfernen und Esc freigeben.</summary>
    procedure Hide;
    /// <summary>Wurden die Leisten mit Show gezeigt und seitdem nicht mit Hide entfernt?</summary>
    function Showing: Boolean;
    /// <summary>AAction nach der Nachrichtenverarbeitung ausführen, falls es die Leiste dann noch gibt.</summary>
    procedure Post(const AAction: TProc);
    /// <summary>Leisten-Host der Leisten; gehört dieser Leiste.</summary>
    property Host: TAtlasEditorBarHost read FHost;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.MainThread;

{ TAtlasEscapeBar.TLife }

constructor TAtlasEscapeBar.TLife.Create;
begin
  inherited Create;
  FAlive := True;
end;

function TAtlasEscapeBar.TLife.Alive: Boolean;
begin
  Result := FAlive;
end;

procedure TAtlasEscapeBar.TLife.Die;
begin
  FAlive := False;
end;

{ TAtlasEscapeBar.TKeys }

function TAtlasEscapeBar.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (AKey = VK_ESCAPE) and (AShift = []) and (FOwner <> nil) and Assigned(FOwner.FOnEscape) and
    FOwner.InActiveForm;
end;

procedure TAtlasEscapeBar.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  if (FOwner <> nil) and Assigned(FOwner.FOnEscape) then
  begin
    FOwner.FOnEscape();
  end;
end;

{ TAtlasEscapeBar }

constructor TAtlasEscapeBar.Create(const AName: string; AFeature: TAtlasFeature;
  const ACreate: TAtlasEditorBarHost.TCreateBar; const AOnEscape: TProc);
begin
  inherited Create;
  FFeature := AFeature;
  FOnEscape := AOnEscape;
  FLife := TLife.Create;
  FHost := TAtlasEditorBarHost.Create(AName, AFeature, ACreate, nil);
  FHost.Placement.DockTop;
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  FKeys := TKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
end;

destructor TAtlasEscapeBar.Destroy;
begin
  FLife.Die;
  FOnEscape := nil;
  if FKeys <> nil then
  begin
    if TAtlasKeyHook.Contains(FKeys) then
    begin
      TAtlasKeyHook.Remove(FKeys);
    end;
    FKeys.FOwner := nil;
  end;
  FreeAndNil(FKeys);
  FreeAndNil(FHost);
  inherited Destroy;
end;

function TAtlasEscapeBar.InActiveForm: Boolean;
var
  mForm: TCustomForm;
  mFound: Boolean;
begin
  mForm := Screen.ActiveCustomForm;
  mFound := False;
  if mForm <> nil then
  begin
    FHost.ForEach(
      procedure(ABar: TControl)
      begin
        if ABar.Visible and (GetParentForm(ABar) = mForm) then
        begin
          mFound := True;
        end;
      end);
  end;
  Result := mFound;
end;

procedure TAtlasEscapeBar.Show(const AApply: TProc<TControl>);
begin
  if not FHost.Guard then
  begin
    Exit;
  end;
  FHost.Ensure;
  FHost.ForEach(AApply);
  FShown := True;
  if Assigned(FOnEscape) and not TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end;
end;

procedure TAtlasEscapeBar.Hide;
begin
  FShown := False;
  if TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  FHost.Clear;
end;

function TAtlasEscapeBar.Showing: Boolean;
begin
  Result := FShown;
end;

procedure TAtlasEscapeBar.Post(const AAction: TProc);
var
  mLife: IAtlasEscapeLife;
  mAction: TProc;
begin
  mLife := FLife;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(FFeature,
    procedure
    begin
      if mLife.Alive then
      begin
        mAction();
      end;
    end);
end;

end.
