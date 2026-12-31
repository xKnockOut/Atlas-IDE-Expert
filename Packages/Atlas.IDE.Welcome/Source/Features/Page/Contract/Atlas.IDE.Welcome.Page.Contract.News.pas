/// <summary>Vertrag der Karte „Neu in Atlas“ zwischen Shell und Feature.</summary>
/// <remarks>
/// „Neu in Atlas“ (#756): Was die Shell vom Feature braucht, ohne dessen Logik selbst einzubinden. Umgesetzt
/// in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.News;

interface

uses
  Atlas.IDE.Welcome.Page.Contract;

const
  /// <summary>Datei mit den Neuigkeiten im Ordner des Plugins.</summary>
  cAtlasWhatsNewFile = 'whatsnew.json';

type
{$SCOPEDENUMS ON}
  /// <summary>Wann die Karte erscheint: nie, einmalig nach einem Versionswechsel, immer.</summary>
  TAtlasWhatsNewMode = (Off, AfterUpdate, Always);
{$SCOPEDENUMS OFF}

  /// <summary>Karte „Neu in Atlas“: Datei lesen, Versionen auswählen, Einstellung.</summary>
  IAtlasWhatsNewRules = interface
    ['{623383C7-447F-5D90-A975-0DED14D516BC}']
    /// <summary>Versionen aus whatsnew.json, neueste zuerst, ohne Versionen ohne Einträge; leer bei ungültigem
    /// Inhalt. Einträge ohne Titel fallen weg.</summary>
    function Parse(const AJson: string): TAtlasWhatsNewVersions;
    /// <summary>AItems an die Version AVersion anhängen (neu angelegt, wenn es sie noch nicht gibt; neueste
    /// zuerst). Einträge mit einem Titel, den die Version schon hat, fallen weg (#767: neue Bereiche).</summary>
    function WithItems(const AVersions: TAtlasWhatsNewVersions; const AVersion: string;
      const AItems: TArray<TAtlasWhatsNewItem>): TAtlasWhatsNewVersions;
    /// <summary>Einstellung welcomePage.whatsNew; Unbekanntes gilt als afterUpdate.</summary>
    function ModeOf(const AValue: string): TAtlasWhatsNewMode;
    /// <summary>Name des Modus AMode in der Einstellung.</summary>
    function ModeName(AMode: TAtlasWhatsNewMode): string;
    /// <summary>Was die Karte ohne Zutun des Benutzers zeigt. ASeen = '' (erste Installation) zählt nicht als
    /// Update.</summary>
    function ViewFor(AMode: TAtlasWhatsNewMode; const AVersions: TAtlasWhatsNewVersions; const ASeen,
      ACurrent: string): TAtlasWhatsNewView;
    /// <summary>Die Versionen zu AView.</summary>
    function VersionsFor(AView: TAtlasWhatsNewView; const AVersions: TAtlasWhatsNewVersions; const ASeen,
      ACurrent: string): TAtlasWhatsNewVersions;
    /// <summary>Gesehene Version, die nach dem Start gespeichert wird: bei der ersten Installation die aktuelle
    /// (es gibt nichts Ungelesenes), sonst unverändert bis „Gelesen“.</summary>
    function SeenAfterStart(const ASeen, ACurrent: string): string;
  end;

implementation

end.
