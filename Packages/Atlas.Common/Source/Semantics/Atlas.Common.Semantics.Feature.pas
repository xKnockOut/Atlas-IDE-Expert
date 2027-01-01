/// <summary>Gemeinsame Grundlage der Dienste über Dokumentspeicher, Symbolindex und Projektdateien.</summary>
/// <remarks>
/// Gemeinsame Grundlage der Dienste von Lsp und Editing, die über Dokumentspeicher und
/// Symbolindex arbeiten (Definition, Hervorhebung, semantische Token …), und
/// derer, die zusätzlich Projektdateien lesen (Referenzen, Hierarchien,
/// Datenfluss, Auswirkungen, Code Lens). Die Dienste übernehmen nur die
/// Felder; was sie damit tun, bleibt bei ihnen.</remarks>
unit Atlas.Common.Semantics.Feature;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Projektdateien, die nach Verweisen durchsucht werden.</summary>
  TProjectFilesProvider = reference to function: TArray<string>;

  /// <summary>Dienst mit Dokumentspeicher, Symbolindex und optionalem Nachladen von Units (AEnsureUnit = nil:
  /// nur der Index).</summary>
  TIndexFeature = class(TInterfacedObject)
  protected
    FStore: IDocumentStore;
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FIndex: ISymbolIndex;
    FEnsureUnit: TEnsureUnitFunc;
  public
    /// <summary>Dienst über den Dokumentspeicher AStore und den Index AIndex; ASourceOf liefert die Symbole je Datei,
    /// AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AEnsureUnit: TEnsureUnitFunc);
  end;

  /// <summary>Wie TIndexFeature, dazu Lesen nicht geöffneter Dateien und die Projektdateien.</summary>
  TProjectFeature = class(TIndexFeature)
  protected
    FReadText: TDocumentReadText;
    FFiles: TProjectFilesProvider;
  public
    /// <summary>Wie TIndexFeature, dazu AReadText für Dateien des Projekts und AFiles für deren Liste.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText; const AFiles: TProjectFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
  end;

implementation

{ TIndexFeature }

constructor TIndexFeature.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create;
  FStore := AStore;
  FSourceOf := ASourceOf;
  FIndex := AIndex;
  FEnsureUnit := AEnsureUnit;
end;

{ TProjectFeature }

constructor TProjectFeature.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex; const AReadText: TDocumentReadText; const AFiles: TProjectFilesProvider;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AEnsureUnit);
  FReadText := AReadText;
  FFiles := AFiles;
end;

end.
