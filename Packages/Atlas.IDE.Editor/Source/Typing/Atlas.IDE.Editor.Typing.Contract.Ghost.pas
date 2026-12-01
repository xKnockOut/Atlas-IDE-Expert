unit Atlas.IDE.Editor.Typing.Contract.Ghost;

// Vertrag der Schattentext-Vorschläge (#1890) für den Editorteil (Atlas.IDE.Editor.Typing.Hosting.Ghost): Tasten,
// der Schattentext, der Stück für Stück geschrieben wird, die Rechnungen dazu und der Zugang zu den Anbietern.
// Gerechnet wird in Atlas.IDE.Editor.Typing.GhostKeys, .LearnedSuggestions und .SmartIndent;
// Atlas.IDE.Editor.Typing.Providers.Ghost stellt das als IAtlasGhostRules bereit. Den Zugang zu den Anbietern
// (TAtlasGhostProviderAccess) füllt die Composition aus der Anbieterliste von Base.

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  {$SCOPEDENUMS ON}
  TAtlasGhostKey = (
    /// <summary>Keine Taste des Vorschlags: Sie geht an den Editor.</summary>
    None,
    AcceptAll,
    AcceptWord,
    Reject);
  {$SCOPEDENUMS OFF}

  /// <summary>Schattentext eines Blocks, der Stück für Stück geschrieben werden kann.</summary>
  IAtlasGhostText = interface
    ['{24849C81-49A7-47FF-9F36-64788E7656A0}']
    /// <summary>Was noch fehlt.</summary>
    function Rest: string;
    /// <summary>Der Rest in einer Zeile für die Anzeige; leere Zeilen als „…“.</summary>
    function Display: string;
    /// <summary>Das nächste Stück für Strg+→: Leerraum samt Zeilenumbrüchen, dann ein Wort oder eine Folge von
    /// Satzzeichen.</summary>
    function NextWord: string;
    /// <summary>AText ist geschrieben.</summary>
    procedure Advance(const AText: string);
    function Finished: Boolean;
  end;

  /// <summary>Rechnungen des Schattentexts für den Editorteil.</summary>
  IAtlasGhostRules = interface
    ['{AE646604-CADB-4D96-83A5-8B6CFAD46B70}']
    /// <summary>Was die Taste AKey mit AShift beim sichtbaren Vorschlag tut.</summary>
    function KeyOf(AKey: Word; AShift: TShiftState): TAtlasGhostKey;
    /// <summary>Schattentext für ABlock; AWritten Zeichen stehen schon im Puffer.</summary>
    function NewText(const ABlock: string; AWritten: Integer): IAtlasGhostText;
    /// <summary>Wie viel von ABlock steht schon in der leeren Zeile ACurrent? Ihr Leerraum, wenn der Block damit
    /// beginnt, sonst 0 (dann ersetzt das erste Schreiben ACurrent).</summary>
    function Written(const ABlock, ACurrent: string): Integer;
    /// <summary>Beleg als „Datei.pas:12“; ALine 0-basiert.</summary>
    function EvidenceText(const AFileName: string; ALine: Integer): string;
    /// <summary>Darf nach der Zeile APreviousText gefragt werden (keine Zeile „/befehl“)?</summary>
    function Applies(const APreviousText: string): Boolean;
    /// <summary>Pascal-Quelltext?</summary>
    function IsSource(const AFileName: string): Boolean;
  end;

  TAtlasGhostProviderEvent = reference to procedure(const AProvider: IAtlasGhostProvider);
  TAtlasGhostProviderFind = reference to function(AProvider: Pointer): IAtlasGhostProvider;
  TAtlasGhostProviderWatch = reference to procedure(const ARemoving: TAtlasGhostRemoving);
  TAtlasGhostProviderList = reference to function: TArray<IAtlasGhostProvider>;

  /// <summary>Zugang zu den angemeldeten Anbietern; leer (Default) nach dem Abmelden.</summary>
  TAtlasGhostProviderAccess = record
    /// <summary>Meldet einen Anbieter an.</summary>
    Add: TAtlasGhostProviderEvent;
    /// <summary>Meldet ihn ab; kehrt erst zurück, wenn ihn nichts mehr erreicht.</summary>
    Remove: TAtlasGhostProviderEvent;
    /// <summary>Angemeldeter Anbieter zum Zeiger des Interfaces oder nil.</summary>
    Find: TAtlasGhostProviderFind;
    /// <summary>Aufräumen beim Abmelden eines Anbieters; nil löst es.</summary>
    Watch: TAtlasGhostProviderWatch;
    List: TAtlasGhostProviderList;
    /// <summary>Mindestens ein eingeschalteter Anbieter?</summary>
    AnyEnabled: TFunc<Boolean>;
  end;

implementation

end.
