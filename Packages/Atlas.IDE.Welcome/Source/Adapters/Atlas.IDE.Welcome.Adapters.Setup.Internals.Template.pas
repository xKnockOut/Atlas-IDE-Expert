/// <summary>Text der atlas.json, die die Karte „Projekt für Atlas einrichten“ anlegt.</summary>
/// <remarks>
/// Vorlage aus dem Ordner der Installation, sonst die eingebaute Fassung, gegen das Schema der Einstellungen geprüft
/// (#758). Abgeteilt aus Atlas.IDE.Welcome.Adapters.Setup.</remarks>
unit Atlas.IDE.Welcome.Adapters.Setup.Internals.Template;

interface

uses
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.Plugin.Projects.Setup;

type
  /// <summary>Vorlagen der atlas.json.</summary>
  TAtlasIdeSetupTemplate = class
  public
    /// <summary>Text der Vorlage ATemplate (Ordner der Installation, sonst die eingebaute Fassung), gegen das Schema
    /// geprüft und mit CRLF; False mit Meldung an AMessage, wenn auch die eingebaute nicht passt. ACaption:
    /// Name der Vorlage in der Meldung.</summary>
    class function TextOf(const AMessage: TAtlasMessageSink; ATemplate: TAtlasSetupTemplate;
      const ACaption: string; out AText: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.SchemaData,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Welcome.Core.ProjectSetup,
  Atlas.IDE.Welcome.Adapters.Setup.Internals.Paths,
  Atlas.IDE.Welcome.Core.Texts;

{ TAtlasIdeSetupTemplate }

class function TAtlasIdeSetupTemplate.TextOf(const AMessage: TAtlasMessageSink; ATemplate: TAtlasSetupTemplate;
  const ACaption: string; out AText: string): Boolean;
var
  mFolder: string;
  mIssues: TArray<string>;
begin
  mFolder := TAtlasProjectSetups.TemplateFolder(TAtlasIdeHost.InstallFolder,
    function(const AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end);
  AText := TAtlasProjectSetups.TemplateText(ATemplate, mFolder,
    function(const AFileName: string; out AContent: string): Boolean
    begin
      Result := TAtlasIdeSetupPaths.ReadText(AFileName, AContent);
    end);
  Result := TAtlasProjectSetups.ValidTemplate(AText, AtlasSchemaJson, mIssues);
  if not Result then
  begin
    // Beschädigte oder veraltete Datei der Installation: die eingebaute Fassung.
    TAtlasGuard.Log(Format('Einrichtung: Vorlage %s passt nicht zum Schema, eingebaute Fassung',
      [TAtlasProjectSetups.TemplateId(ATemplate)]));
    AText := TAtlasProjectSetups.BuiltIn(ATemplate);
    Result := TAtlasProjectSetups.ValidTemplate(AText, AtlasSchemaJson, mIssues);
  end;
  if not Result then
  begin
    AMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeSetupConfigInvalid,
      [ACaption, string.Join('; ', mIssues)]));
    Exit;
  end;
  // CRLF wie die übrigen Dateien eines Delphi-Projekts.
  AText := TAtlasWelcomeSetup.WithCrLf(AText);
end;

end.
