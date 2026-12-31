/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.NameSuggest: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasModelLogic (Atlas.IDE.Designer.Forms.Hosting.ModelLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.NameSuggest;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasNameSource = (None, Caption, LabelText, Handler, DataField);
  TAtlasUmlautRule = (Replace, Remove);
{$SCOPEDENUMS OFF}

  TAtlasNameLabel = record
    Caption: string;
    Bounds: TRect;
    ParentName: string;
    /// <summary>Name aus FocusControl; leer ohne.</summary>
    FocusControl: string;
  end;

  TAtlasNameInput = record
    Name: string;
    /// <summary>Klasse und Vorfahren, die Klasse zuerst.</summary>
    ClassChain: TArray<string>;
    /// <summary>Caption bzw. Text.</summary>
    Caption: string;
    /// <summary>Beschriftung des zugeordneten Labels.</summary>
    LabelText: string;
    /// <summary>Namen der zugewiesenen Handler.</summary>
    Handlers: TArray<string>;
    DataField: string;
  end;

  TAtlasNameProposal = record
    OldName: string;
    /// <summary>Leer ohne passende Quelle.</summary>
    NewName: string;
    Source: TAtlasNameSource;
    /// <summary>Nummer wegen eines gleichen Namens angehängt.</summary>
    Collision: Boolean;
  end;

  TAtlasNameOptions = record
    Sources: TArray<TAtlasNameSource>;
    Umlauts: TAtlasUmlautRule;
    /// <summary>Eigene Präfixe „TKlasse=präfix, …“ vor der eingebauten Tabelle.</summary>
    Prefixes: string;
  end;

  /// <summary>Umbenennung von OldName in NewName.</summary>
  TAtlasNamePair = record
    OldName: string;
    NewName: string;
  end;

  /// <summary>Stelle eines Bezeichners im Text, 0-basiert.</summary>
  TAtlasNamePlace = record
    Line: Integer;
    Character: Integer;
  end;

  /// <summary>Logik von TAtlasNameSuggest für das Hosting.</summary>
  IAtlasNameSuggest = interface
    ['{8E93084C-BFE9-49A3-8252-F34EC700C8D5}']
    /// <summary>Button1 bei TButton, Edit3 bei TEdit.</summary>
    function IsDefaultName(const AName, AClassName: string): Boolean;
    /// <summary>Quellen aus „caption, label, handler, dataField“; Unbekanntes entfällt.</summary>
    function ParseSources(const AText: string): TArray<TAtlasNameSource>;
    /// <summary>Umgang mit Umlauten aus der Einstellung: „remove“ entfernt sie, alles andere ersetzt sie.</summary>
    function ParseUmlauts(const AText: string): TAtlasUmlautRule;
    /// <summary>Lässt sich AOldName in ANewName umbenennen (gültiger Bezeichner und nicht derselbe Name)?</summary>
    function CanRename(const AOldName, ANewName: string): Boolean;
    /// <summary>Paare, die APairs zurücknehmen.</summary>
    function Reversed(const APairs: TArray<TAtlasNamePair>): TArray<TAtlasNamePair>;
    /// <summary>Beschriftung des Labels für die Komponente AName mit ABounds im Parent AParent; leer ohne.</summary>
    function LabelFor(const AName, AParent: string; const ABounds: TRect;
      const ALabels: TArray<TAtlasNameLabel>): string;
    /// <summary>Vorschläge für alle AInputs; ATaken sind die vorhandenen Namen des Formulars.</summary>
    function Propose(const AInputs: TArray<TAtlasNameInput>; const AOptions: TAtlasNameOptions;
      const ATaken: TArray<string>): TArray<TAtlasNameProposal>;
    /// <summary>Neuer Name eines Handlers, wenn er mit AOldName beginnt (Standardname); sonst leer.</summary>
    function HandlerName(const AHandler, AOldName, ANewName: string): string;
    /// <summary>Stellen des Bezeichners AName in AText außerhalb von Zeichenketten und Kommentaren.</summary>
    function Places(const AText, AName: string): TArray<TAtlasNamePlace>;
  end;

implementation

end.
