/// <summary>Einstellungen des Dokumentationsfensters, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.IDE.Help.DocBrowser.Contract.Outline;

type
  /// <summary>Einstellungen: Dokumentationsfenster.</summary>
  TAtlasDocBrowserValues = record
    /// <summary>Fenster „Atlas-Doku“ anbieten (#2430, help.docBrowser).</summary>
    HelpDocBrowser: Boolean;
    /// <summary>Auswahl im Fenster „Atlas-Doku“ folgt dem Cursor (#2430, help.docBrowser.linkWithEditor).</summary>
    HelpDocBrowserLinkWithEditor: Boolean;
    /// <summary>Kleinste gezeigte Sichtbarkeit (#2430, help.docBrowser.visibility): cDocVisibility…, Vorgabe alle.
    /// Name in der Ablage HelpDocBrowserMembers: Unter dem früheren Namen HelpDocBrowserVisibility steht bei fast allen
    /// Installationen die alte Vorgabe „public“, weil Save alle Werte schreibt; er gilt bewusst nicht mehr.</summary>
    HelpDocBrowserVisibility: string;
    /// <summary>Zustand: Das Fenster „Atlas-Doku“ wurde einmal rechts neben die Projektverwaltung gelegt
    /// (ui.docBrowserWindowPlaced); danach gilt die Lage aus dem Desktop der IDE.</summary>
    DocBrowserWindowPlaced: Boolean;
    /// <summary>Zustand: Das Fenster „Atlas-Doku“ zeigt den Baum nach Ordnern statt flach nach Projekt (#3885,
    /// ui.docBrowserByFolder).</summary>
    DocBrowserByFolder: Boolean;
  end;

  /// <summary>Zugang zu TAtlasDocBrowserValues.</summary>
  TAtlasDocBrowserSettings = class(TAtlasModuleSettings<TAtlasDocBrowserValues>)
  public const
    /// <summary>Werte von help.docBrowser.visibility (#2430): kleinste Sichtbarkeit im Fenster „Atlas-Doku“.
    /// </summary>
    cDocVisibilityPublished = cAtlasDocVisibilityPublished;
    cDocVisibilityPublic = cAtlasDocVisibilityPublic;
    cDocVisibilityProtected = cAtlasDocVisibilityProtected;
    cDocVisibilityAll = cAtlasDocVisibilityAll;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasDocBrowserValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasDocBrowserValues); override;
  end;

implementation

{ TAtlasDocBrowserSettings }

class procedure TAtlasDocBrowserSettings.Exchange(
  var AValues: TAtlasDocBrowserValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('HelpDocBrowser', AValues.HelpDocBrowser);
  AIo.Flag('HelpDocBrowserLinkWithEditor', AValues.HelpDocBrowserLinkWithEditor);
  AIo.Text('HelpDocBrowserMembers', AValues.HelpDocBrowserVisibility);
  AIo.Flag('DocBrowserWindowPlaced', AValues.DocBrowserWindowPlaced);
  AIo.Flag('DocBrowserByFolder', AValues.DocBrowserByFolder);
end;

class procedure TAtlasDocBrowserSettings.Normalize(var AValues: TAtlasDocBrowserValues);
begin
  AValues.HelpDocBrowserVisibility := Choice(AValues.HelpDocBrowserVisibility, [cDocVisibilityAll,
    cDocVisibilityPublic, cDocVisibilityPublished, cDocVisibilityProtected]);
end;

end.
