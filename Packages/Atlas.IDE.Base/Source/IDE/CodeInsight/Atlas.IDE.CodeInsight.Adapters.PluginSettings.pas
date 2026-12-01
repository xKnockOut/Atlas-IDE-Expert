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
  end;

implementation

uses
  Atlas.IDE.Foundation.Settings;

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

end.
