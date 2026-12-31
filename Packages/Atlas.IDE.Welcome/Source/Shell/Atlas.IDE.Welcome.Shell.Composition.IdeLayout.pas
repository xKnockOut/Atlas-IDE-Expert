/// <summary>Umgebung für das Layout der Willkommensseite der IDE.</summary>
/// <remarks>
/// Teil der Composition: füllt TAtlasIdeLayoutHost (Atlas.IDE.Welcome.Core.IdeLayout) mit der Registry der laufenden
/// IDE, dem Datenordner und den Fragen an Einstellungen und Willkommensseite.</remarks>
unit Atlas.IDE.Welcome.Shell.Composition.IdeLayout;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Core.IdeLayout;

type
  /// <summary>Erzeugt, was das Layout der Willkommensseite der IDE von seiner Umgebung braucht.</summary>
  TAtlasIdeLayoutParts = record
    /// <summary>Umgebung der laufenden IDE; AMessage: Zeile in die Meldungsansicht.</summary>
    class function Host(const AMessage: TProc<string>): TAtlasIdeLayoutHost; static;
  end;

implementation

uses
  Atlas.Text.AppData,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Adapters.Registry,
  Atlas.IDE.Welcome.Page.Hosting.IdePage,
  Atlas.IDE.Welcome.Shell.Settings;

{ TAtlasIdeLayoutParts }

class function TAtlasIdeLayoutParts.Host(const AMessage: TProc<string>): TAtlasIdeLayoutHost;
begin
  Result := Default(TAtlasIdeLayoutHost);
  Result.Registry := TAtlasIdeRegistryAccess.Create;
  Result.BaseKey := TAtlasIdeRegistry.BaseKey;
  Result.Folder := IncludeTrailingPathDelimiter(TAppData.Local) + 'Atlas';
  Result.Message := TAtlasMessageSink.Create(AMessage);
  Result.Available :=
    function: Boolean
    begin
      Result := TAtlasIdeWelcomePage.Available;
    end;
  Result.AtlasWanted :=
    function: Boolean
    var
      mCurrent: TAtlasPluginSettings;
    begin
      mCurrent := TAtlasSettings.Current;
      Result := TAtlasWelcomeSettings.IdePageWanted(mCurrent) and
        SameText(TAtlasWelcomeSettings.From(mCurrent).WelcomePageLayout, 'atlas');
    end;
end;

end.
