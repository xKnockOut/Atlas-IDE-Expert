/// <summary>Contract des Features Settings: Bausteine der Optionsseite für die Abschnitte der Module.</summary>
/// <remarks>
/// IAtlasSettingsSectionPage setzt die Optionsseite um; daraus baut Atlas.IDE.Base.Settings.Adapters.SectionHost den
/// IAtlasSettingsSectionHost, den ein Abschnitt bekommt (#1455). Nach dem Schließen der Seite ist IsOpen False, und die
/// übrigen Methoden tun nichts.</remarks>
unit Atlas.IDE.Base.Settings.Contract.SectionPage;

interface

uses
  System.Classes,
  Atlas.Plugin.Settings.Contract.SectionHost;

type
  /// <summary>Art der Bindung eines Elements an eine Plugin-Einstellung: Haken, Text oder Zahl, Tastenkürzel,
  /// Auswahl.</summary>
  TAtlasSettingsBindingKind = (sbkCheck, sbkText, sbkShortcut, sbkChoice);

  /// <summary>Bausteine der Seite für einen Abschnitt; Elemente gehören der Seite.</summary>
  IAtlasSettingsSectionPage = interface
    ['{2D6F0C57-7B3E-4C0A-9E41-5A8C9B1F6D24}']
    /// <summary>Lebt die Seite noch?</summary>
    function IsOpen: Boolean;
    /// <summary>Fette Überschrift.</summary>
    procedure AddTitle(const ACaption: string);
    /// <summary>Umbrochener Hinweistext in eigener Zeile der Höhe AHeight.</summary>
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    /// <summary>Haken ohne Bindung.</summary>
    function AddCheck(const ACaption: string): TComponent;
    /// <summary>Zahlenfeld ohne Bindung.</summary>
    function AddNumber(const ACaption: string): TComponent;
    /// <summary>Textzeile ohne Bindung.</summary>
    function AddText(const ACaption: string): TComponent;
    /// <summary>Auswahl mit der Anzeige ACaptions ohne Bindung.</summary>
    function AddChoice(const ACaption: string; const ACaptions: TArray<string>): TComponent;
    /// <summary>Feld für ein Tastenkürzel ohne Bindung.</summary>
    function AddKey(const ACaption: string): TComponent;
    /// <summary>Leere Zeile der Höhe AHeight.</summary>
    function AddRow(AHeight: Integer): TComponent;
    /// <summary>Name der Plugin-Einstellung zum Schlüssel AKey (x-key); EAtlasSettingsKey ohne.</summary>
    function NameOf(const AKey: string): string;
    /// <summary>Beschriftung der Einstellung AName aus dem Katalog in der Sprache der Oberfläche; AFallback, wenn er
    /// sie nicht kennt.</summary>
    function CaptionOf(const AName, AFallback: string): string;
    /// <summary>Bindet AControl an die Einstellung AName, mit Punkt; AValues: gespeicherte Werte je Eintrag einer
    /// Auswahl.</summary>
    procedure Bind(const AName: string; AControl: TComponent; AKind: TAtlasSettingsBindingKind;
      const AValues: TArray<string>);
    /// <summary>Punkt (nur mit AMark), Zurücksetzen, Unterpunkt, Sperre und Sprungziel von AControl nach den
    /// Schlüsseln AKeys; leer: nichts.</summary>
    procedure Mark(AControl: TComponent; const AKeys: TArray<string>; AMark: Boolean);
    /// <summary>Zeile ARow steht bei AAnchor: gleicher Unterpunkt, gleicher Rahmen.</summary>
    procedure Attach(ARow, AAnchor: TComponent);
    /// <summary>Punkte und Sperren neu.</summary>
    procedure Changed;
    /// <summary>AControl frei oder gesperrt; eine Sperre durch den Hauptschalter bleibt.</summary>
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    /// <summary>Hat AControl ein Fenster bzw. bekommt jetzt eins?</summary>
    function ListReady(AControl: TComponent): Boolean;
    /// <summary>Zeigt die Einstellung AKey; False, wenn die Seite sie nicht kennt.</summary>
    function Reveal(const AKey: string): Boolean;
    /// <summary>Hat die Seite eine Zeile für AKey?</summary>
    function Shows(const AKey: string): Boolean;
  end;

  /// <summary>Bausteine für einen Abschnitt aus denen der Seite APage; die Shell setzt sie ein.</summary>
  TAtlasSettingsSectionHostFactory = reference to function(const APage: IAtlasSettingsSectionPage):
    IAtlasSettingsSectionHost;

implementation

end.
