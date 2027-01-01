/// <summary>Gemeinsame Basis der Designer-Werkzeuge in der IDE.</summary>
/// <remarks>
/// Meldungen in die Meldungsansicht (Say), Umrisse über dem Designer (Outlines, erst beim ersten Gebrauch angelegt),
/// Farben nach dem IDE-Thema (ApplyTheme) und die Tasten des Werkzeugs (OwnKeys, beim Freigeben abgemeldet). Damit
/// steht das nicht wortgleich in jedem Werkzeug. Werkzeuge mit weiteren Fenstern ergänzen ApplyTheme über ThemeWindow.
/// „… rückgängig“ für Lage und Größe samt Meldung über UndoBounds. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Tool;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Overlay,
  Atlas.IDE.Designer.Forms.Hosting.Outlines,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot;

type
  TAtlasIdeDesignerTool = class
  private
    FContext: TAtlasDesignerContext;
    FOnMessage: TProc<string>;
    FOutlines: TAtlasDesignerOutlines;
    FKeyClient: TAtlasKeyClient;
  protected
    /// <summary>Tasten des Werkzeugs: Die Basis übernimmt AKeys, meldet ihn beim Freigeben ab und gibt ihn frei.
    /// </summary>
    procedure OwnKeys(AKeys: TAtlasKeyClient);
    /// <summary>Tasten aus OwnKeys beim Tastatur-Hook an- (AWanted) bzw. abmelden.</summary>
    procedure HookKeys(AWanted: Boolean);
    /// <summary>Zeile in der Meldungsansicht.</summary>
    procedure Say(const AText: string); virtual;
    /// <summary>Setzt ASnapshot im aktiven Designer zurück und meldet AUndone und, wie viel seitdem Geändertes stehen
    /// blieb. False, wenn es nichts zurückzusetzen gibt.</summary>
    function UndoBounds(ASnapshot: TAtlasDesignerSnapshot; const AUndone: string): Boolean;
    /// <summary>Sagt, wie viel das letzte „rückgängig“ mit ASnapshot stehen ließ; nichts ohne.</summary>
    procedure SayLeftAsIs(ASnapshot: TAtlasDesignerSnapshot);
    /// <summary>Umrisse über dem Designer; beim ersten Aufruf angelegt.</summary>
    function Outlines: TAtlasDesignerOutlines;
    /// <summary>Sind die Umrisse schon angelegt?</summary>
    function HasOutlines: Boolean;
    /// <summary>Umrisse AOutlines (Lage im Client von ARoot) über dem Client von ARoot zeigen.</summary>
    procedure ShowOutlinesIn(ARoot: TWinControl; const AOutlines: TArray<TAtlasOutline>);
    /// <summary>Farben des IDE-Themas an das weitere Fenster AWindow des Werkzeugs (nil: noch nicht angelegt).
    /// </summary>
    class procedure ThemeWindow(AWindow: TAtlasDesignerOverlay); static;
    /// <summary>Eintrag ACaption mit ATag und Haken AChecked am Ende von AMenu; Klick an AOnClick.</summary>
    class function AddMenuItem(AMenu: TPopupMenu; const ACaption: string; ATag: Integer; AChecked: Boolean;
      AOnClick: TNotifyEvent): TMenuItem; static;
    /// <summary>Farben des IDE-Themas für ein Fenster des Werkzeugs.</summary>
    class function IdeColors: TAtlasColors; static;
    /// <summary>Fenster, dem die Fenster der Werkzeuge gehören (Hauptfenster der IDE).</summary>
    class function OwnerWindow: HWND; static;
    /// <summary>Dienste und Surfaces; gehört der Komposition des Moduls.</summary>
    property Context: TAtlasDesignerContext read FContext;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    property OnMessage: TProc<string> read FOnMessage;
  public
    /// <summary>AContext lebt länger als das Werkzeug; AOnMessage: Zeile in der Meldungsansicht (darf nil sein).
    /// </summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Farben nach dem IDE-Thema.</summary>
    procedure ApplyTheme; virtual;
    /// <summary>Umrisse ausblenden, falls angelegt.</summary>
    procedure HideOutlines; virtual;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Designer.Forms.Hosting.ToolTexts;

{ TAtlasIdeDesignerTool }

constructor TAtlasIdeDesignerTool.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create;
  FContext := AContext;
  FOnMessage := AOnMessage;
end;

destructor TAtlasIdeDesignerTool.Destroy;
begin
  if FKeyClient <> nil then
  begin
    TAtlasKeyHook.Remove(FKeyClient);
    FKeyClient.Free;
  end;
  FOutlines.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerTool.OwnKeys(AKeys: TAtlasKeyClient);
begin
  FKeyClient := AKeys;
end;

procedure TAtlasIdeDesignerTool.HookKeys(AWanted: Boolean);
begin
  if AWanted then
  begin
    TAtlasKeyHook.Add(FKeyClient);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeyClient);
  end;
end;

procedure TAtlasIdeDesignerTool.Say(const AText: string);
begin
  TAtlasCalls.Send(FOnMessage, AText);
end;

function TAtlasIdeDesignerTool.UndoBounds(ASnapshot: TAtlasDesignerSnapshot; const AUndone: string): Boolean;
begin
  Result := ASnapshot.Restore(FContext.Surfaces.Active);
  if Result then
  begin
    Say(AUndone);
    SayLeftAsIs(ASnapshot);
  end;
end;

procedure TAtlasIdeDesignerTool.SayLeftAsIs(ASnapshot: TAtlasDesignerSnapshot);
begin
  if ASnapshot.Skipped > 0 then
  begin
    Say(TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.UndoSkipped, [ASnapshot.Skipped]));
  end;
end;

function TAtlasIdeDesignerTool.Outlines: TAtlasDesignerOutlines;
begin
  if FOutlines = nil then
  begin
    FOutlines := TAtlasDesignerOutlines.CreateOutlines(nil, OwnerWindow, IdeColors);
  end;
  Result := FOutlines;
end;

function TAtlasIdeDesignerTool.HasOutlines: Boolean;
begin
  Result := FOutlines <> nil;
end;

procedure TAtlasIdeDesignerTool.HideOutlines;
begin
  if FOutlines <> nil then
  begin
    FOutlines.HideOutlines;
  end;
end;

procedure TAtlasIdeDesignerTool.ShowOutlinesIn(ARoot: TWinControl; const AOutlines: TArray<TAtlasOutline>);
var
  mArea: TRect;
begin
  mArea := ARoot.ClientRect;
  mArea.Offset(ARoot.ClientOrigin);
  Outlines.ShowOutlines(mArea, AOutlines);
end;

class procedure TAtlasIdeDesignerTool.ThemeWindow(AWindow: TAtlasDesignerOverlay);
begin
  if AWindow <> nil then
  begin
    AWindow.ApplyColors(IdeColors);
  end;
end;

class function TAtlasIdeDesignerTool.AddMenuItem(AMenu: TPopupMenu; const ACaption: string; ATag: Integer;
  AChecked: Boolean; AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  Result.Checked := AChecked;
  Result.OnClick := AOnClick;
  AMenu.Items.Add(Result);
end;

class function TAtlasIdeDesignerTool.IdeColors: TAtlasColors;
begin
  Result := TAtlasIdeStyle.Colors;
end;

class function TAtlasIdeDesignerTool.OwnerWindow: HWND;
begin
  Result := Application.MainFormHandle;
end;

procedure TAtlasIdeDesignerTool.ApplyTheme;
begin
  ThemeWindow(FOutlines);
end;

end.
