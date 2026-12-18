/// <summary>Beiträge der Module für Features von Base, bei jeder Frage neu aus der Registry.</summary>
/// <remarks>
/// Beiträge der Module für Features von Base (#1455, #3093): Befehle, Menüeinträge, Tasten und Hörer laufender Module,
/// bei jeder Frage neu aus der Registry. Hosted-Features von Base sehen nur die Foundation und erreichen die
/// Beiträge deshalb über diesen Vertrag; Base stellt ihn ab der Unit-Initialisierung bereit
/// (Atlas.IDE.Base.Adapters.ModuleContributions). Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.ModuleContributions;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Stellt Base bereit: Beiträge laufender Module (und solche ohne Modul) über die Registry. Nur im
  /// Hauptthread.</summary>
  IAtlasModuleContributions = interface
    ['{E39164B0-9C26-42BC-BAE0-9FEB60BA1CBE}']
    /// <summary>Unter AIID bereitgestellte Objekte in Reihenfolge der Bereitstellung.</summary>
    function Active(const AIID: TGUID): TArray<IInterface>;
    /// <summary>Erster aktiver Beitrag unter AIID als Interface AIID in AItem (eine Interface-Variable dieses
    /// Typs); False und nil ohne.</summary>
    function First(const AIID: TGUID; out AItem): Boolean;
    /// <summary>Alle Befehle in Reihenfolge der Bereitstellung.</summary>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <summary>Befehl AId (ohne Groß-/Kleinschreibung); False, wenn ihn kein Modul anbietet.</summary>
    function FindCommand(const AId: string; out ACommand: TAtlasModuleCommand): Boolean;
    /// <summary>Sichtbar ist ein Befehl ohne Visible oder wenn Visible True liefert.</summary>
    function IsVisible(const ACommand: TAtlasModuleCommand): Boolean;
    /// <summary>Bietet ein laufendes Modul den Befehl AId sichtbar an?</summary>
    function Offers(const AId: string): Boolean;
    /// <summary>Menüeinträge für APlace in Reihenfolge der Bereitstellung.</summary>
    function MenuEntries(APlace: TAtlasMenuPlace): TArray<TAtlasMenuEntry>;
    /// <summary>Eintrag ohne Befehl mit der Kennung AId an APlace; False ohne.</summary>
    function FindMenuEntry(APlace: TAtlasMenuPlace; const AId: string; out AEntry: TAtlasMenuEntry): Boolean;
    /// <summary>Tastenkürzel aller Module; Einträge ohne Taste oder ohne Attempt und Run fehlen.</summary>
    function Keys: TArray<TAtlasModuleKey>;
    /// <summary>Hörern die aktivierte Editoransicht melden; Fehler als „Interface: Klasse: Meldung“.</summary>
    function EditorViewActivated: TArray<string>;
    /// <summary>Hörern geänderte Einstellungen melden; Fehler wie EditorViewActivated.</summary>
    function ApplySettings: TArray<string>;
    /// <summary>Hörern das geänderte Farbschema melden; Fehler wie EditorViewActivated.</summary>
    function ThemeChanged: TArray<string>;
    /// <summary>Hörern die gespeicherte Datei AFileName melden; Fehler wie EditorViewActivated.</summary>
    function FileSaved(const AFileName: string): TArray<string>;
    /// <summary>Erster nicht leerer Wert eines Moduls zum Ausdruck; '' ohne.</summary>
    function HoverValue(const AExpression: string; const ATypeChain: TArray<string>; const AText: string): string;
  end;

implementation

end.
