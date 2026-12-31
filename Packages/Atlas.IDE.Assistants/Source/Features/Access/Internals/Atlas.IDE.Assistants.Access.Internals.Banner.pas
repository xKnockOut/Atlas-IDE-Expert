/// <summary>Anzeige „KI-Assistent aktiv“ im Atlas-Statusfeld: Klick schaltet die Pause für KI-Assistenten um,
/// Rechtsklick öffnet das Protokoll.</summary>
/// <remarks>
/// Anzeige „KI-Assistent aktiv“ im Atlas-Statusfeld (#1906, assistants.banner):
/// Zusatzfeld mit dem, was TAtlasAssistantsActivity.View gerade sagt (Build
/// läuft, Datei geändert, Pause). Ein Klick schaltet die Pause für
/// KI-Assistenten um; die Eingänge lehnen dann neue Aufträge mit Grund ab.
/// Ein Rechtsklick öffnet das Fenster „Atlas-KI-Protokoll“ (#2049).
/// Das Feld wird alle cTickMs nachgeführt (eine angewendete Änderung
/// verschwindet nach einer Minute) und nur neu gesetzt, wenn sich etwas
/// geändert hat. Destroy entfernt das Feld, damit Base keinen Klick des Moduls
/// mehr hält (Regel 3).</remarks>
unit Atlas.IDE.Assistants.Access.Internals.Banner;

interface

uses
  System.Types,
  System.SysUtils,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Contract.Services;

type
  TAtlasIdeAssistantsBanner = class(TInterfacedObject, IAtlasAccessBanner)
  public const
    cFieldId = 'atlas.assistants';
    cTickMs = 1000;
  private
    FActivity: TAtlasAssistantsActivity;
    FShown: string;
    FOnToggle: TProc;
    FOnLog: TProc;
    FStatusItem: TAtlasAccessStatusItem;
    /// <summary>Klick auf das Feld: Pause für KI-Assistenten umschalten und das Feld neu zeichnen.</summary>
    procedure Clicked(APoint: TPoint);
    /// <summary>Rechtsklick auf das Feld: Fenster „Atlas-KI-Protokoll“ öffnen.</summary>
    procedure ContextClicked(APoint: TPoint);
  public
    /// <summary>AActivity gehört TAtlasAccessParts und lebt länger als die Anzeige; AOnToggle schaltet die Pause um
    /// (Klick auf das Feld), AOnLog öffnet das KI-Protokoll (Rechtsklick); AStatusItem setzt das Statusfeld.
    /// </summary>
    constructor Create(AActivity: TAtlasAssistantsActivity; const AOnToggle, AOnLog: TProc;
      const AStatusItem: TAtlasAccessStatusItem);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    function TickMs: Cardinal;
    /// <inheritdoc/>
    procedure Refresh;
    /// <summary>Text des Felds für AView; '' = kein Feld.</summary>
    class function TextOf(const AView: TAtlasAssistantsActivityView): string; static;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Assistants.Access.Internals.Texts;

/// <summary>„ · Name“ des KI-Assistenten, '' wenn unbekannt.</summary>
function ClientPart(const AClient: string): string;
begin
  Result := '';
  if AClient <> '' then
  begin
    Result := ' · ' + AClient;
  end;
end;

{ TAtlasIdeAssistantsBanner }

constructor TAtlasIdeAssistantsBanner.Create(AActivity: TAtlasAssistantsActivity; const AOnToggle, AOnLog: TProc;
  const AStatusItem: TAtlasAccessStatusItem);
begin
  inherited Create;
  FActivity := AActivity;
  FOnToggle := AOnToggle;
  FOnLog := AOnLog;
  FStatusItem := AStatusItem;
  Refresh;
end;

destructor TAtlasIdeAssistantsBanner.Destroy;
begin
  FStatusItem(TAtlasStatusExtra.Make(cFieldId, '', '', nil));
  inherited Destroy;
end;

class function TAtlasIdeAssistantsBanner.TextOf(const AView: TAtlasAssistantsActivityView): string;
begin
  case AView.Kind of
    TAtlasAssistantsActivityKind.Paused:
      Result := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.BannerPaused);
    TAtlasAssistantsActivityKind.Building:
      Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BannerBuilding,
        [ClientPart(AView.Client), AView.Subject]);
    TAtlasAssistantsActivityKind.Edited:
      Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BannerEdited,
        [ClientPart(AView.Client), AView.Subject]);
  else
    Result := '';
  end;
end;

procedure TAtlasIdeAssistantsBanner.Refresh;
var
  mView: TAtlasAssistantsActivityView;
  mExtra: TAtlasStatusExtra;
begin
  mView := FActivity.View(GetTickCount64);
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := cFieldId;
  mExtra.Text := TextOf(mView);
  if mExtra.Text = FShown then
  begin
    Exit;
  end;
  FShown := mExtra.Text;
  if mView.Kind = TAtlasAssistantsActivityKind.Paused then
  begin
    mExtra.Hint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.BannerHintPaused);
    mExtra.State := TAtlasStatusState.Yellow;
  end
  else
  begin
    mExtra.Hint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.BannerHintActive);
    mExtra.State := TAtlasStatusState.Green;
  end;
  if mExtra.Text <> '' then
  begin
    mExtra.OnClick := Clicked;
    mExtra.OnContext := ContextClicked;
  end;
  FStatusItem(mExtra);
end;

procedure TAtlasIdeAssistantsBanner.Tick;
begin
  try
    Refresh;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

function TAtlasIdeAssistantsBanner.TickMs: Cardinal;
begin
  Result := cTickMs;
end;

procedure TAtlasIdeAssistantsBanner.Clicked(APoint: TPoint);
begin
  FOnToggle();
  Refresh;
end;

procedure TAtlasIdeAssistantsBanner.ContextClicked(APoint: TPoint);
begin
  FOnLog();
end;

end.
