unit Atlas.IDE.CodeInsight.Adapters.PluginSettings;

// IAtlasPluginSettings (#2929) über TAtlasIdeSettings: So lesen die Editor-Funktionen die Einstellungen, ohne
// Atlas.IDE.Foundation.Settings einzubinden. Erzeugt nur die Kompositionswurzel
// (Atlas.IDE.CodeInsight.Composition.IdeAdapters).

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.PluginSettings;

type
  TAtlasIdePluginSettings = class(TInterfacedObject, IAtlasPluginSettings)
  public
    function Current: TAtlasPluginSettings;
    function Stored: TAtlasPluginSettings;
    procedure Update(const ASettings: TAtlasPluginSettings);
    function Revision: Cardinal;
    function SessionValue(const AKey: string; out AValue: Boolean): Boolean;
    procedure PutSessionValue(const AKey: string; AValue: Boolean);
    procedure DropSessionValue(const AKey: string);
    function ToggleCaption(const AKey: string): string;
    procedure SyncIde;
  end;

implementation

uses
  Atlas.Core.Settings.QuickToggles,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Foundation.StructureSwitch;

{ TAtlasIdePluginSettings }

function TAtlasIdePluginSettings.Current: TAtlasPluginSettings;
begin
  Result := TAtlasIdeSettings.Current;
end;

function TAtlasIdePluginSettings.Stored: TAtlasPluginSettings;
begin
  Result := TAtlasIdeSettings.Stored;
end;

procedure TAtlasIdePluginSettings.Update(const ASettings: TAtlasPluginSettings);
begin
  TAtlasIdeSettings.Update(ASettings);
end;

function TAtlasIdePluginSettings.Revision: Cardinal;
begin
  Result := TAtlasIdeSettings.Revision;
end;

function TAtlasIdePluginSettings.SessionValue(const AKey: string; out AValue: Boolean): Boolean;
begin
  AValue := False;
  Result := TAtlasIdeSettings.Session.TryGet(AKey, AValue);
end;

procedure TAtlasIdePluginSettings.PutSessionValue(const AKey: string; AValue: Boolean);
var
  mSession: TAtlasToggleSession;
begin
  mSession := TAtlasIdeSettings.Session;
  mSession.Put(AKey, AValue);
  TAtlasIdeSettings.SetSession(mSession);
end;

procedure TAtlasIdePluginSettings.DropSessionValue(const AKey: string);
var
  mSession: TAtlasToggleSession;
begin
  mSession := TAtlasIdeSettings.Session;
  mSession.Drop(AKey);
  TAtlasIdeSettings.SetSession(mSession);
end;

function TAtlasIdePluginSettings.ToggleCaption(const AKey: string): string;
var
  mToggle: TAtlasQuickToggle;
begin
  Result := '';
  if TAtlasQuickToggles.Find(TAtlasIdeSettings.QuickToggles, AKey, mToggle) then
  begin
    Result := mToggle.Caption;
  end;
end;

procedure TAtlasIdePluginSettings.SyncIde;
begin
  TAtlasIdeStructureSwitch.Sync;
end;

end.
