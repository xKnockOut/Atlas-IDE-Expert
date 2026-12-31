/// <summary>Vertrag der Unit-Suche (#777): Units, Projekte und Dateizugriff, die der Host liefert.</summary>
unit Lsp.Contract.UnitSearch;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Ein Projekt der Gruppe mit seinen Dateien.</summary>
  TUnitSearchProject = record
    /// <summary>Name ohne Endung, z. B. Atlas.IDE.Expert.</summary>
    Name: string;
    /// <summary>.dproj; '' ohne Projektdatei.</summary>
    FileName: string;
    /// <summary>Quelltexte des Projekts (Hauptdatei, DCCReference).</summary>
    Files: TArray<string>;
    /// <summary>Hauptprogramm nutzt DUnitX bzw. DUnit.</summary>
    IsTest: Boolean;
  end;

  /// <summary>Zeilen aus „git status --porcelain“ zu AFileName; False, wenn es keinen Zustand gibt.</summary>
  TUnitSearchGitStatus = reference to function(const AFileName: string; out ALines: TArray<string>): Boolean;

  /// <summary>Units, Projekte und Dateizugriff für einen Befehl der Unit-Suche.</summary>
  TUnitSearchContext = record
    Units: TArray<TUnitIndex>;
    Projects: TArray<TUnitSearchProject>;
    /// <summary>Vorfahren eines Typs (Klasse) laut Index; nil wenn unbekannt.</summary>
    AncestorsOf: TFunc<string, TArray<string>>;
    /// <summary>Gibt es die Datei?</summary>
    Exists: TFunc<string, Boolean>;
    /// <summary>Inhalt einer Datei (auch offene Dokumente); '' wenn sie fehlt.</summary>
    ReadText: TFunc<string, string>;
    /// <summary>Letzte Änderung; 0 wenn unbekannt.</summary>
    Modified: TFunc<string, TDateTime>;
    /// <summary>Zeilen aus „git status --porcelain“ zu einer Datei; False ohne Datei, Git oder Repository.</summary>
    GitStatus: TUnitSearchGitStatus;
    /// <summary>uses-Kontext (Declaring, Namespaces) zur URI der Datei, in die „uses aufnehmen“ schreibt.</summary>
    UsesFor: TFunc<string, TUsesContext>;
    /// <summary>Datei, die für den Unit-Namen gilt (wie dcc: Projekt vor Suchpfad vor Bibliothek, sonst die zuerst
    /// gefundene); '' wenn unbekannt. Gleichnamige Units aus Suchpfad und Bibliothek, die dahinter zurückstehen,
    /// fehlen in der Liste.</summary>
    UnitFileOf: TFunc<string, string>;
    /// <summary>Gehört die Datei nur zu Projekten außerhalb der IDE, etwa einem zweiten Checkout, dessen Datei
    /// geöffnet war? Solche Units fehlen in der Liste; Projects nennt diese Projekte nicht.</summary>
    Foreign: TFunc<string, Boolean>;
  end;

  /// <summary>Woher die Unit-Suche ihre Daten bekommt; setzt der Host um.</summary>
  IUnitSearchSource = interface
    ['{5B0C2E74-91A6-4D3F-8E57-C62D1F40A98B}']
    /// <summary>Stand für einen Befehl in AContext; False, wenn es keinen gibt.</summary>
    function Read(out AContext: TUnitSearchContext): Boolean;
  end;

implementation

end.
