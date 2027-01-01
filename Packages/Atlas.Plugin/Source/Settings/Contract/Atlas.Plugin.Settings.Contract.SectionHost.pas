/// <summary>Bausteine der Optionsseite „Atlas“, aus denen ein Abschnitt seine Zeilen baut.</summary>
/// <remarks>
/// Vertrag zwischen der Optionsseite (Base) und den Abschnitten (#1455): Schalter, Zahl, Text, Tastenkürzel und Auswahl
/// hängen an einem Schlüssel, die Seite liest und schreibt sie selbst. Eigene Elemente (AddOwn…) und eigene Zeilen
/// (Tabellen, Knöpfe) füllt der Abschnitt. Der Vertrag nennt die Steuerelemente als TComponent (System.Classes), damit
/// er kein Framework einbindet: Der Abschnitt wandelt sie mit as in die genannte Klasse (TCheckBox, TCustomEdit,
/// TWinControl …). Er liegt im Framework, weil ihn auch die Grundklasse der Abschnitte
/// (Atlas.Vcl.Options.Section) braucht.</remarks>
unit Atlas.Plugin.Settings.Contract.SectionHost;

interface

uses
  System.Classes;

type
  /// <summary>Bausteine der Optionsseite für einen Abschnitt. Gilt nur während Build und bis Close; Elemente gehören
  /// der Seite (Zeilen, gebundene Felder), eigene Steuerelemente in AddRow gehören dem Modul.</summary>
  IAtlasSettingsSectionHost = interface
    ['{666679A9-357F-47D0-92AF-59F06A1AAEB3}']
    /// <summary>Fette Überschrift.</summary>
    procedure AddTitle(const ACaption: string);
    /// <summary>Umbrochener Hinweistext in eigener Zeile (Höhe AHeight).</summary>
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    /// <summary>Schalter an AKey (x-key, Wahrheitswert); ein TCheckBox.</summary>
    function AddSwitch(const AKey, ACaption: string): TComponent;
    /// <summary>Schalter des Moduls an AKey (x-module im Schema) mit der Beschriftung aus dem Katalog, damit er auf
    /// jeder Seite gleich heißt (Schnellschalter, Willkommensseite); ein TCheckBox.</summary>
    function AddModuleSwitch(const AKey: string): TComponent;
    /// <summary>Zahl an AKey; ein TCustomEdit.</summary>
    function AddNumber(const AKey, ACaption: string): TComponent;
    /// <summary>Textzeile an AKey (Beschriftung darüber, Feld in voller Breite); ein TCustomEdit. Gespeichert wird
    /// der Text ohne Leerzeichen an den Enden.</summary>
    function AddText(const AKey, ACaption: string): TComponent;
    /// <summary>Auswahl an AKey: ACaptions die Anzeige, AValues die gespeicherten Werte in derselben Reihenfolge
    /// (bei Zahlen als Text); ein TCustomComboBox. Ein gespeicherter Wert, der fehlt, zeigt den ersten Eintrag.
    /// </summary>
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
    /// <summary>Tastenkürzel an AKey (Text wie im Menü, leer = keine Taste); ein TCustomEdit.</summary>
    function AddKey(const AKey, ACaption: string): TComponent;
    /// <summary>Haken, den der Abschnitt selbst liest und schreibt (Liste aus Haken, abgeleiteter Wert); ein
    /// TCheckBox. AKeys: Schlüssel, nach denen sich Punkt, Zurücksetzen, Unterpunkt und Sperre richten (leer: keine).
    /// </summary>
    function AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <summary>Zahl, die der Abschnitt selbst liest und schreibt; ein TCustomEdit. AKeys wie bei AddOwnCheck.
    /// </summary>
    function AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <summary>Textzeile, die der Abschnitt selbst liest und schreibt; ein TCustomEdit. AKeys wie bei AddOwnCheck.
    /// </summary>
    function AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <summary>Auswahl mit der Anzeige ACaptions, die der Abschnitt selbst liest und schreibt; ein
    /// TCustomComboBox. AKeys wie bei AddOwnCheck.</summary>
    function AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
    /// <summary>Mehrere Elemente teilen sich die Schlüssel AKeys: Zurücksetzen und Kontextmenü an AControl, aber kein
    /// eigener Punkt (z. B. je Prüfung ein Haken in einer Liste).</summary>
    procedure ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
    /// <summary>Eigene Zeile der Höhe AHeight für Tabellen und Knöpfe; ein TWinControl. AKeys: Schlüssel, die der
    /// Abschnitt darin selbst liest und schreibt; nach ihnen richten sich Punkt, Zurücksetzen, Unterpunkt und
    /// Sperre der Zeile.</summary>
    function AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
    /// <summary>Zeile ohne eigenen Schlüssel (Knöpfe, Felder unter einer Tabelle) steht bei AAnchor: gleicher
    /// Unterpunkt, gleicher Rahmen.</summary>
    procedure Attach(ARow, AAnchor: TComponent);
    /// <summary>Ein Wert in einer eigenen Zeile hat sich geändert: Punkte und Sperren neu.</summary>
    procedure Changed;
    /// <summary>Eigene Logik des Abschnitts (Liste leer, Zeile schreibgeschützt): AControl frei oder gesperrt. Eine
    /// Sperre durch den Hauptschalter bleibt bestehen.</summary>
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    /// <summary>Hat AControl ein Fenster (Zeilen von Listen und Bäumen brauchen eins)? Legt es an, sobald die Seite
    /// eins hat; sonst False, und der Abschnitt füllt die Liste in WindowReady.</summary>
    function ListReady(AControl: TComponent): Boolean;
    /// <summary>Zeigt die Einstellung AKey (Reiter, ins Bild rollen); False, wenn die Seite sie nicht kennt.</summary>
    function Reveal(const AKey: string): Boolean;
    /// <summary>Hat die Seite eine Zeile für AKey, auch aus dem Abschnitt eines anderen Moduls? Erst in
    /// WindowReady verlässlich, wenn alle Abschnitte gebaut sind (Wege zu Einstellungen anderer Module).</summary>
    function Shows(const AKey: string): Boolean;
  end;

implementation

end.
