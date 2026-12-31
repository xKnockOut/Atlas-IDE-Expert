/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.SelectionSets: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.SelectionSets (#3093): Datentypen und die Schnittstelle der Logik,
/// über die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die
/// Zugänge TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic
/// (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.SelectionSets;

interface

uses
  System.Classes,
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  /// <summary>Aktionen im Untermenü eines Satzes, in der Reihenfolge des Menüs.</summary>
  TAtlasSetAction = (Restore, Add, Remove, Overwrite, Extend, Rename, Up, Down, Delete);
{$SCOPEDENUMS OFF}

  TAtlasSelectionSet = record
    Name: string;
    Members: TArray<string>;
    /// <summary>Satz AName mit den Mitgliedern AMembers.</summary>
    class function Create(const AName: string; const AMembers: TArray<string>): TAtlasSelectionSet; static;
  end;

  /// <summary>Konstanten von TAtlasSetMenu, die auch das Hosting braucht.</summary>
  TAtlasSetMenuConsts = record
  public const
    /// <summary>Tag des Eintrags „Auswahl speichern …“.</summary>
    cSaveTag = -1;
  end;

  /// <summary>Logik von TAtlasSetMenu für das Hosting.</summary>
  IAtlasSetMenu = interface
    /// <summary>Tag eines Eintrags: Index · Zahl der Aktionen + Aktion.</summary>
    ['{4D2347B7-B96E-4556-9BA2-2152818F501E}']
    function TagOf(AIndex: Integer; AAction: TAtlasSetAction): Integer;
    /// <summary>Satz und Aktion aus einem Tag; False für cSaveTag und Unbekanntes.</summary>
    function TryDecode(ATag: Integer; out AIndex: Integer; out AAction: TAtlasSetAction): Boolean;
    /// <summary>Klick auf „Wiederherstellen“: Umschalt fügt hinzu, Strg entfernt; sonst AAction.</summary>
    function ClickAction(AAction: TAtlasSetAction; AShift, ACtrl: Boolean): TAtlasSetAction;
    /// <summary>Ändert die Aktion die Auswahl (statt den Satz)?</summary>
    function Selects(AAction: TAtlasSetAction): Boolean;
    /// <summary>Leerer Satz: grau, nur noch pflegen.</summary>
    function Enabled(AAction: TAtlasSetAction; AMemberCount: Integer): Boolean;
    /// <summary>Trennlinie vor der Aktion.</summary>
    function BreakBefore(AAction: TAtlasSetAction): Boolean;
    /// <summary>Satz zur Taste Strg+Umschalt+1…9 (AKey = Ord('1') …); -1 ohne.</summary>
    function ShortcutIndex(AKey: Word; ACtrlShift: Boolean): Integer;
    /// <summary>Neue Auswahl: Satz allein, dazu oder ohne ihn; für die Pflege-Aktionen ACurrent ohne ASet.</summary>
    function Combined(const ACurrent, ASet: TArray<TComponent>; AAction: TAtlasSetAction): TArray<TComponent>;
  end;

  /// <summary>Auswahlsätze je Formular mit Speicherform als JSON.</summary>
  IAtlasSelectionSets = interface
    /// <summary>Auswahlsätze des Formulars AForm.</summary>
    ['{213B56F5-300A-40B8-AB06-6EDFF7D205A6}']
    function SetsOf(const AForm: string): TArray<TAtlasSelectionSet>;
    /// <summary>Neuer Satz am Ende; gibt es den Namen schon, ersetzt er dessen Mitglieder. Ergebnis: Index.</summary>
    function Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
    /// <summary>Mitglieder ersetzen („Mit aktueller Auswahl überschreiben“).</summary>
    procedure Replace(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    /// <summary>Fehlende Mitglieder anhängen („Aktuelle Auswahl hinzufügen“).</summary>
    procedure Extend(const AForm: string; AIndex: Integer; const AMembers: TArray<string>);
    /// <summary>Benennt den Satz AIndex in AName um; leere Namen wirken nicht.</summary>
    procedure Rename(const AForm: string; AIndex: Integer; const AName: string);
    /// <summary>Löscht den Satz AIndex.</summary>
    procedure Delete(const AForm: string; AIndex: Integer);
    /// <summary>Satz um ADelta verschieben (−1 nach oben); ändert die Tasten.</summary>
    procedure Move(const AForm: string; AIndex, ADelta: Integer);
    /// <summary>Komponente umbenannt: in allen Sätzen des Formulars mitziehen.</summary>
    procedure ComponentRenamed(const AForm, AOldName, ANewName: string);
    /// <summary>Komponente gelöscht: aus allen Sätzen des Formulars entfernen.</summary>
    procedure ComponentDeleted(const AForm, AName: string);
    /// <summary>Auswahlsätze als JSON.</summary>
    function ToJson: string;
    /// <summary>Ersetzt den Inhalt; False bei unbrauchbarem Text (Inhalt dann leer).</summary>
    function LoadJson(const AText: string): Boolean;
    /// <summary>Lesezugriff auf Changed.</summary>
    function GetChanged: Boolean;
    /// <summary>Schreibzugriff auf Changed.</summary>
    procedure SetChanged(const AValue: Boolean);
    /// <summary>Seit dem letzten Speichern geändert.</summary>
    property Changed: Boolean read GetChanged write SetChanged;
  end;

  /// <summary>Legt Speicher für Auswahlsätze an und rechnet ohne Zustand.</summary>
  IAtlasSelectionSetStores = interface
    /// <summary>Neue, leere Ablage der Auswahlsätze.</summary>
    ['{719859E1-D76B-47FC-962B-B90D4897C70D}']
    function New: IAtlasSelectionSets;
    /// <summary>Taste 1…9 des Satzes AIndex; 0 ohne.</summary>
    function ShortcutOf(AIndex: Integer): Integer;
    /// <summary>Gemeinsamer Wortteil der Namen (ohne Kleinbuchstaben-Präfix wie edt); '' ohne.</summary>
    function SuggestName(const AMembers: TArray<string>): string;
    /// <summary>Mitglieder von ASet, die in AExisting fehlen (ohne Groß-/Kleinschreibung).</summary>
    function Missing(const ASet: TAtlasSelectionSet; const AExisting: TArray<string>): TArray<string>;
    /// <summary>Ablagedatei: gemeinsam im Ordner des Formulars, sonst unter ALocalData\Atlas (ohne ALocalData unter
    /// ATemp).</summary>
    function StorePath(const AFormFile: string; AShared: Boolean; const ALocalData, ATemp: string): string;
    /// <summary>Schlüssel des Formulars: gemeinsam nur der Dateiname, sonst der Pfad.</summary>
    function FormKey(const AFormFile: string; AShared: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON;


{ TAtlasSelectionSet }

class function TAtlasSelectionSet.Create(const AName: string; const AMembers: TArray<string>): TAtlasSelectionSet;
begin
  Result.Name := AName;
  Result.Members := AMembers;
end;

end.
